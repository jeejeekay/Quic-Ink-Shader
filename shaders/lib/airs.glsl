#ifndef AIRS_GLSL
#define AIRS_GLSL 1
// The air of each planet, seen from the ground: colours from the horizon up, by day, with a low sun, at night.
#if defined WORLD_MARS
#define AIR_CLOUDS 0.22
#define AIR_WIND vec2(0.10, 0.02)
#define AIR_STRETCH vec2(0.55, 1.35)
#elif defined WORLD_VENUS
#define AIR_CLOUDS 0.85
#define AIR_WIND vec2(0.16, 0.05)
#define AIR_STRETCH vec2(0.60, 1.20)
#elif defined WORLD_MERCURY
#define AIR_CLOUDS 0.12
#define AIR_WIND vec2(0.02, 0.01)
#define AIR_STRETCH vec2(1.0, 1.0)
#else
#define AIR_CLOUDS 0.40
#define AIR_WIND vec2(0.05, 0.02)
#define AIR_STRETCH vec2(0.70, 1.20)
#endif
#define THREE(a, b, c) (HEX(a) * when.x + HEX(b) * when.y + HEX(c) * when.z)

void airColors(float angle, out vec3 when, out vec3 c0, out vec3 c1, out vec3 c2, out vec3 c3, out vec3 cloudy, out vec3 dusk) {
    float h = sin(angle * 6.2831853), day = smoothstep(0.10, 0.42, h), night = 1.0 - smoothstep(-0.30, -0.05, h);
    when = vec3(day, 1.0 - day - night, night);
#if defined WORLD_MARS
    c0 = THREE(0xf2c496, 0xd99a7c, 0x33222e); c1 = THREE(0xe6a070, 0xa8687a, 0x251a2c);
    c2 = THREE(0xcf7d58, 0x6c4a74, 0x191428); c3 = THREE(0xa85c50, 0x3c3260, 0x0e0c1c);
    cloudy = THREE(0xffdcb4, 0xe8a898, 0x46303c); dusk = HEX(0x8fdcf4);
#elif defined WORLD_VENUS
    c0 = THREE(0xfce0a0, 0xffb468, 0x5a3228); c1 = THREE(0xf4bc68, 0xec7c42, 0x422622);
    c2 = THREE(0xde9448, 0xb84c3c, 0x2e1c20); c3 = THREE(0xb86e3c, 0x743040, 0x1c1218);
    cloudy = THREE(0xffeec4, 0xffc890, 0x6a4030); dusk = HEX(0xffe08a);
#elif defined WORLD_MERCURY
    c0 = THREE(0xb03426, 0xc03a28, 0x6c1c22); c1 = THREE(0x702432, 0x7a2436, 0x40142a);
    c2 = THREE(0x34162c, 0x381632, 0x1e0e22); c3 = THREE(0x100a1a, 0x120a1c, 0x090612);
    cloudy = THREE(0xe06a3c, 0xe8743c, 0x8c3430); dusk = HEX(0xffa860);
#else
    c0 = THREE(0xe0f0f6, 0xf6cce2, 0x2a4a68); c1 = THREE(0xa8d6ea, 0xbe9ee2, 0x1b3260);
    c2 = THREE(0x6cb0dc, 0x8080d4, 0x122250); c3 = THREE(0x3f7cc0, 0x3e4ca2, 0x0a1232);
    cloudy = THREE(0xffffff, 0xffe4f0, 0x4a6484); dusk = HEX(0xffe2b8);
#endif
}

#if defined FSH && defined PAINT_GLSL
// The painted sky, from the horizon up
vec3 airSky(vec3 dir, vec3 when, vec3 c0, vec3 c1, vec3 c2, vec3 c3, vec3 cloudy, vec3 dusk) {
    const float wet = float(SKY_WASH) * 0.01;
    float time = frameTimeCounter, up = max(dir.y, 0.0);
    vec2 at = dir.xz / (up + 0.28) * 9.0;
    Strokes big = strokesAt(at * AIR_STRETCH + time * AIR_WIND, 34.0, 0.02, time * 0.25, vec4(0.0, 2.0, 4.0, 1.0));
    Strokes small = strokesAt(at.yx * AIR_STRETCH.yx + time * AIR_WIND.yx * 1.6, 17.0, 0.02, time * 0.3, vec4(3.0, 0.5, 5.0, 2.0));
    float edge, haze = smoothstep(0.0, 0.14, up), h = washes(pow(up, 0.62) + (big.hills.z - 0.5) * 0.26 * wet * haze, 7.0, edge);
    vec3 ink = glaze(ramp4(c0, c1, c2, c3, h), 1.0 + (thickness(big, small, 0.55, 0.6) - 1.0 + edge * 0.3) * wet * haze);
    // round a low sun. On Mars it is blue
    vec3 sun = sunAt(sunAngle);
#ifdef WORLD_VENUS
    sun.x = -sun.x; // runs backwards
#endif
    float to = max(dot(dir, sun), 0.0);
    ink = mix(ink, dusk, when.y * (to * to * to * 0.55 + smoothstep(0.90, 1.0, to) * 0.35));
    // dust, vapour or snow in broad soft washes
    float veil = smoothstep(0.62 - AIR_CLOUDS * 0.45, 0.98 - AIR_CLOUDS * 0.35, big.hills.x * 0.65 + small.hills.y * 0.35) * haze;
    ink = mix(ink, glaze(cloudy, 1.0 + 0.8 * small.wet.x), veil * (0.35 + 0.55 * AIR_CLOUDS));
#ifdef WORLD_GLACIO
    // northern lights: ribbons hanging over the ice, by night and a little at dusk
    vec4 fold = texture(paint, at / 58.0 + time * vec2(0.0016, 0.0007));
    float ribbon = exp(-abs(fold.x - 0.5) * 26.0) + 0.6 * exp(-abs(fold.w - 0.45) * 30.0);
    ribbon *= (when.z + 0.35 * when.y) * smoothstep(0.08, 0.30, up) * (0.45 + 0.75 * small.hills.z);
    ink += mix(HEX(0x3ff0a8), HEX(0xb060f0), smoothstep(0.35, 0.75, fold.y)) * ribbon * 0.62;
#endif
    return ink;
}
#endif
#endif
