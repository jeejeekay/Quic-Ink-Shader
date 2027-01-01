// What each planet looks like, in watercolour. One set of brush strokes, a palette and a manner for each.
#define EARTH 1
#define MOON 2
#define MARS 3
#define VENUS 4
#define MERCURY 5
#define GLACIO 6
#define VICINUS 7

// The big one is the planet of this orbit
int whoIs(float size) {
#if defined WORLD_EARTH_ORBIT
    return size > 60.0 ? EARTH : MOON;
#elif defined WORLD_MOON_ORBIT
    return size > 60.0 ? MOON : EARTH;
#elif defined WORLD_MARS_ORBIT
    return MARS;
#elif defined WORLD_VENUS_ORBIT
    return VENUS;
#elif defined WORLD_MERCURY_ORBIT
    return MERCURY;
#elif defined WORLD_GLACIO_ORBIT
    return size > 60.0 ? GLACIO : VICINUS;
#elif defined WORLD_MARS
    return size > 1.0 ? MOON : EARTH; // Phobos, Deimos
#elif defined WORLD_VENUS
    return size > 0.4 ? EARTH : MERCURY;
#elif defined WORLD_MERCURY
    return VENUS;
#elif defined WORLD_GLACIO
    return VICINUS;
#else
    return EARTH; // over the Moon
#endif
}

// Where there is air, the sun is told by its size (on Venus it runs backwards); else by where it stands
bool isSun(float size, float along) {
#if defined WORLD_MARS || defined WORLD_VENUS || defined WORLD_MERCURY || defined WORLD_GLACIO
    return size > 5.0 && size < 30.0;
#else
    return along > 0.9995 && size < 40.0;
#endif
}
#if defined WORLD_MARS
#define SUN_SKIN HEX(0x8fe0ff)
#elif defined WORLD_VENUS
#define SUN_SKIN HEX(0xff9a4a)
#elif defined WORLD_MERCURY
#define SUN_SKIN HEX(0xff8a4a)
#else
#define SUN_SKIN HEX(0xffe07a)
#endif

vec4 airOf(int who) { // colour, and how much air there is
    return who == EARTH ? vec4(HEX(0x86d2ff), 1.0) : who == MOON ? vec4(HEX(0xc6cfe6), 0.30) : who == MARS ? vec4(HEX(0xffa67a), 0.75)
        : who == VENUS ? vec4(HEX(0xffdc8c), 1.0) : who == MERCURY ? vec4(HEX(0xff9468), 0.35) : who == GLACIO ? vec4(HEX(0xa8ecff), 1.0) : vec4(HEX(0xc88cf0), 0.9);
}

float chance2(vec2 cell) { return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453); }

// craters: x how deep in the bowl, y the bright rim
vec2 craters(vec2 q, float size, float pixel) {
    vec2 cell = floor(q * size), at = fract(q * size) - 0.5;
    float own = chance2(cell), wide = 0.12 + 0.24 * chance2(cell + 5.3);
    if (own < 0.45) return vec2(0.0);
    at -= (vec2(chance2(cell + 1.7), chance2(cell + 9.1)) - 0.5) * (0.96 - 2.0 * wide);
    float d = length(at), w = pixel * size + 0.015;
    float bowl = smoothstep(w, -w, d - wide), rim = smoothstep(w + 0.035, 0.0, abs(d - wide - 0.02));
    return vec2(bowl * (0.45 + 0.9 * clamp((at.x + at.y) / wide * 0.5 + 0.5, 0.0, 1.0)), rim * (0.4 + 0.6 * own));
}

