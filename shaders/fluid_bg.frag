// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;
uniform float uMix;

// Current palette (5 colors, RGB 0..1)
uniform vec3 uC0;
uniform vec3 uC1;
uniform vec3 uC2;
uniform vec3 uC3;
uniform vec3 uC4;

// Previous palette for smooth ~800ms cross-fade without black flash
uniform vec3 uP0;
uniform vec3 uP1;
uniform vec3 uP2;
uniform vec3 uP3;
uniform vec3 uP4;

out vec4 fragColor;

// Smooth 2D value noise
float hash21(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  float a = hash21(i);
  float b = hash21(i + vec2(1.0, 0.0));
  float c = hash21(i + vec2(0.0, 1.0));
  float d = hash21(i + vec2(1.0, 1.0));
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Fractional Brownian Motion (3 octaves for soft organic warp)
float fbm(vec2 p) {
  float v = 0.0;
  float amp = 0.5;
  mat2 rot = mat2(0.80, -0.60, 0.60, 0.80);
  for (int i = 0; i < 3; i++) {
    v += amp * noise(p);
    p = rot * p * 1.9;
    amp *= 0.5;
  }
  return v;
}

void main() {
  vec2 uv = FlutterFragCoord().xy / max(uSize, vec2(1.0));
  float aspect = uSize.x / max(uSize.y, 1.0);
  vec2 p = vec2((uv.x - 0.5) * aspect, uv.y - 0.5);

  // Tunable slow viscous organic motion
  float t = uTime * 0.085;

  // Deeper domain-warped coordinates for viscous fluid ribbons
  vec2 q = vec2(
    fbm(p * 1.45 + vec2(t * 0.75, -t * 0.45)),
    fbm(p * 1.45 + vec2(-t * 0.55, t * 0.65) + vec2(5.2, 1.3))
  );
  vec2 r = vec2(
    fbm(p * 1.25 + 2.2 * q + vec2(1.7, 9.2) + t * 0.35),
    fbm(p * 1.25 + 2.2 * q + vec2(8.3, 2.8) - t * 0.30)
  );

  // Blend previous and current palettes smoothly
  vec3 c0 = mix(uP0, uC0, uMix);
  vec3 c1 = mix(uP1, uC1, uMix);
  vec3 c2 = mix(uP2, uC2, uMix);
  vec3 c3 = mix(uP3, uC3, uMix);
  vec3 c4 = mix(uP4, uC4, uMix);

  // Boost contrast between deep base and vibrant organic lobes
  vec3 base = c0 * 0.58;
  float w1 = smoothstep(0.32, 0.70, fbm(p * 1.05 + r));
  float w2 = smoothstep(0.34, 0.72, q.x);
  float w3 = smoothstep(0.34, 0.72, q.y);
  float w4 = smoothstep(0.36, 0.78, length(r - vec2(0.5)) * 1.35);

  vec3 col = mix(base, c1, w1 * 0.92);
  col = mix(col, c2, w2 * 0.85);
  col = mix(col, c3, w3 * 0.78);
  col = mix(col, c4, w4 * 0.65);

  // Subtle dark vignette so white text & controls remain crisp and readable
  float vig = smoothstep(1.38, 0.22, length(p));
  col *= mix(0.54, 1.0, vig);

  // Clamp peak luminance so bright/white covers never wash out white UI text
  float lum = dot(col, vec3(0.299, 0.587, 0.114));
  if (lum > 0.44) {
    col *= 0.44 / lum;
  }

  // Interleaved gradient noise dithering to eliminate 8-bit banding
  float dither = fract(52.9829189 * fract(dot(FlutterFragCoord().xy, vec2(0.06711056, 0.00583715))));
  col += (dither - 0.5) / 255.0;

  fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
