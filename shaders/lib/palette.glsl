// The ink colours, light to dark. Picked by Jake from the mock-ups, 2026-12-29.
#define HEX(h) (vec3(float((h >> 16) & 255), float((h >> 8) & 255), float(h & 255)) / 255.0)

// how much of day, sunset and night it is; h is the height of the sun, -1 to 1
vec3 timeOfDay(float h) {
    float day = smoothstep(0.08, 0.34, h), night = 1.0 - smoothstep(-0.24, -0.04, h);
    return vec3(day, 1.0 - day - night, night);
}

void waterColors(vec3 time, out vec3 c0, out vec3 c1, out vec3 c2, out vec3 c3) {
    c0 = HEX(0xa2dabb) * time.x + HEX(0xa3d0a9) * time.y + HEX(0x429d8f) * time.z;
    c1 = HEX(0x41a699) * time.x + HEX(0x3d918a) * time.y + HEX(0x216d6d) * time.z;
    c2 = HEX(0x1f6b70) * time.x + HEX(0x2a4e62) * time.y + HEX(0x14454e) * time.z;
    c3 = HEX(0x123c49) * time.x + HEX(0x1d2440) * time.y + HEX(0x09232d) * time.z;
}

// what is brightest: foam, glitter
vec3 lightColor(vec3 time) {
    return HEX(0xfcf5de) * time.x + HEX(0xf9d98f) * time.y + HEX(0x9fbfa4) * time.z;
}

vec3 ramp4(vec3 a, vec3 b, vec3 c, vec3 d, float t) {
    t = clamp(t, 0.0, 1.0) * 3.0;
    return t < 1.0 ? mix(a, b, t) : t < 2.0 ? mix(b, c, t - 1.0) : mix(c, d, t - 2.0);
}
