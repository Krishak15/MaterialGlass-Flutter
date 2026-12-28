#version 460 core

// The lens of a selection: clear glass that lies on other glass.
//
// Ported from liquid-glass, Copyright (c) 2026 unzoid, MIT License (see
// LICENSE): the tab lens of glass.frag.glsl, tab-dispersion.frag.glsl,
// corners.glsl and lighting.glsl. The host part is ours, and so is doing it in
// one pass, where the original splits the colors in a second one.
//
// This shader needs Flutter 3.47 or newer, as glass.frag does.

#include <flutter/runtime_effect.glsl>

precision highp float;

// Must stay first. The engine fills it in when this runs as a filter.
uniform vec2 u_size;

// Where the texture sits, as in glass.frag.
uniform float u_origin_mode;
uniform vec2 u_view;
uniform vec4 u_clip;

// This pixel to a place in the lens's own space, and back. As in glass.frag,
// both are in physical pixels.
uniform vec4 u_to_shape;
uniform vec2 u_to_shape_shift;
uniform vec4 u_from_shape;
uniform vec2 u_from_shape_shift;
uniform float u_pixel;
uniform float u_ratio;

// From here on in logical pixels: the center and half the size.
uniform vec4 u_box;
uniform float u_radius;
// How far it has risen, how far it has grown, and how much it magnifies.
uniform vec3 u_state;
// How strongly it bends, splits colors, is outlined and throws a shadow.
uniform vec4 u_look;

// A place in the lens's space to a place in the picture of the labels, from 0 to
// 1. The last one is 0 without a picture.
uniform vec4 u_to_label;
uniform vec3 u_to_label_shift;

// What is behind the lens, with the glass it lies on.
uniform sampler2D u_texture;
// What is on that glass. The lens bends it by itself.
uniform sampler2D u_labels;

out vec4 fragColor;

vec2 hostShift() {
    if (u_origin_mode > 2.5) return vec2(0.0);
    vec2 clipOrigin = u_clip.xy - 0.5 * (u_size - u_clip.zw);
    if (u_origin_mode > 1.5) return clipOrigin;
    if (u_origin_mode > 0.5) return vec2(0.0);
    vec2 spare = u_size - u_view;
    return min(spare.x, spare.y) > -2.0 ? vec2(0.0) : clipOrigin;
}

vec3 groundAt(vec2 local) {
    vec2 point = local * u_ratio;
    vec2 p = u_from_shape.xy * point.x + u_from_shape.zw * point.y
           + u_from_shape_shift - hostShift();
    return texture(u_texture, clamp(p / u_size, vec2(0.0), vec2(1.0))).rgb;
}

vec4 labelAt(vec2 local) {
    vec2 uv = u_to_label.xy * local.x + u_to_label.zw * local.y
            + u_to_label_shift.xy;
    vec2 inside = step(vec2(0.0), uv) * step(uv, vec2(1.0));
    return texture(u_labels, clamp(uv, vec2(0.0), vec2(1.0)))
        * (inside.x * inside.y * u_to_label_shift.z);
}

// Continuous corners: a circle around the middle of the corner that eases into
// each edge. A side that is too short for it stays round, so the ends of a capsule
// are half circles and its long sides have shoulders.
const float SQUIRCLE = 0.8125;
const float HALF_PI = 1.5707963;

// How far out the curve is at an angle from the edge's own axis, for a radius of
// 1, and how that changes with the angle.
vec2 transition(float s, float psi) {
    float pa = HALF_PI - 0.7853982 * s;
    if (s < 1e-3 || psi <= pa) return vec2(1.0, 0.0);
    float span = HALF_PI + atan(s) - pa;
    float root = sqrt(1.0 + s * s);
    float m1 = s * root * span;
    float s2 = s * s;
    float k1 = s2 * (-0.76417 + s * (0.00658 + s * (1.63745 - 0.77474 * s)));
    float k2 = s2 * (0.29963 + s * (-0.15395 + s * (0.60184 + 0.57503 * s)));
    float u = clamp((psi - pa) / span, 0.0, 1.0);
    float u2 = u * u;
    float v = 1.0 - u;
    float hermite = 1.0 + u2 * ((3.0 - 2.0 * u) * (root - 1.0) + (u - 1.0) * m1);
    float dHermite = u * (6.0 * v * (root - 1.0) + (3.0 * u - 2.0) * m1);
    float bump = u2 * v * v;
    float dBump = 2.0 * u * v * v - 2.0 * u2 * v;
    return vec2(
        hermite + k1 * bump + k2 * bump * u,
        (dHermite + k1 * dBump + k2 * (dBump * u + bump)) / span
    );
}

