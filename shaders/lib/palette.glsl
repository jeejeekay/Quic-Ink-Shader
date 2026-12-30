// The ink colours, light to dark. Picked by Jake from the mock-ups, 2026-12-29.
#define HEX(h) (vec3(float((h >> 16) & 255), float((h >> 8) & 255), float(h & 255)) / 255.0)

// how much of day, sunset and night it is; h is the height of the sun, -1 to 1
vec3 timeOfDay(float h) {
    float day = smoothstep(0.08, 0.34, h), night = 1.0 - smoothstep(-0.24, -0.04, h);
    return vec3(day, 1.0 - day - night, night);
}

void waterColors(vec3 time, out vec3 c0, out vec3 c1, out vec3 c2, out vec3 c3) {
    // clearer than in the mock-ups since 2026-12-29: "much more intense", and not muddy
    c0 = HEX(0xa6e8cb) * time.x + HEX(0xc4dcb0) * time.y + HEX(0x5cb8a8) * time.z;
    c1 = HEX(0x3fc0ae) * time.x + HEX(0x4fa99c) * time.y + HEX(0x2b8790) * time.z;
    c2 = HEX(0x1c8b9c) * time.x + HEX(0x3d7598) * time.y + HEX(0x1d5c7c) * time.z;
    c3 = HEX(0x1b5f8e) * time.x + HEX(0x3f4a88) * time.y + HEX(0x1c3d6a) * time.z;
}

// two more pigments that bleed into the water here and there
void waterAccents(vec3 time, out vec3 a, out vec3 b) {
    a = HEX(0x27b186) * time.x + HEX(0xd8788a) * time.y + HEX(0x239a86) * time.z;
    b = HEX(0x3568c4) * time.x + HEX(0x6a48a4) * time.y + HEX(0x3a3f92) * time.z;
}

// what is brightest: foam, glitter
vec3 lightColor(vec3 time) {
    return HEX(0xfcf5de) * time.x + HEX(0xf9d98f) * time.y + HEX(0x9fbfa4) * time.z;
}

vec3 ramp4(vec3 a, vec3 b, vec3 c, vec3 d, float t) {
    t = clamp(t, 0.0, 1.0) * 3.0;
    return t < 1.0 ? mix(a, b, t) : t < 2.0 ? mix(b, c, t - 1.0) : mix(c, d, t - 2.0);
}
