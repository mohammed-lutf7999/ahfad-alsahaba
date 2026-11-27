#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;
uniform float uIntensity;

out vec4 fragColor;

float hash(vec2 p) {
  return fract(sin(dot(p, vec2(41.0, 289.0))) * 45758.5453);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / max(uSize, vec2(1.0));

  // Subtle turquoise ripple wave bands (lightweight atmospheric shimmer)
  float wave = sin(uv.y * 28.0 + uTime * 1.8 + sin(uv.x * 12.0 - uTime * 0.9)) * 0.5 + 0.5;
  float shimmer = smoothstep(0.74, 0.98, wave) * 0.085;

  // Soft drifting golden desert dust motes
  vec2 grid = uv * vec2(14.0, 24.0) + vec2(uTime * 0.22, -uTime * 0.14);
  vec2 cell = floor(grid);
  vec2 local = fract(grid) - 0.5;
  float seed = hash(cell);
  float mote = smoothstep(0.18, 0.02, length(local)) * step(0.82, seed);
  float twinkle = 0.5 + 0.5 * sin(uTime * 2.4 + seed * 19.0);
  float dust = mote * twinkle * 0.18;

  vec3 aqua = vec3(0.32, 0.85, 0.82);
  vec3 gold = vec3(0.95, 0.80, 0.42);
  float energy = shimmer + dust;
  vec3 col = mix(aqua, gold, clamp(dust / max(energy, 0.0001), 0.0, 1.0));
  float alpha = clamp(energy * uIntensity, 0.0, 0.28);
  fragColor = vec4(col * alpha, alpha);
}
