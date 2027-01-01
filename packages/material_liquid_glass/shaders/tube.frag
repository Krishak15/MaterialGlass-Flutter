#version 460 core

// One line of text as a bent glass tube: quadratic curves with a radius at each
// end, which melt into each other where they come close.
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

// This pixel to a place in the tube's own space, and back. As in glass.frag,
// both are in physical pixels, and so is all that follows.
uniform vec4 u_to_shape;
uniform vec2 u_to_shape_shift;
uniform vec4 u_from_shape;
uniform vec2 u_from_shape_shift;
// How large one pixel is in the tube's space.
uniform float u_pixel;
// Physical pixels for each logical one.
uniform float u_ratio;

// The part of the tube that this draw is for: left, top, right, bottom. Neighbors
// are drawn a little over their sides, and a pixel there belongs to one of them.
uniform vec4 u_tile;

// The thickest glass that still bends light more.
uniform float u_bend;
// A piece that is farther than this from a point has no part in the glass there.
uniform float u_far;
// How strongly the glass takes on the color is in its alpha.
uniform vec4 u_tint;
uniform float u_shadow;

// How many of the pieces are used.
uniform float u_count;
// Start and control point.
uniform vec4 u_from[40];
// End point, then the radius at each end.
uniform vec4 u_to[40];
// How far a piece melts into others, and how far it gets from its chord, its
// radius included. The latter is negative where a run starts.
uniform vec2 u_more[40];

uniform sampler2D u_texture;

out vec4 fragColor;

const int MAX_PIECES = 40;
// No depth at all.
const float NOTHING = -1.0e5;

vec2 hostShift() {
    if (u_origin_mode > 2.5) return vec2(0.0);
    vec2 clipOrigin = u_clip.xy - 0.5 * (u_size - u_clip.zw);
    if (u_origin_mode > 1.5) return clipOrigin;
    if (u_origin_mode > 0.5) return vec2(0.0);
    vec2 spare = u_size - u_view;
    return min(spare.x, spare.y) > -2.0 ? vec2(0.0) : clipOrigin;
}

// What is behind the glass at a place in the tube's space.
vec3 behind(vec2 point, vec2 shift) {
    vec2 p = u_from_shape.xy * point.x + u_from_shape.zw * point.y
           + u_from_shape_shift - shift;
    return texture(u_texture, clamp(p / u_size, vec2(0.0), vec2(1.0))).rgb;
}

// Melts a run into what is there already: its depth, its slope, its radius and how
// far it melts. Two strands side by side have opposite slopes between them and
// melt most. Where slopes agree, one just goes on into the other.
void join(inout float d, inout vec2 v, inout float r, inout float m,
          float d2, vec2 v2, float r2, float m2) {
    float same = dot(v, v2) / max(length(v) * length(v2), 1.0e-4);
    float k = max(m, m2) * 0.75 * (1.0 - same) + 1.0e-3;
    float h = max(k - abs(d - d2), 0.0) / k;
    float more = h * h * h * k / 6.0;
    // The share of the one farther away.
    float w = 0.5 * h * h;
    float f = d2 > d ? 1.0 - w : w;
    d = max(d, d2) + more;
    v = mix(v, v2, f);
    r = mix(r, r2, f) + more;
    m = mix(m, m2, f);
}

// Where along its curve a piece is nearest, as a first guess: where the curve
// passes the point along the chord.
float firstGuess(vec2 toPoint, vec2 chord, vec2 a, vec2 b) {
    float g1 = dot(a, chord);
    float g2 = dot(b, chord);
    float u = clamp(dot(toPoint, chord), 0.0, dot(chord, chord));
    float root = sqrt(max(g1 * g1 + g2 * u, 0.0));
    return clamp(u / max(g1 + root, 1.0e-4), 0.0, 1.0);
}

// One of Newton's steps towards it.
float nearer(float t, vec2 toPoint, vec2 a, vec2 b) {
    vec2 q = t * (2.0 * a + t * b) - toPoint;
    vec2 dq = 2.0 * (a + t * b);
    float g = dot(dq, dq);
    float h = max(g + 2.0 * dot(q, b), 0.3 * g);
    return clamp(t - dot(q, dq) / max(h, 1.0e-4), 0.0, 1.0);
}

// The most a piece can hold of a point, which is quick to tell.
float mostDepth(vec2 toPoint, vec2 chord, float girth) {
    float along = dot(toPoint, chord) / max(dot(chord, chord), 1.0e-4);
    return girth - length(toPoint - clamp(along, 0.0, 1.0) * chord);
}

// How deep a point is in the glass, positive inside. Also its slope there, from 0
// in the middle to 1 at the edge, and the radius.
float field(vec2 p, out vec2 v, out float r) {
    float d = NOTHING;
    float m = 0.0;
    v = vec2(0.0);
    r = 1.0;
    // The same for the run at hand.
    float runD = -u_far;
    float runM = 0.0;
    vec2 runV = vec2(0.0);
    float runR = 1.0;
    for (int i = 0; i < MAX_PIECES; i++) {
        if (float(i) >= u_count) break;
        vec2 more = u_more[i];
        if (more.y < 0.0 && runD > -u_far) {
            if (d <= NOTHING) {
                d = runD;
                v = runV;
                r = runR;
                m = runM;
            } else {
                join(d, v, r, m, runD, runV, runR, runM);
            }
            runD = -u_far;
        }
        vec4 from = u_from[i];
        vec4 to = u_to[i];
        vec2 chord = to.xy - from.xy;
        vec2 toPoint = p - from.xy;
        if (mostDepth(toPoint, chord, abs(more.y)) <= runD) continue;
        vec2 a = from.zw - from.xy;
        vec2 b = chord - 2.0 * a;
        float t = firstGuess(toPoint, chord, a, b);
        t = nearer(t, toPoint, a, b);
        t = nearer(t, toPoint, a, b);
        t = nearer(t, toPoint, a, b);
        vec2 q = toPoint - t * (2.0 * a + t * b);
        float away = length(q);
        float radius = mix(to.z, to.w, t);
        if (radius - away > runD) {
            runD = radius - away;
            runV = q / max(max(radius, away), 1.0e-4);
            runR = radius;
            runM = more.x;
        }
    }
    if (runD > -u_far) {
        if (d <= NOTHING) {
            d = runD;
            v = runV;
            r = runR;
        } else {
            join(d, v, r, m, runD, runV, runR, runM);
        }
    }
    return d;
}

