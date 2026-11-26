#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;
uniform float uReveal; // 0.0 = full dense fog, 1.0 = fully dissipated

out vec4 fragColor;

float hash(vec2 p) {
  return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(
    mix(hash(i + vec2(0.0, 0.0)), hash(i + vec2(1.0, 0.0)), u.x),
    mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
    u.y
  );
}

float fbm(vec2 p) {
  float v = 0.0;
  float a = 0.5;
  for (int i = 0; i < 4; i++) {
    v += a * noise(p);
    p = p * 2.03 + vec2(17.1, 9.2);
    a *= 0.5;
  }
  return v;
}

void main() {
  vec2 uv = FlutterFragCoord().xy / max(uSize, vec2(1.0));
  vec2 flow = vec2(uTime * 0.045, -uTime * 0.025);
  float n1 = fbm(uv * 3.6 + flow);
  float n2 = fbm(uv * 6.2 - flow * 1.4 + vec2(n1 * 1.2));

  // Dissolve smoothly outward from center as uReveal advances 0 -> 1
  float distCenter = length((uv - vec2(0.5, 0.5)) * vec2(1.0, 1.35));
  float dissolveMask = smoothstep(uReveal * 1.45 - 0.28, uReveal * 1.45 + 0.12, n2 * 0.55 + distCenter * 0.65);

  // Soft vertical edge feathering so chapter fog blends cleanly into adjacent terrain
  float edgeY = smoothstep(0.0, 0.14, uv.y) * smoothstep(1.0, 0.86, uv.y);

  // Royal emerald-obsidian mist with subtle warm gold highlight crests
  vec3 deepMist = vec3(0.055, 0.165, 0.145);
  vec3 goldCrest = vec3(0.898, 0.725, 0.306);
  vec3 color = mix(deepMist, goldCrest, smoothstep(0.56, 0.90, n2) * 0.52);

  float alpha = clamp((0.68 + 0.28 * n1) * dissolveMask * edgeY * (1.0 - smoothstep(0.88, 1.0, uReveal)), 0.0, 0.92);
  fragColor = vec4(color * alpha, alpha);
}
