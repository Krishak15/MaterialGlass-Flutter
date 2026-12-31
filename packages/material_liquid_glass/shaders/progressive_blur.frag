#version 460 core

// A blur that is strongest at one edge of a box and fades to nothing away from
// it. One direction at a time: draw it once across and once down.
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

// This pixel to a place in the box's own space, and back. As in glass.frag,
// both are in physical pixels, and so is all that follows.
uniform vec4 u_to_shape;
uniform vec2 u_to_shape_shift;
uniform vec4 u_from_shape;
uniform vec2 u_from_shape_shift;

uniform vec2 u_box;
// Where the edge is, which way is in (1 or -1), how far the blur reaches, and its
// sigma at the edge.
uniform vec4 u_edge;
// How much of the reach stays as blurred as the edge, from 0 to 1, and how fast it
// fades from there.
uniform vec2 u_fade;
// Which way this pass blurs.
uniform vec2 u_axis;

uniform sampler2D u_texture;

out vec4 fragColor;

const int SIDE = 24;
// How many sigmas the reads cover.
const float REACH = 2.6;

vec2 hostShift() {
    if (u_origin_mode > 2.5) return vec2(0.0);
    vec2 clipOrigin = u_clip.xy - 0.5 * (u_size - u_clip.zw);
    if (u_origin_mode > 1.5) return clipOrigin;
    if (u_origin_mode > 0.5) return vec2(0.0);
    vec2 spare = u_size - u_view;
    return min(spare.x, spare.y) > -2.0 ? vec2(0.0) : clipOrigin;
}

// Mirrors at the sides of the box, so nothing from beside it gets in and no
// single row of pixels is drawn out.
vec4 at(vec2 point, vec2 shift) {
    vec2 p = abs(point);
    p = abs(u_box - abs(u_box - p));
    p = u_from_shape.xy * p.x + u_from_shape.zw * p.y + u_from_shape_shift - shift;
    return texture(u_texture, clamp(p / u_size, vec2(0.0), vec2(1.0)));
}

void main() {
    vec2 shift = hostShift();
    vec2 seen = FlutterFragCoord().xy + shift;
    vec2 point = u_to_shape.xy * seen.x + u_to_shape.zw * seen.y + u_to_shape_shift;
    float away = clamp((point.y - u_edge.x) * u_edge.y / u_edge.z, 0.0, 1.0);
    away = clamp((away - u_fade.x) / max(1.0 - u_fade.x, 0.001), 0.0, 1.0);
    float sigma = u_edge.w * pow(1.0 - away, u_fade.y);
    vec4 sum = at(point, shift);
    if (sigma > 0.2) {
        float total = 1.0;
        for (int i = 1; i <= SIDE; i++) {
            float x = REACH * float(i) / float(SIDE);
            float weight = exp(-0.5 * x * x);
            vec2 off = u_axis * (x * sigma);
            sum += weight * (at(point + off, shift) + at(point - off, shift));
            total += 2.0 * weight;
        }
        sum /= total;
    }
    fragColor = sum;
}
