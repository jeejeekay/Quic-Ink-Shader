#ifndef PALETTE_GLSL
#define PALETTE_GLSL 1
#include "/lib/weather.glsl"
// The ink colours, light to dark. First picked by Jake from the mock-ups, then made clearer and more intense.
#define HEX(h) (vec3(float((h >> 16) & 255), float((h >> 8) & 255), float(h & 255)) / 255.0)
// day, sunset, sunrise, night
#define TIMES(a, b, c, d) (HEX(a) * t.x + HEX(b) * t.y + HEX(c) * t.z + HEX(d) * t.w)

// how much of day, sunset, sunrise and night it is. angle is sunAngle: 0 sunrise, 0.25 noon, 0.5 sunset
vec4 timeOfDay(float angle) {
    float h = sin(angle * 6.2831853), day = smoothstep(0.10, 0.42, h), night = 1.0 - smoothstep(-0.30, -0.05, h);
    float low = 1.0 - day - night, dawn = smoothstep(-0.2, 0.2, cos(angle * 6.2831853));
    return vec4(day, low * (1.0 - dawn), low * dawn, night);
}
vec3 sunAt(float angle) { return vec3(cos(angle * 6.2831853), sin(angle * 6.2831853), 0.0); }

void waterColors(vec4 t, out vec3 c0, out vec3 c1, out vec3 c2, out vec3 c3) {
    c0 = TIMES(0xa8e4e0, 0xd6d4bc, 0xe2bfe0, 0x5aa6b4);
    c1 = TIMES(0x42b4c4, 0x5fa6ac, 0x9a8ada, 0x2d7c94);
    c2 = TIMES(0x2a9aac, 0x4683a6, 0x7466cc, 0x26698a);
    c3 = TIMES(0x2473a4, 0x4a5a9c, 0x5342ac, 0x23507f);
}
// two more pigments that bleed into the water here and there
void waterAccents(vec4 t, out vec3 a, out vec3 b) {
    a = TIMES(0x58c0d8, 0xd8788a, 0xf07cba, 0x3a88a8); // no green: it made the water look messy (Jake)
    b = TIMES(0x3a78c8, 0x6a48a4, 0x3f7ad4, 0x35509c);
}
// what is brightest: the sun on the water
vec3 lightColor(vec4 t) { return TIMES(0xfcf5de, 0xf9d98f, 0xffd9c8, 0x9fbfa4); }

// from the horizon up
void skyColors(vec4 t, out vec3 c0, out vec3 c1, out vec3 c2, out vec3 c3) {
    c0 = TIMES(0xf4ecd2, 0xfcd685, 0xffc79c, 0x2d5c7c);
    c1 = TIMES(0xb4e0dc, 0xf6955a, 0xf67ab6, 0x1d3f6e);
    c2 = TIMES(0x68b8d8, 0xd9566c, 0xaa4cdc, 0x172a5e);
    c3 = TIMES(0x3b82c4, 0x5f3a86, 0x4b2aac, 0x0d163c);
}
void skyAccents(vec4 t, out vec3 a, out vec3 b) {
    a = TIMES(0x9fdcc4, 0xf7b45c, 0xff9a8c, 0x1f6a78);
    b = TIMES(0x5f93dc, 0x9a3f84, 0x7a35e0, 0x43307e);
}

// clouds: lit paper, and two washes over it. The first must stand out from the sky at every hour
void cloudColors(vec4 t, float rain, out vec3 light, out vec3 warm, out vec3 cool) {
    light = TIMES(0xffffff, 0xffeed2, 0xfff0f4, 0x6f7dae);
    warm = TIMES(0xf3f3f1, 0xffba94, 0xffc6dc, 0x545f98);
    cool = TIMES(0xd9dee6, 0xcf8aa2, 0xc4a4e2, 0x3e4a80);
    vec3 grey = vec3(0.30, 0.40, 0.24);
    light = mix(light, dot(light, grey) * vec3(0.84, 0.88, 0.94), rain * 0.8);
    warm = mix(warm, dot(warm, grey) * vec3(0.80, 0.82, 0.92), rain * 0.8);
    cool = mix(cool, dot(cool, grey) * vec3(0.74, 0.82, 0.94), rain * 0.8);
#ifdef SNOW_LIGHT
    light *= 1.0 + 0.12 * rain * snowy; warm *= 1.0 + 0.10 * rain * snowy;
#endif
#ifdef STORM_SKY
    light *= mix(vec3(1.0), vec3(0.55, 0.52, 0.64), thunderStrength);
    warm *= mix(vec3(1.0), vec3(0.44, 0.41, 0.54), thunderStrength);
    cool *= mix(vec3(1.0), vec3(0.36, 0.34, 0.48), thunderStrength);
#endif
}

// Bad weather drains the sky's colours: to this grey in rain, a pale, cool one in snow, violet in a thunderstorm
vec3 badWeather() {
    vec3 c = vec3(0.80, 0.88, 0.94);
#ifdef SNOW_LIGHT
    c = mix(c, vec3(1.04, 1.12, 1.22), snowy);
#endif
#ifdef STORM_SKY
    c *= mix(vec3(1.0), vec3(0.52, 0.50, 0.62), thunderStrength);
#endif
    return c;
}

vec3 ramp4(vec3 a, vec3 b, vec3 c, vec3 d, float t) {
    t = clamp(t, 0.0, 1.0) * 3.0;
    return t < 1.0 ? mix(a, b, t) : t < 2.0 ? mix(b, c, t - 1.0) : mix(c, d, t - 2.0);
}

// How high up the sky's colours a direction lies, 0 to 1. Low sun: its own side stays bright much higher
float skyHeight(vec3 dir, vec4 t, vec3 sun) {
    float y = max(dir.y, 0.0), up = sqrt(y) * 0.72 + y * 0.28, side = dir.x * sign(sun.x) / max(length(dir.xz), 0.001);
    return up * 0.98 + (t.y + t.z) * (0.13 - 0.20 * side) * (1.0 - 0.6 * up);
}
vec3 seaHaze(vec4 t) { return TIMES(0x5fb4c8, 0x8a7a9c, 0x8f78cc, 0x25557a); }
// The sky without its brush strokes, for haze and mirrors
vec3 skyTone(vec3 dir, float angle, float rain) {
    vec4 t = timeOfDay(angle);
    vec3 c0, c1, c2, c3;
    skyColors(t, c0, c1, c2, c3);
    vec3 c = ramp4(c0, c1, c2, c3, skyHeight(dir, t, sunAt(angle)));
    // from high up: the sea, far down in the haze
    if (dir.y < -0.10) c = mix(c, seaHaze(t), smoothstep(-0.10, -0.55, dir.y) * 0.9);
    return mix(c, dot(c, vec3(0.30, 0.40, 0.24)) * badWeather(), rain * 0.75);
}
#endif
