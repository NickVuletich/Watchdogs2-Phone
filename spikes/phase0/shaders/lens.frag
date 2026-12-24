#version 460 core
#include <flutter/runtime_effect.glsl>
// Live halftone filter. The engine sets uSize and uInput for ImageFilter.shader.
precision highp float;
uniform vec2 uSize;
uniform float uCell;
uniform sampler2D uInput;
out vec4 fragColor;

void main() {
  vec2 px = FlutterFragCoord().xy;
  float s = 0.5, c = 0.8660254;
  mat2 r = mat2(c, -s, s, c);
  vec2 g = r * px / uCell;
  vec2 centre = transpose(r) * ((floor(g) + 0.5) * uCell);
  vec2 uv = clamp(centre / uSize, 0.0, 1.0);
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  vec3 src = texture(uInput, uv).rgb;
  float luma = dot(src, vec3(0.299, 0.587, 0.114));
  float d = length(fract(g) - 0.5);
  float ink = 1.0 - smoothstep(-0.06, 0.06, d - sqrt(luma) * 0.68);
  vec3 tint = mix(vec3(1.0, 0.416, 0.239), vec3(0.945, 0.937, 0.910), smoothstep(0.35, 0.8, luma));
  fragColor = vec4(mix(vec3(0.047, 0.051, 0.063), tint, ink), 1.0);
}
