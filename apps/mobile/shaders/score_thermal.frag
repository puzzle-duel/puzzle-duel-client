#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uGlyphHeight;
uniform float uTime;
uniform float uHeat;
uniform sampler2D uGlyph;
out vec4 fragColor;

float hash(vec2 p) {
  return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise2(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x),
             mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float glyph(vec2 p) {
  vec2 uv = p / uSize;
  if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return 0.0;
  return texture(uGlyph, uv).a;
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  float h = max(1.0, uGlyphHeight);
  vec2 q = p / h;
  float t = uTime;
  // Rising turbulent combustion, sampled from the actual digit alpha mask.
  // The entire pass is painted behind an opaque, independently drawn score.
  float coarse = noise2(vec2(q.x * 5.0, q.y * 4.0 + t * 2.7));
  float fine = noise2(vec2(q.x * 13.0 + coarse * 2.0,
                           q.y * 11.0 + t * 4.6));
  float heightField = 0.43 + 0.25 * noise2(vec2(q.x * 7.0, t * 3.2))
                           + 0.14 * coarse;
  float energy = 0.0;
  for (int i = 0; i < 16; i++) {
    float d = float(i) / 15.0;
    float dy = d * heightField * h;
    float bend = (noise2(vec2(q.x * 6.0 + d * 3.0,
                              q.y * 7.0 + t * 4.5)) - 0.5)
                 * h * (0.07 + d * 0.24);
    float coverage = glyph(p + vec2(bend, dy));
    // A second offset broadens hot contours without a rigid per-digit shape.
    coverage = max(coverage, glyph(p + vec2(bend + (fine - 0.5) * h * 0.09, dy)) * 0.82);
    float falloff = pow(max(0.0, 1.0 - d), 1.6);
    energy = max(energy, coverage * falloff);
  }
  float textureField = 0.67 + 0.38 * coarse + 0.16 * fine;
  float hot = clamp(energy * textureField, 0.0, 1.0);
  float alpha = smoothstep(0.045, 0.65, hot) * uHeat * 0.93;
  vec3 red = vec3(1.0, 0.12, 0.035);
  vec3 orange = vec3(1.0, 0.42, 0.055);
  vec3 gold = vec3(1.0, 0.81, 0.25);
  vec3 core = vec3(1.0, 0.96, 0.77);
  vec3 color = mix(red, orange, smoothstep(0.04, 0.40, hot));
  color = mix(color, gold, smoothstep(0.30, 0.75, hot));
  color = mix(color, core, smoothstep(0.74, 1.0, hot));
  fragColor = vec4(color * alpha, alpha);
}
