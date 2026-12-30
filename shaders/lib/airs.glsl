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
#endif
