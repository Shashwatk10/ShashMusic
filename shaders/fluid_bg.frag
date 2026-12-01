#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

// Uniform float order: size(0,1) time(2) c0(3-5) c1(6-8) c2(9-11) c3(12-14). Colours are 0..1 RGB.
uniform vec2 uSize;
uniform float uTime;   // seconds
uniform vec3 uC0;      // darkest / base
uniform vec3 uC1;
uniform vec3 uC2;
uniform vec3 uC3;

out vec4 fragColor;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
             mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Keep bright covers dim enough for white text.
vec3 limit(vec3 c) {
  float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
  return c * min(1.0, 0.42 / max(l, 0.001));
}

float blob(vec2 p, vec2 centre, float radius) {
  vec2 d = p - centre;
  return exp(-dot(d, d) / (radius * radius));
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  float aspect = uSize.x / uSize.y;
  vec2 p = vec2(uv.x * aspect, uv.y);
  float t = uTime * 0.16;

  // Two gentle low-frequency warps give the liquid motion without visible shapes.
  vec2 q = vec2(noise(p * 1.1 + vec2(t, 0.0)), noise(p * 1.1 + vec2(5.2, -t))) - 0.5;
  vec2 r = vec2(noise((p + q) * 1.5 + vec2(-t * 0.7, 3.1)), noise((p + q) * 1.5 + vec2(8.3, t * 0.9))) - 0.5;
  vec2 w = p + q * 0.55 + r * 0.35;

  vec2 a = vec2(aspect * (0.78 + 0.16 * sin(t * 1.3)), 0.28 + 0.22 * cos(t * 1.1));
  vec2 b = vec2(aspect * (0.55 + 0.25 * cos(t * 0.9 + 2.0)), 0.80 + 0.18 * sin(t * 1.4));
  vec2 c = vec2(aspect * (0.18 + 0.14 * sin(t * 0.8 + 4.0)), 0.35 + 0.25 * sin(t * 1.0 + 1.0));

  vec3 col = limit(uC0);
  col = mix(col, limit(uC1), blob(w, a, 0.75));
  col = mix(col, limit(uC2), blob(w, b, 0.60) * 0.85);
  col = mix(col, limit(uC3), blob(w, c, 0.50) * 0.70);

  // Darker behind lyrics (left) and behind the controls (bottom).
  col *= mix(0.42, 1.0, smoothstep(0.05, 0.85, uv.x));
  col *= mix(1.0, 0.55, smoothstep(0.55, 1.0, uv.y));

  // Dither against banding.
  col += (hash(FlutterFragCoord().xy) - 0.5) / 255.0;
  fragColor = vec4(col, 1.0);
}
