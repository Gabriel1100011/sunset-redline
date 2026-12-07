#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;

out vec4 fragColor;

void main() {
  vec2 pos = FlutterFragCoord().xy;
  vec2 uv = pos / max(uSize, vec2(1.0));

  // Subtle retro horizontal CRT scanlines (darkens 1 of every ~3 pixels)
  float band = mod(floor(pos.y), 3.0);
  float scanDark = (band < 0.5) ? 0.16 : 0.0;

  // Gentle curved-screen edge vignette
  vec2 centered = uv * 2.0 - 1.0;
  float distSq = dot(centered, centered);
  float vig = clamp((distSq - 0.56) * 0.34, 0.0, 0.32);

  float alpha = clamp(scanDark + vig, 0.0, 0.44);
  fragColor = vec4(0.0, 0.0, 0.0, alpha);
}