// n: the ball seen from the front. day: how directly the sun shines there
vec3 planet(int who, vec3 n, float day, float pixel) {
    float time = frameTimeCounter, r2 = dot(n.xy, n.xy);
    vec2 q = n.xy / (1.0 + n.z) * 1.35 + float(who) * vec2(3.71, 1.93), turn = vec2(time * 0.0022, 0.0); // bulges, and turns
    vec2 at = q + turn;
    float pix = pixel * 1.2;
    Strokes big = strokesAt(at, 2.5, pix, time * 0.05, vec4(0.0, 2.0, 4.0, 1.0));
    Strokes small = strokesAt(at.yx, 1.0, pix, time * 0.05, vec4(3.0, 0.5, 5.0, 2.0));
    float w = 0.012 + pix * 3.0, edge = 0.0, thick = 0.0, cloudy = 0.0, towns = 0.0;
    vec3 c;

    if (who == EARTH || who == GLACIO) {
        bool ice = who == GLACIO;
        // Earth is all islands, as in the pack: small ones in chains and swarms, with shallows round them
        vec4 isles = texture(paint, at * 2.4);
        float land = ice ? big.hills.x * 0.66 + small.hills.y * 0.34 - 0.47 : (isles.x * 0.6 + isles.z * 0.4 - 0.71) * 0.55 + (small.hills.y - 0.5) * 0.17 + (big.hills.x - 0.5) * 0.10;
        float sea = washesSoft(0.75 - smoothstep(-0.22, 0.0, land) * 0.75 + (big.hills.z - 0.5) * 0.25, 4.0, 0.06, edge);
        c = ice ? ramp4(HEX(0x9fe0e6), HEX(0x4fa8c8), HEX(0x2f74ac), HEX(0x2a4c8c), sea) : ramp4(HEX(0x8fe0d8), HEX(0x3fb0c8), HEX(0x2478b4), HEX(0x1d4c94), sea);
        float ground = washesSoft(small.hills.z * 0.5 + big.hills.w * 0.5, 4.0, 0.06, edge);
        vec3 earth_ = ice ? ramp4(HEX(0xffffff), HEX(0xe0f3f4), HEX(0xb6d8e8), HEX(0x9fb4e0), ground) : ramp4(HEX(0xe8cf90), HEX(0xb9c878), HEX(0x6fb27a), HEX(0x3f8a6c), ground);
        float isLand = smoothstep(-w, w, land);
        c = mix(c, glaze(earth_, 1.0 + 0.9 * exp(-max(land, 0.0) / 0.014)), isLand);
        if (ice) c = mix(c, HEX(0x5f6fc4), smoothstep(0.016 + w, 0.0, abs(small.hills.x - 0.5)) * isLand * 0.7); // crevasses
        float pole = abs(n.y) + (small.hills.w - 0.5) * 0.16 - 0.86;
        c = mix(c, HEX(0xf6fbfb), smoothstep(-w, w, pole));
        cloudy = ice ? 0.55 : 0.62;
        towns = ice ? 0.0 : smoothstep(0.0, 0.02, land);
    } else if (who == VENUS || who == VICINUS) {
        // bands of cloud that drag each other along
        float band = q.y * 2.3 + (big.hills.x - 0.5) * 1.5 + (small.hills.y - 0.5) * 0.45;
        float v = washesSoft(0.5 + 0.5 * sin(band * 3.1) * (0.6 + 0.4 * big.hills.z), 6.0, 0.10, edge);
        c = who == VENUS ? ramp4(HEX(0xfff0c0), HEX(0xf6cc74), HEX(0xdf9548), HEX(0xa85636), v) : ramp4(HEX(0xffdcf0), HEX(0xd894e6), HEX(0x9450bc), HEX(0x51287e), v);
        thick = edge * 0.4;
    } else if (who == MARS) {
        float v = washesSoft(big.hills.x * 0.6 + small.hills.z * 0.4, 5.0, 0.07, edge);
        c = ramp4(HEX(0xf8c48c), HEX(0xe58f58), HEX(0xc25f40), HEX(0x8f3f3c), v);
        c = mix(c, HEX(0x5e3044), smoothstep(-w, w, big.hills.y - 0.66) * 0.75); // the dark seas
        c = mix(c, HEX(0x4c2436), smoothstep(0.012 + w, 0.0, abs(big.hills.w - 0.5)) * smoothstep(0.45, 0.6, big.hills.z) * 0.7); // canyons
        c = mix(c, HEX(0xfdf4ea), smoothstep(-w, w, abs(n.y) + (small.hills.w - 0.5) * 0.12 - 0.90));
        cloudy = 0.20; thick = edge * 0.35;
    } else { // Moon and Mercury
        bool hot = who == MERCURY;
        float v = washesSoft(big.hills.x * 0.55 + small.hills.y * 0.45, 5.0, 0.07, edge);
        c = hot ? ramp4(HEX(0xe8bfa0), HEX(0xbd8570), HEX(0x865650), HEX(0x54343e), v) : ramp4(HEX(0xf7f3e6), HEX(0xd3d6d8), HEX(0xa3adc0), HEX(0x74809e), v);
        c = mix(c, hot ? HEX(0x3c2632) : HEX(0x5f6c92), smoothstep(-w, w, big.hills.y - 0.60) * 0.70); // seas of old lava
        vec2 pit = craters(at, 2.6, pix) + craters(at + 0.37, 6.0, pix) * 0.7;
        c = glaze(c, 1.0 + pit.x * 0.75);
        c = mix(c, hot ? HEX(0xffd2a8) : HEX(0xffffff), min(pit.y, 1.0) * 0.55);
        thick = edge * 0.35;
    }
    c = glaze(c, clamp(1.0 + (thickness(big, small, 0.55, 0.6) - 1.0) + thick, 0.35, 2.2));

    if (cloudy > 0.0) { // white strokes on top, with a wind of their own
        vec2 wind = q * vec2(0.8, 1.25) + turn * 1.9;
        Strokes sky = strokesAt(wind + 0.9, 1.7, pix, time * 0.08, vec4(1.0, 4.0, 2.0, 0.0)), below = strokesAt(wind + 0.92, 1.7, pix, time * 0.08, vec4(1.0, 4.0, 2.0, 0.0));
        float a = sky.wet.x * smoothstep(0.30, 0.62, sky.hills.y), b = below.wet.x * smoothstep(0.30, 0.62, below.hills.y);
        c = glaze(c, 1.0 + b * (1.0 - a) * 0.5 * cloudy);
        c = mix(c, glaze(who == MARS ? HEX(0xffe2c0) : HEX(0xffffff), 1.0 + sky.rim.x * 2.0), a * 0.88 * cloudy);
    }

    // day and night, with a border like a wash; on the dark side the paint lies thick and blue
    float border, light = washesSoft(smoothstep(-0.20, 0.50, day + (big.hills.z - 0.5) * 0.12), 5.0, 0.16, border);
    vec3 dark = glaze(c, 2.1) * vec3(0.16, 0.20, 0.36) + vec3(0.010, 0.014, 0.034);
    if (who == EARTH) dark += HEX(0xffc06a) * smoothstep(0.62, 0.80, texture(paint, at * 3.1).x) * towns * 0.8; // lights of towns
    c = mix(dark, c, light);
    // the air at the edge, and the pigment that gathers there
    vec4 air = airOf(who);
    float limb = pow(clamp(r2, 0.0, 1.0), 5.0);
    c = mix(c, mix(air.rgb, vec3(1.0), 0.2), limb * 0.55 * air.a * (0.10 + 0.90 * light));
    return glaze(c, 1.0 + smoothstep(0.94, 1.0, r2) * 0.5 * (1.0 - air.a));
}

