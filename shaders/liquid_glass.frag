#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

// Draw over a rectangle covering the whole window; pixels outside the card are transparent.
// Floats: size(0,1) card centre(2,3) card half-size(4,5) corner radius(6) scale = device pixel ratio(7).
// Sampler 0: sharp snapshot of the app, same area as the window. All lengths in logical px.
uniform vec2 uSize;
uniform vec2 uCentre;
uniform vec2 uHalf;
uniform float uRadius;
uniform float uScale;
uniform sampler2D uBg;

out vec4 fragColor;

float sdf(vec2 p) {
  vec2 q = abs(p) - uHalf + uRadius;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - uRadius;
}

vec3 frost(vec2 px, float radius) {
  vec3 sum = vec3(0.0);
  float total = 0.0;
  for (int i = 0; i < 40; i++) {
    float f = (float(i) + 0.5) / 40.0;
    float a = float(i) * 2.39996;
    vec2 o = vec2(cos(a), sin(a)) * sqrt(f) * radius;
    float w = 1.0 - f * 0.6;
    sum += texture(uBg, clamp((px + o) / uSize, 0.0, 1.0)).rgb * w;
    total += w;
  }
  return sum / total;
}

void main() {
  vec2 px = FlutterFragCoord().xy / uScale;
  vec2 p = px - uCentre;
  float d = sdf(p);

  if (d > 0.0) {
    // soft drop shadow
    float s = 0.38 * exp(-max(sdf(p - vec2(0.0, 12.0)), 0.0) / 22.0);
    fragColor = vec4(0.0, 0.0, 0.0, s);
    return;
  }

  vec2 n = normalize(vec2(sdf(p + vec2(1.0, 0.0)) - sdf(p - vec2(1.0, 0.0)),
                          sdf(p + vec2(0.0, 1.0)) - sdf(p - vec2(0.0, 1.0))) + 1e-5);

  // Curved bevel: light bends strongly near the rim, barely in the middle.
  float bevel = 34.0;
  float e = clamp(1.0 + d / bevel, 0.0, 1.0);
  float bend = e * e * e * 46.0;
  vec2 at = px - n * bend;
  float blur = mix(14.0, 3.0, e);

  vec3 col;
  col.r = frost(at - n * e * 3.0, blur).r;   // slight colour separation at the rim
  col.g = frost(at, blur).g;
  col.b = frost(at + n * e * 3.0, blur).b;

  float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
  col = mix(vec3(l), col, 1.35);             // richer colour through the glass
  col = mix(col, vec3(1.0), 0.16);           // lighter glass tint for dark UI
  col *= mix(1.0, 0.80, smoothstep(0.45, 0.85, l)); // keep white text readable

  // Specular rim, lit from top-left with a weaker bounce bottom-right.
  float rim = smoothstep(-2.4, -0.4, d);
  float facing = dot(n, normalize(vec2(-0.55, -0.83)));
  float light = pow(max(facing, 0.0), 3.0) + 0.55 * pow(max(-facing, 0.0), 3.0);
  col += rim * (0.16 + 0.68 * light);
  col += e * e * 0.12 * light;               // inner glow

  float alpha = 1.0 - smoothstep(-1.0, 0.0, d);
  fragColor = vec4(col * alpha, alpha);
}
