#version 460 core
#include <flutter/runtime_effect.glsl>
// Two halftone plates over ink. Every wallpaper, cover and card uses this.
precision highp float;
uniform vec2 uSize;
uniform float uTime;
uniform float uCell;
uniform float uScene;   // 0 fog, 1 skyline, 2 rings, 3 tide, 4 blocks, 5 ridge
uniform float uSeed;
uniform float uShade;   // darkens the lower part, for text on top
uniform vec3 uInk;
uniform vec3 uA;
uniform vec3 uB;
out vec4 fragColor;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + uSeed * 1.37) * 43758.5453); }
float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
             mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.6 + noise(p * 2.3 + 4.0) * 0.28 + noise(p * 5.1) * 0.12; }

// x = plate A, y = plate B, both 0..1. uv.x runs 0..1, uv.y keeps the aspect.
vec2 scene(vec2 uv, float h) {
  float t = uTime;
  if (uScene < 0.5) {
    float n = fbm(uv * 2.4 + vec2(t * 0.03, -t * 0.02));
    float m = fbm(uv * 3.1 + vec2(5.0 - t * 0.025, t * 0.015));
    return vec2(smoothstep(0.35, 0.95, n), smoothstep(0.4, 0.95, m));
  }
  if (uScene < 1.5) {
    float hz = h * 0.56;
    vec2 sun = vec2(0.5 + 0.22 * (hash(vec2(3, 9)) - 0.5) * 2.0, hz * 0.62);
    float d = length(uv - sun);
    float disc = 1.0 - smoothstep(0.235, 0.25, d);
    float glow = exp(-d * 2.6) * 0.62;
    float a = max(glow, disc * (0.62 + 0.38 * smoothstep(sun.y + 0.25, sun.y - 0.25, uv.y)));
    float b = 0.0;
    for (int k = 0; k < 2; k++) {
      float n = k == 0 ? 11.0 : 17.0;
      float col = floor(uv.x * n + float(k) * 0.4);
      float top = hz - (0.09 + 0.44 * hash(vec2(col, 7.0 + float(k)))) * (k == 0 ? 1.0 : 0.62) * min(1.0, h);
      float inside = step(top, uv.y) * step(uv.y, hz);
      if (inside > 0.5) {
        a = k == 0 ? 0.05 : 0.0;
        vec2 w = vec2(fract(uv.x * n * 4.0), fract(uv.y * 60.0));
        float lit = step(0.72, hash(vec2(floor(uv.x * n * 4.0), floor(uv.y * 60.0))));
        b = k == 0 ? 0.34 : 0.14 + lit * step(0.3, w.x) * step(0.35, w.y) * 0.86;
      }
    }
    if (uv.y > hz) {
      float r = uv.y - hz;
      float wob = sin(uv.y * 90.0 + t * 1.2) * 0.012 * (1.0 + r * 5.0);
      float refl = exp(-abs(uv.x + wob - sun.x) * (5.0 - r * 3.0)) * exp(-r * 2.4);
      a = refl * 0.85;
      b = 0.22 * exp(-r * 3.0) + 0.08 * noise(vec2(uv.x * 9.0, uv.y * 40.0 + t * 0.4));
    }
    return vec2(a, b);
  }
  if (uScene < 2.5) {
    vec2 c = vec2(0.3 + 0.4 * hash(vec2(1, 2)), h * (0.3 + 0.3 * hash(vec2(2, 1))));
    float d = length(uv - c), d2 = length(uv - c - vec2(0.32, 0.28));
    float a = 0.5 + 0.5 * sin(d * 34.0 - t * 0.9);
    float b = 0.5 + 0.5 * sin(d2 * 26.0 + t * 0.7);
    return vec2(a * exp(-d * 1.4), b * exp(-d2 * 1.8));
  }
  if (uScene < 3.5) {
    float w = sin(uv.x * 7.0 + t * 0.3 + uSeed) * 0.05 + sin(uv.x * 17.0 - t * 0.4) * 0.018;
    float a = 0.5 + 0.5 * sin((uv.y + w) * 40.0);
    float b = 0.5 + 0.5 * sin((uv.y - w * 1.8) * 31.0 + 1.6);
    float fade = smoothstep(0.0, h, uv.y);
    return vec2(a * (1.0 - fade * 0.7) * 0.9, b * (0.25 + fade * 0.6));
  }
  if (uScene < 4.5) {
    float n = 5.0 + floor(hash(vec2(8, 8)) * 4.0);
    vec2 g = floor(uv * n);
    float r = hash(g), s = hash(g + 9.0);
    vec2 f = fract(uv * n);
    float shape = s < 0.4 ? f.x : s < 0.7 ? 1.0 - length(f - 0.5) * 1.7 : f.y;
    float pulse = 0.85 + 0.15 * sin(t * 0.8 + r * 20.0);
    return vec2(r > 0.45 ? clamp(shape, 0.0, 1.0) * pulse : 0.03, r < 0.62 ? clamp(1.0 - shape, 0.0, 1.0) * 0.75 : 0.02);
  }
  float a = exp(-length(uv - vec2(0.68, h * 0.24)) * 3.4) * 0.95;
  float b = 0.0;
  for (int i = 0; i < 4; i++) {
    float fi = float(i);
    float ridge = h * (0.42 + fi * 0.13) - fbm(vec2(uv.x * (2.0 + fi) + fi * 7.0 + t * 0.01 * (fi + 1.0), fi)) * 0.3 * min(1.0, h);
    if (uv.y > ridge) {
      a = 0.30 - fi * 0.09;
      b = 0.16 + fi * 0.17 - (uv.y - ridge) * 0.7;
    }
  }
  return clamp(vec2(a, b), 0.0, 1.0);
}

vec2 toGrid(vec2 px, float an) { float s = sin(an), c = cos(an); return mat2(c, -s, s, c) * px / uCell; }
vec2 fromGrid(vec2 g, float an) { float s = sin(an), c = cos(an); return mat2(c, s, -s, c) * g * uCell; }

float plate(vec2 px, float an, float v) {
  float d = length(fract(toGrid(px, an)) - 0.5);
  float e = 0.9 / uCell;
  return v <= 0.012 ? 0.0 : 1.0 - smoothstep(-e, e, d - sqrt(v) * 0.70);
}
void main() {
  vec2 px = FlutterFragCoord().xy;
  float h = uSize.y / uSize.x;
  // Sample once per dot so edges break into clean circles.
  vec2 ca = fromGrid(floor(toGrid(px, 0.26)) + 0.5, 0.26);
  vec2 off = vec2(uCell * 0.33, uCell * 0.22);
  vec2 cb = fromGrid(floor(toGrid(px + off, 1.31)) + 0.5, 1.31) - off;
  float shadeA = 1.0 - uShade * smoothstep(0.42, 0.72, ca.y / uSize.y);
  float shadeB = 1.0 - uShade * smoothstep(0.42, 0.72, cb.y / uSize.y);
  float a = plate(px, 0.26, scene(ca / uSize.x, h).x * shadeA);
  float b = plate(px + off, 1.31, scene(cb / uSize.x, h).y * shadeB);
  vec3 col = uInk;
  col = mix(col, uA, a);
  // The second ink is translucent, so overlaps make a third colour.
  col = mix(col, a > 0.5 ? mix(uA, uB, 0.55) * 0.86 : uB, b * 0.88);
  fragColor = vec4(col, 1.0);
}