// One of them small in our own night
vec3 farPlanet(vec3 sky, int who, vec2 p, float px, float much) {
    float r = length(p);
    vec4 air = airOf(who), h = texture(paint, p * 0.20 + float(who) * 0.31), run = texture(paint, p * 0.13 + float(who) * 0.31) - 0.5;
    vec3 pale = who == MARS ? HEX(0xe8a27c) : who == VENUS ? HEX(0xf2dca0) : HEX(0xc9b0ac), deep = who == MARS ? HEX(0xb8604c) : who == VENUS ? HEX(0xd6a868) : HEX(0x8c7280);
    float in_ = smoothstep(px, -px, r - 1.0 + px), w = px * 0.6 + 0.01;
#if PLANET_LOOK == 0
    float rough = r + run.x * 0.30, glow = (smoothstep(2.9, 1.0, rough) * 0.16 + smoothstep(px + 0.02, -px, rough - 1.75) * 0.10 + smoothstep(px + 0.02, -px, rough - 1.30) * 0.14) * 0.8;
    sky = mix(sky, mix(air.rgb, vec3(1.0), 0.15), glow * much);
    return r < 1.0 + px ? mix(sky, planet(who, vec3(p, sqrt(max(1.0 - r * r, 0.0))), 1.0, px), in_ * much) : sky;
#elif PLANET_LOOK == 1 // one wash with a few large soft-toned strokes
    vec3 c = mix(pale, deep, smoothstep(-w, w, h.x - 0.53) * 0.55);
    c = glaze(c, 1.0 + 0.35 * smoothstep(0.80, 1.0, r));
    return mix(sky, c, in_ * 0.92 * much);
#elif PLANET_LOOK == 2 // the same, thin: the night shows through
    vec3 c = mix(pale, deep, smoothstep(-w, w, h.x - 0.53) * 0.6);
    c = mix(c, sky, 0.42 + 0.12 * (h.y - 0.5));
    return mix(sky, c, in_ * much);
#elif PLANET_LOOK == 3 // a plain disc with one ring of bled paint
    float rough = r + run.x * 0.22;
    sky = mix(sky, pale, smoothstep(px + 0.02, -px, rough - 1.45) * 0.16 * much);
    return mix(sky, glaze(pale, 1.0 + 0.25 * smoothstep(0.85, 1.0, r)), in_ * 0.95 * much);
#else // bands or spots in three flat tones, a torn edge as of a brush
    float rough = r + run.x * 0.16, v = who == VENUS ? 0.5 + 0.5 * sin(p.y * 4.2 + run.y * 3.0) : h.x * 1.5 - 0.28;
    vec3 c = mix(mix(pale, deep, 0.15), deep, (smoothstep(-w, w, v - 0.42) + smoothstep(-w, w, v - 0.66)) * 0.36);
    return mix(sky, c, smoothstep(px, -px, rough - 0.96) * 0.90 * much);
#endif
}