// The normal that points out of the lens, and the distance to its edge: negative
// inside.
vec3 lensField(vec2 p) {
    vec2 rel = p - u_box.xy;
    vec2 h = u_box.zw;
    float r = max(min(u_radius, min(h.x, h.y)), 1e-2);
    vec2 side = vec2(rel.x < 0.0 ? -1.0 : 1.0, rel.y < 0.0 ? -1.0 : 1.0);
    vec2 q = rel * side - (h - r);
    // Along the long edge, and along the short one.
    vec2 smoothing = clamp(h / r - 1.0, 0.0, SQUIRCLE);
    float edge = max(q.x, q.y) - r;
    vec2 normal = q.x > q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
    if (q.y >= -smoothing.y * q.x && q.x >= -smoothing.x * q.y
        && dot(q, q) > 1e-8) {
        float span = length(q);
        vec2 u = q / span;
        float phi = atan(q.y, q.x);
        bool top = phi > 0.7853982;
        vec2 curve = top ? transition(smoothing.x, phi)
                         : transition(smoothing.y, HALF_PI - phi);
        float slope = (top ? curve.y : -curve.y) / curve.x;
        float stretch = inversesqrt(1.0 + slope * slope);
        normal = (u - slope * vec2(-u.y, u.x)) * stretch;
        edge = max((span - r * curve.x) * stretch, edge);
    } else if (max(q.x, q.y) <= 0.0) {
        // Lean toward every edge that is nearly as close, or it would fold
        // along the diagonal.
        float e = exp(-min(abs(q.x - q.y), 18.0));
        normal = normalize(q.x > q.y ? vec2(1.0, e) : vec2(e, 1.0));
    }
    return vec3(normal * side, edge);
}

float coverage(float d) {
    return 1.0 - smoothstep(-0.8 * u_pixel, 0.8 * u_pixel, d);
}

// How much of a pixel a thin line covers that fades from the edge outward.
float rimCoverage(float d, float width) {
    float e = 0.8 * u_pixel;
    if (d <= -e || d >= width + e) return 0.0;
    float strokes = 7.0 * (coverage(d - width * 0.173) + coverage(d - width * 0.827))
                  + 16.0 * coverage(d - width * 0.5);
    return max(strokes / 30.0 - coverage(d), 0.0);
}

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
const float HAIRLINE_WIDTH = 0.85;
const float SHINE = 0.198;
const float SHEEN = 0.099;
const float HAIRLINE = 0.38;
const float HAIRLINE_CAP = 0.3;

float hairline(vec3 behind, vec2 n, float d) {
    float strength = HAIRLINE * mix(HAIRLINE_CAP, 1.0, 1.0 - abs(n.y));
    return rimCoverage(d, HAIRLINE_WIDTH)
        * min(strength / max(dot(behind, LUMA), 0.35), 0.9);
}

// The light on the surface: shade inside the lit edge and along the flanks, a
// sheen at the top and the bottom, and a thin bright rim.
vec3 finish(vec3 seen, vec2 n, float d) {
    float within = max(-d, 0.0);
    float facing = -n.y;
    float alignment = abs(facing);
    float bump = within < 7.0 ? smoothstep(0.0, 7.0, within)
                              : 1.0 - smoothstep(7.0, 18.0, within);
    float flank = (1.0 - alignment) * (1.0 - smoothstep(5.0, 17.0, within));
    seen *= 1.0 - 0.019 * (max(facing, 0.0) * bump + flank);
    float shine = alignment * alignment * alignment;
    seen += (1.0 - seen) * SHEEN * shine * max(1.0 - within / 6.0, 0.0);
    float covered = max(coverage(d), 1e-4);
    seen = min(seen + SHINE * shine * rimCoverage(-d, 1.02) / covered, vec3(1.0));
    return seen * (1.0 - 0.16 * rimCoverage(-d, 0.9 * u_pixel) / covered);
}

// The cross section of the glass: a quarter of a circle.
float lensProfile(float within, float band) {
    float t = clamp(within / max(band, 1e-4), 0.0, 1.0);
    return 1.0 - sqrt(t * (2.0 - t));
}

