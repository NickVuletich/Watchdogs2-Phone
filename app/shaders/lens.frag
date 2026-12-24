#version 460 core
#include <flutter/runtime_effect.glsl>
// Photo and camera filters. As an ImageFilter, the engine sets uSize and uInput.
precision highp float;
uniform vec2 uSize;
uniform float uCell;
uniform float uMode;   // 1 halftone, 2 xerox, 3 duotone, 4 misprint, 5 blueprint
uniform vec3 uA;
uniform vec3 uB;
uniform sampler2D uInput;
out vec4 fragColor;

vec3 at(vec2 px) {
  vec2 uv = clamp(px / uSize, 0.001, 0.999);
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  return texture(uInput, uv).rgb;
}
float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
float curve(float v) { return clamp((v - 0.06) * 1.18, 0.0, 1.0); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

float dots(vec2 px, float an, float cell, vec3 pick, out float v) {
  float s = sin(an), c = cos(an);
  mat2 r = mat2(c, -s, s, c), inv = mat2(c, s, -s, c);
  vec2 g = r * px / cell;
  v = curve(dot(at(inv * ((floor(g) + 0.5) * cell)), pick));
  float e = 0.9 / cell;
  return 1.0 - smoothstep(-e, e, length(fract(g) - 0.5) - sqrt(v) * 0.71);
}
void main() {
  vec2 px = FlutterFragCoord().xy;
  vec3 ink = vec3(0.047, 0.051, 0.063), paper = vec3(0.945, 0.937, 0.910);
  vec3 grey = vec3(0.299, 0.587, 0.114);
  float v;
  vec3 col;
  if (uMode < 1.5) {
    float d = dots(px, 0.52, uCell, grey, v);
    col = mix(ink, mix(uA, paper, smoothstep(0.42, 0.85, v)), d);
  } else if (uMode < 2.5) {
    vec3 c = at(px);
    float n = (hash(floor(px)) - 0.5) * 0.34;
    float edge = luma(c) - luma(at(px + vec2(1.5, 1.5)));
    float on = step(0.46, curve(luma(c)) + n * 0.8 + edge * 2.0);
    col = mix(ink, paper, on);
    col *= 1.0 - 0.10 * step(0.985, hash(vec2(floor(px.y * 0.5), 3.0)));
  } else if (uMode < 3.5) {
    float l = curve(luma(at(px)));
    col = l < 0.5 ? mix(ink, uB, l * 2.0) : mix(uB, mix(uA, paper, 0.35), (l - 0.5) * 2.0);
    col += (hash(px) - 0.5) * 0.06;
  } else if (uMode < 4.5) {
    float k = uCell * 0.6;
    col = vec3(at(px + vec2(k, 0.0)).r, at(px).g, at(px - vec2(k, k * 0.5)).b);
    col = mix(vec3(luma(col)), col, 1.35);
    float d = dots(px, 0.8, uCell * 0.8, vec3(1.0, 0.0, 0.0), v);
    col = mix(col, uA, d * 0.35 * smoothstep(0.3, 0.8, v));
  } else {
    float e = 1.4;
    float gx = luma(at(px + vec2(e, 0.0))) - luma(at(px - vec2(e, 0.0)));
    float gy = luma(at(px + vec2(0.0, e))) - luma(at(px - vec2(0.0, e)));
    float edge = smoothstep(0.05, 0.22, length(vec2(gx, gy)));
    vec2 g = abs(fract(px / (uCell * 4.0)) - 0.5);
    float grid = smoothstep(0.47, 0.5, max(g.x, g.y)) * 0.18;
    col = mix(vec3(0.055, 0.13, 0.20) + luma(at(px)) * vec3(0.05, 0.16, 0.22), paper, max(edge, grid));
  }
  fragColor = vec4(col, 1.0);
}
