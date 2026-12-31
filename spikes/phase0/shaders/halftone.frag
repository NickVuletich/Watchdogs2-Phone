#version 460 core
#include <flutter/runtime_effect.glsl>
// Procedural print-shop background: two misregistered halftone screens.
precision highp float;
uniform vec2 uSize;
uniform float uTime;
uniform float uCell;
out vec4 fragColor;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
             mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float field(vec2 uv) {
  float n = noise(uv * 3.0 + uTime * 0.15) * 0.6 + noise(uv * 7.0 - uTime * 0.1) * 0.4;
  return clamp(n * 1.3 - 0.15 + 0.25 * sin(uv.y * 4.0 + uTime * 0.6), 0.0, 1.0);
}
float dots(vec2 px, float angle, float value) {
  float s = sin(angle), c = cos(angle);
  vec2 g = mat2(c, -s, s, c) * px / uCell;
  float d = length(fract(g) - 0.5);
  return 1.0 - smoothstep(-0.06, 0.06, d - sqrt(value) * 0.62);
}
void main() {
  vec2 px = FlutterFragCoord().xy;
  vec2 uv = px / uSize.x;
  vec3 col = vec3(0.047, 0.051, 0.063);
  float a = dots(px, 0.26, field(uv));
  float b = dots(px + vec2(3.0, 2.0), 1.31, field(uv + 0.8) * 0.7);
  col = mix(col, vec3(1.0, 0.416, 0.239), a * 0.85);
  col = mix(col, vec3(0.247, 0.851, 0.769), b * 0.55);
  fragColor = vec4(col, 1.0);
}