// What is seen at a place, before the colors split. The glass below passes around
// the edge of the lens, while the labels curl inward.
vec3 seenAt(vec2 p, vec3 field) {
    vec2 n = field.xy;
    float cover = coverage(field.z);
    float lift = u_state.x;
    vec3 around = vec3(0.0);
    if (cover < 1.0) {
        around = groundAt(p);
        around *= 1.0 - 0.3 * lift * u_look.z * hairline(around, n, field.z);
        if (cover <= 0.0) return around;
    }
    float within = max(-field.z, 0.0);
    float size = 2.0 * min(u_box.z, u_box.w);
    float bend = lift * u_look.x;

    float inner = min(60.0, 0.15 * size) * bend
                * lensProfile(within, min(0.1 * size, 20.0) * lift);
    float below = 9.0 * u_state.y * lensProfile(within + inner, 36.0);
    vec3 seen = groundAt(p + n * (below * bend - inner));

    float material = 0.2 * size * bend * lensProfile(within, 0.16 * size);
    float content = 17.5 * bend * lensProfile(within + material, 11.2);
    vec2 at = u_box.xy + (p - n * (material + content) - u_box.xy)
            / max(u_state.z, 1e-3);
    vec4 label = labelAt(at);
    seen = label.rgb + seen * (1.0 - label.a);
    return mix(around, seen, cover);
}

vec3 seenFrom(vec2 p) {
    return seenAt(p, lensField(p));
}

// The lens at a place, in logical pixels.
vec4 lensAt(vec2 p) {
    float lift = u_state.x;
    if (lift <= 0.0) return vec4(0.0);
    vec3 field = lensField(p);
    vec2 n = field.xy;
    float d = field.z;
    float cover = coverage(d);

    // A soft shadow all around it, and a thin dark line. The shadow is measured from
    // the original's own page, whose lens has a wider one than its code.
    float shade = 0.0;
    if (cover < 1.0) {
        shade = 0.15 * lift * u_look.w * (1.0 - smoothstep(0.0, 17.0, d));
        float line = hairline(groundAt(p), n, d) * lift * u_look.z;
        shade += 0.3 * line * (1.0 - shade);
        shade += min((1.45 + 0.6 * abs(n.y)) * line, 0.95) * (1.0 - shade);
    }
    if (cover <= 0.0) {
        return vec4(0.0, 0.0, 0.0, shade);
    }

    float depth = max(-d, 0.0);
    float radius = min(u_box.z, u_box.w);
    vec3 seen = seenAt(p, field);
    const float band = 14.0;
    if (depth < band && u_look.y > 0.0) {
        // Seven images side by side, from red to blue. They lie 15 degrees off the
        // edge's own diagonal: along the top, red trails to the right.
        vec2 axis = vec2(
            -0.258819 * n.x + 0.965926 * n.y,
            0.965926 * n.x + 0.258819 * n.y
        );
        vec2 one = axis * (2.0 * radius * lift * u_look.y / 57.0);
        vec3 w1 = seenFrom(p + one);
        vec3 c1 = seenFrom(p - one);
        vec3 w2 = seenFrom(p + 2.0 * one);
        vec3 c2 = seenFrom(p - 2.0 * one);
        vec3 w3 = seenFrom(p + 3.0 * one);
        vec3 c3 = seenFrom(p - 3.0 * one);
        vec3 split = vec3(
            (w1.r + 2.0 * w2.r + 3.0 * w3.r) / 6.0,
            (3.0 * seen.g + 2.0 * (w1.g + c1.g) + w2.g + c2.g) / 9.0,
            (c1.b + 2.0 * c2.b + 3.0 * c3.b) / 6.0
        );
        float weight = (1.0 - depth / band) * smoothstep(0.0, u_pixel, depth);
        seen = mix(seen, split, weight * lift);
    }
    float lit = lift * (1.0 - smoothstep(0.16, 0.4, depth / max(radius, 1.0)));
    if (lit > 0.0) seen = mix(seen, finish(seen, n, d), lit);
    return vec4(seen * cover, cover + shade * (1.0 - cover));
}

// Without a `return`, which some drivers on Windows can't take next to a texture.
void main() {
    vec2 view = FlutterFragCoord().xy + hostShift();
    vec2 p = u_to_shape.xy * view.x + u_to_shape.zw * view.y + u_to_shape_shift;
    fragColor = lensAt(p / u_ratio);
}
