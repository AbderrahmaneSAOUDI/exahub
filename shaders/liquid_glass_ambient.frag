#include <flutter/runtime_effect.glsl>

uniform vec2 u_size;
uniform float u_isDark;
uniform vec4 u_baseTop;
uniform vec4 u_baseBottom;
uniform vec4 u_topGlow;
uniform vec4 u_bottomGlow;
uniform vec4 u_rightGlow;
uniform vec4 u_waveColor;

out vec4 fragColor;

float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

float radialFalloff(vec2 uv, vec2 center, vec2 radii, float power) {
  vec2 d = (uv - center) / radii;
  float dist = length(d);
  float t = clamp(1.0 - dist, 0.0, 1.0);
  return pow(t, power);
}

float upperWaveY(float x) {
  float t = clamp(x, 0.0, 1.0);
  return (1.0 - t) * (1.0 - t) * 0.805 +
         2.0 * (1.0 - t) * t * 0.838 +
         t * t * 0.962;
}

float lowerWaveY(float x) {
  float t = clamp(x, 0.0, 1.0);
  return (1.0 - t) * (1.0 - t) * 0.868 +
         2.0 * (1.0 - t) * t * 0.902 +
         t * t * 1.012;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 safeSize = max(u_size, vec2(1.0));
  vec2 uv = frag / safeSize;

  // Base smooth diagonal wash.
  float diag = clamp(uv.x * 0.42 + uv.y * 0.72, 0.0, 1.0);
  vec3 col = mix(u_baseTop.rgb, u_baseBottom.rgb, smoothstep(0.0, 1.0, diag));

  // Soft luminosity in upper-left (light mode) or electric-blue corner bloom (dark mode).
  if (u_isDark < 0.5) {
    float leftWhite = radialFalloff(uv, vec2(0.08, 0.06), vec2(0.68, 0.46), 1.75);
    col = mix(col, vec3(0.985, 0.994, 1.0), leftWhite * 0.46);
    float centerCalm = radialFalloff(uv, vec2(0.36, 0.44), vec2(0.66, 0.46), 1.9);
    col = mix(col, vec3(0.94, 0.972, 0.998), centerCalm * 0.20);
    float topRight = radialFalloff(uv, vec2(0.92, 0.08), vec2(0.76, 0.42), 1.55);
    col = mix(col, u_topGlow.rgb, topRight * u_topGlow.a);
    float bottomBloom = radialFalloff(uv, vec2(0.20, 0.92), vec2(0.92, 0.40), 1.60);
    col = mix(col, u_bottomGlow.rgb, bottomBloom * u_bottomGlow.a);
    float rightDepth = radialFalloff(uv, vec2(0.94, 0.60), vec2(0.68, 0.50), 1.70);
    col = mix(col, u_rightGlow.rgb, rightDepth * u_rightGlow.a);
  } else {
    float topRight = radialFalloff(uv, vec2(0.94, 0.08), vec2(0.74, 0.36), 1.85);
    col = mix(col, u_topGlow.rgb, topRight * u_topGlow.a);
    float bottomBloom = radialFalloff(uv, vec2(0.20, 0.92), vec2(0.84, 0.34), 1.9);
    col = mix(col, u_bottomGlow.rgb, bottomBloom * u_bottomGlow.a);
    float rightDepth = radialFalloff(uv, vec2(0.92, 0.58), vec2(0.58, 0.44), 2.1);
    col = mix(col, u_rightGlow.rgb, rightDepth * u_rightGlow.a);
  }

  // Soft translucent curved wave planes near the bottom.
  float y1 = upperWaveY(uv.x);
  float w1 = smoothstep(y1 - 0.004, y1 + 0.006, uv.y);
  col = mix(col, u_waveColor.rgb, w1 * u_waveColor.a);

  float y2 = lowerWaveY(uv.x);
  float w2 = smoothstep(y2 - 0.004, y2 + 0.006, uv.y);
  vec3 w2Target = u_isDark < 0.5 ? mix(u_waveColor.rgb, vec3(0.78, 0.87, 0.95), 0.35) : u_waveColor.rgb;
  col = mix(col, w2Target, w2 * (u_waveColor.a * 0.72));

  // Subtle triangular-like dither to avoid 8-bit gradient banding.
  float n = (hash12(frag) + hash12(frag + vec2(17.13, 31.7))) * 0.5 - 0.5;
  col += n / 255.0 * (u_isDark < 0.5 ? 0.9 : 1.35);

  fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