// How deep a point is, for the shadow: nothing melts, and less than [least] is as
// good as that.
float hardDepth(vec2 p, float least) {
    float d = least;
    for (int i = 0; i < MAX_PIECES; i++) {
        if (float(i) >= u_count) break;
        vec4 from = u_from[i];
        vec4 to = u_to[i];
        vec2 chord = to.xy - from.xy;
        vec2 toPoint = p - from.xy;
        if (mostDepth(toPoint, chord, abs(u_more[i].y)) <= d) continue;
        vec2 a = from.zw - from.xy;
        vec2 b = chord - 2.0 * a;
        float t = nearer(firstGuess(toPoint, chord, a, b), toPoint, a, b);
        d = max(d, mix(to.z, to.w, t) - length(toPoint - t * (2.0 * a + t * b)));
    }
    return d;
}

// How far light goes sideways on its way through.
vec2 bent(vec3 n, float ior, float thick) {
    vec3 ray = refract(vec3(0.0, 0.0, -1.0), n, 1.0 / ior);
    return ray.xy / -ray.z * thick * (n.z + 1.6) * 1.15;
}

vec3 lit(vec2 p, vec2 v, float r, vec2 shift) {
    float slope = min(length(v), 0.995);
    v *= slope / max(length(v), 1.0e-4);
    vec3 n = vec3(v, sqrt(1.0 - slope * slope));
    float thick = min(r, u_bend);
    vec3 color = vec3(
        behind(p + bent(n, 1.36, thick), shift).r,
        behind(p + bent(n, 1.41, thick), shift).g,
        behind(p + bent(n, 1.46, thick), shift).b
    );
    float grey = dot(color, vec3(0.2126, 0.7152, 0.0722));
    color = clamp(mix(vec3(grey), color, 1.18), 0.0, 1.0);
    color = mix(color, u_tint.rgb, u_tint.a);

    vec2 light = normalize(vec2(-0.55, -0.84));
    // 1 at the edge towards the light.
    float facing = dot(v, light);
    // Light gathers on the far side.
    float gather = smoothstep(0.15, 0.95, -facing) * (1.0 - smoothstep(0.9, 1.0, slope));
    color += (color * 0.35 + 0.10) * gather;
    color *= 1.0 - 0.16 * smoothstep(-0.1, 0.9, facing);
    // A thin dark wall.
    color *= 1.0 - 0.42 * smoothstep(0.80, 1.0, slope);
    float fresnel = pow(1.0 - n.z, 3.0);
    color = mix(color, vec3(mix(0.25, 1.0, smoothstep(-0.3, 1.0, facing))), fresnel * 0.55);

    vec3 toEye = vec3(0.0, 0.0, 1.0);
    vec3 halfway = normalize(normalize(vec3(light * 0.95, 0.9)) + toEye);
    float shine = pow(max(dot(n, halfway), 0.0), 110.0) * 0.95;
    // A weaker one from the other side.
    halfway = normalize(normalize(vec3(-light * 1.25, 0.55)) + toEye);
    shine += pow(max(dot(n, halfway), 0.0), 60.0) * 0.35;
    color += (1.0 - color) * clamp(shine, 0.0, 1.0);
    return clamp(color, 0.0, 1.0);
}

vec4 tube(vec2 p, vec2 shift) {
    vec2 v;
    float r;
    float d = field(p, v, r);
    float edge = 0.75 * u_pixel;
    float mask = smoothstep(-edge, edge, d);
    vec4 glass = vec4(0.0);
    if (mask > 0.0) glass = vec4(lit(p, v, r, shift) * mask, mask);
    if (mask < 1.0 && u_shadow > 0.0) {
        // These lengths are in tube_surface.dart as well.
        float blur = 4.55 * u_ratio;
        float deep = hardDepth(p - vec2(1.05, 3.5) * u_ratio, -blur);
        glass.a += smoothstep(-blur, 0.7 * blur, deep) * u_shadow * (1.0 - mask);
    }
    return glass;
}

void main() {
    vec2 shift = hostShift();
    vec2 seen = FlutterFragCoord().xy;
    // The box that a filter is drawn in can start anywhere in a pixel, but it ends
    // up on whole ones. This is the center of the pixel that it ends up in.
    if (u_origin_mode < 2.5) seen = floor(seen - 0.496) + 0.5;
    seen += shift;
    vec2 p = u_to_shape.xy * seen.x + u_to_shape.zw * seen.y + u_to_shape_shift;
    vec4 color = vec4(0.0);
    if (p.x >= u_tile.x && p.y >= u_tile.y && p.x < u_tile.z && p.y < u_tile.w) {
        color = tube(p, shift);
    }
    fragColor = color;
}
