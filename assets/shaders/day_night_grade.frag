#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uNightFactor; // 0.0 = warm sunlit day, 1.0 = royal desert night
uniform vec2 uLanternPos;   // normalized (0..1) active citadel/beacon position

out vec4 fragColor;

void main() {
  vec2 uv = FlutterFragCoord().xy / max(uSize, vec2(1.0));
  vec2 aspect = vec2(uSize.x / max(uSize.y, 1.0), 1.0);
  float dist = length((uv - uLanternPos) * aspect);

  // Subtle warm top-left sunlight wash during daytime
  float sunCorner = smoothstep(1.15, 0.0, length(uv));
  vec3 dayTint = vec3(1.0, 0.88, 0.62) * (sunCorner * 0.10 * (1.0 - uNightFactor));

  // Royal indigo-emerald twilight grade during night hours with warm citadel lantern glow
  float lanternGlow = smoothstep(0.34, 0.0, dist) * uNightFactor;
  vec3 nightTint = vec3(0.04, 0.09, 0.18);
  vec3 lanternColor = vec3(0.98, 0.78, 0.32);

  float nightAlpha = uNightFactor * 0.42 * (1.0 - lanternGlow * 0.78);
  vec3 outColor = mix(nightTint, lanternColor, lanternGlow * 0.65) + dayTint;
  float outAlpha = clamp(nightAlpha + sunCorner * 0.07 * (1.0 - uNightFactor) + lanternGlow * 0.22, 0.0, 0.55);

  fragColor = vec4(outColor * outAlpha, outAlpha);
}
