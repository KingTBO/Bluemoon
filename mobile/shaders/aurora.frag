// The winter-night aurora of 轻伴 (lib/ui/aurora.dart): curtains of green light that hang from high above the page.
// A curtain is a folded line; every point of it sends its light up toward one place far over the screen, as the rays of a
// real aurora seem to meet overhead. Where the line turns back on itself the light lies double. Green at the foot, teal
// above it and a little violet at the top, which is the order oxygen and nitrogen give a real one.
// It is drawn small and stretched over the page (it is soft everywhere), so a phone has little to do for it.
#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform float uK;     // drawn pixels per width of the page: everything below is in widths
uniform float uT;     // the light's own time
uniform float uG;     // how bright
uniform float uFoot;  // where the curtains' foot hangs
uniform float uHigh;  // how high they stand
uniform float uFloor; // where the light has gone, above the card or the words

out vec4 fragColor;

float h1(float p) { return fract(sin(p * 127.1 + 3.7) * 43758.5453); }
float n1(float p) {
  float i = floor(p), f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(h1(i), h1(i + 1.0), f);
}

vec3 hue(float h) {
  vec3 c = mix(vec3(0.44, 0.56, 0.50), vec3(0.16, 1.0, 0.52), smoothstep(0.0, 0.040, h));
  c = mix(c, vec3(0.12, 0.80, 0.76), smoothstep(0.16, 0.42, h));
  return mix(c, vec3(0.50, 0.34, 0.92), smoothstep(0.34, 0.85, h));
}

vec3 curtain(vec2 P, float base, float sd, float s, float sway) {
  vec2 V = vec2(0.62, -1.35);
  vec3 c = vec3(0.0);
  float t = uT * s;
  for (int i = 0; i < 120; i++) {
    float u = (float(i) + 0.5) / 120.0;
    float a = u * 7.4 + t * 0.15 + sd, b = u * 17.0 + sd * 2.0 - t * 0.27;
    vec2 C = vec2(-0.50 + 2.0 * u + 0.235 * sin(a) + 0.058 * sin(b) + 0.012 * sin(u * 43.0 + t * 0.4),
                  base - 0.10 * u + sway * sin(u * 3.7 + sd * 1.7 + t * 0.11) + 0.105 * cos(a) + 0.024 * cos(b));
    float h = (C.y - P.y) / (C.y - V.y);
    // no early way out of the loop: the same work for every point
    float in01 = step(-0.03, h) * step(h, 1.0);
    float dx = P.x - mix(C.x, V.x, h), w = 0.0175 + 0.026 * h;
    // where a pleat runs straight at the eye its light would pile up into one beam: it is held down
    float run = abs(2.0 + 1.74 * cos(a) + 0.99 * cos(b));
    float live = 0.12 + 0.88 * smoothstep(0.22, 0.72, n1(u * 3.6 + sd * 9.0 + t * 0.09));
    float tall = 0.50 + 1.1 * n1(u * 8.0 + sd * 5.0 - t * 0.12);
    float ray = 0.40 + 0.85 * n1(u * 37.0 + sd * 3.0 + t * 0.45) * (0.6 + 0.8 * n1(u * 83.0 - t * 0.6 + 60.0));
    float e = smoothstep(-0.016, 0.020, h) * (exp(-h * 3.9 / (tall * uHigh)) + 0.75 * exp(-h * 17.0));
    c += hue(h / uHigh * 0.92) * exp(-dx * dx / (w * w)) * e * live * ray * clamp(0.12 + run * 0.36, 0.0, 1.05) * in01;
  }
  return c * 0.34;
}

void main() {
  vec2 P = FlutterFragCoord().xy / uK;
  vec3 c = curtain(P, uFoot, 0.6, 0.65, 0.085) + 0.55 * curtain(P, uFoot - 0.34, 3.1, 0.52, 0.07);
  c = 1.0 - exp(-c * 1.232 * uG);
  c = pow(c, vec3(1.0 / 1.35)) * smoothstep(0.0, 0.10, uFloor - P.y);
  // a grain finer than the eye sees, so the long soft fades have no steps
  c = max(c + (fract(sin(dot(FlutterFragCoord().xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 200.0 * step(0.004, c.g), 0.0);
  // light laid over the sky: as much of the sky goes as light comes
  fragColor = vec4(c, max(c.r, max(c.g, c.b)));
}
