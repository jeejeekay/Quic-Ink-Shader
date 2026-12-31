// The clear night of the overworld: the Milky Way, and the other planets of the pack on their ways round the sun.

#ifdef PLANETS
// The game's sky has the sun on a circle; the planets run near that same circle. Seen from here a planet stands where the
// sun is plus its own place round the sun: so Mercury and Venus never go far from it (they are evening and morning stars),
// Mars wanders through the whole night, small when it is far away and larger when it comes close. (No Glacio: it belongs to Alpha Centauri)
#ifdef VSH
uniform int worldDay;
uniform int worldTime;
// round: how many days until the planet stands there again. wide: its way round the sun, ours is 1. off: beside the circle
void wander(float round_, float wide, float first, float off, float size, out vec4 place, out vec3 light) {
    float day = mod(float(worldDay), round_ * 64.0) + float(worldTime) / 24000.0;
    float a = sunAngle * 6.2831853, b = a + 6.2831853 * (fract(day / round_) + first);
    vec3 round = vec3(cos(b), sin(b), 0.0), p = vec3(cos(a), sin(a), 0.0) + round * wide;
    float far_ = length(p);
    p.z = off * far_;
    place = vec4(normalize(p), size * float(PLANET_SIZE) * 0.01 * clamp(1.15 / sqrt(far_), 0.65, 1.5));
    light = -round;
}
flat out vec4 atMercury; // where, and how large
flat out vec4 atVenus;
flat out vec4 atMars;
flat out vec3 onMercury; // where its light comes from
flat out vec3 onVenus;
flat out vec3 onMars;
void planetsNow() {
    wander(12.0, 0.39, 0.30, 0.07, 0.022, atMercury, onMercury);
    wander(26.0, 0.72, 0.36, -0.12, 0.032, atVenus, onVenus);
    wander(36.0, 1.52, 0.42, 0.27, 0.028, atMars, onMars);
}
#endif
#ifdef FSH
flat in vec4 atMercury;
flat in vec4 atVenus;
flat in vec4 atMars;
flat in vec3 onMercury;
flat in vec3 onVenus;
flat in vec3 onMars;
#include "/lib/planets.glsl"
void drawPlanet(inout vec3 sky, vec3 bare, vec3 dir, int who, vec4 place, vec3 sun_, float much, float pixel) {
    float c = dot(dir, place.xyz), wide = place.w * 3.2;
    if (c < 1.0 - 0.5 * wide * wide) return; // not near it: nearly every pixel ends here
    vec3 right = normalize(cross(place.xyz, vec3(0.0, 0.0, 1.0))), up = cross(right, place.xyz);
    vec2 p = vec2(dot(dir, right), dot(dir, up)) / place.w;
    float r = length(p), px = pixel / place.w;
    vec4 air = airOf(who), run = texture(paint, p * 0.13 + float(who) * 0.31) - 0.5;
    // thin paint that bled out round it, brighter toward the sun
    float side = 0.5 + 0.5 * dot(right * p.x + up * p.y, sun_) / max(r, 1.0), rough = r + run.x * 0.30;
    float glow = (smoothstep(2.9, 1.0, rough) * 0.16 + smoothstep(px + 0.02, -px, rough - 1.75) * 0.10 + smoothstep(px + 0.02, -px, rough - 1.30) * 0.14) * (0.35 + 0.65 * side);
    sky = mix(sky, mix(air.rgb, vec3(1.0), 0.15), glow * much);
    if (r < 1.0 + px) {
        vec3 n = vec3(p, sqrt(max(1.0 - r * r, 0.0))), out_ = normalize(right * n.x + up * n.y - place.xyz * n.z);
        float day = dot(out_, sun_);
        vec3 face = planet(who, n, day, px);
        // its dark side can't be told from the sky
        sky = mix(sky, mix(bare, max(face, bare), smoothstep(-0.30, 0.25, day)), smoothstep(px, -px, r - 1.0 + px) * much);
    }
}
// bare: the sky without the Milky Way, which no planet lets through
vec3 planetsOver(vec3 sky, vec3 bare, vec3 dir, float much) {
    if (much < 0.01) return sky;
    float pixel = length(fwidth(dir)) * 0.7;
    drawPlanet(sky, bare, dir, MARS, atMars, onMars, much, pixel);
    drawPlanet(sky, bare, dir, VENUS, atVenus, onVenus, much, pixel);
    drawPlanet(sky, bare, dir, MERCURY, atMercury, onMercury, much, pixel);
    return sky;
}
// for the stars, which the game draws later: none in front of a planet
float notBehindPlanet(vec3 dir) {
    vec3 c = vec3(dot(dir, atMercury.xyz), dot(dir, atVenus.xyz), dot(dir, atMars.xyz)), w = vec3(atMercury.w, atVenus.w, atMars.w) * 1.05;
    return all(lessThan(c, 1.0 - 0.5 * w * w)) ? 1.0 : 0.0;
}
#endif
#endif

#if defined MILKY_WAY && defined FSH
#define TAU_ 6.2831853
// Five looks to choose from in game (MILKY_LOOK); only one will stay. dir: in the frame of the stars
float along_, d_, pixel_; // along the band, across it, and the width of a pixel
vec4 P(float n, float s, float off) { return textureLod(paint, vec2(along_ * n / TAU_ + off * 0.37, d_ * s + off), 0.0); }
float cloudy_(float n, float off) { // from large to fine
    float s = 0.0, a = 0.5;
    for (int i = 0; i < 5; i++) { vec4 h = P(n, n / TAU_, off + float(i) * 0.31); s += a * (i % 2 == 0 ? h.x : h.z); a *= 0.5; n *= 2.0; }
    return s / 0.96875;
}
// fine stars: how many (0 to 1), how large the squares
vec3 spray(float many, float cells, float bright, float seed_) {
    vec2 cell = vec2(along_, d_) * cells, id = floor(cell) + seed_, at = fract(cell) - 0.5;
    vec3 q = fract(vec3(id.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33);
    vec3 h = fract((q.xxy + q.yzz) * q.zyx), k = fract(h * 17.3);
    if (h.z > many) return vec3(0.0);
    float px = pixel_ * cells, m = k.x * k.x * k.x, r = max(0.05 + 0.14 * m, px * 0.55);
    float star = smoothstep(r + px * 0.5, r - px * 0.5, length((at - (h.xy - 0.5) * 0.6) * vec2(sqrt(1.0 - d_ * d_), 1.0))) * min(0.10 / r, 1.0) * (0.45 + 1.1 * m);
    return (k.y < 0.45 ? vec3(0.78, 0.88, 1.0) : k.y < 0.8 ? vec3(1.0, 0.92, 0.82) : vec3(1.0, 0.80, 0.74)) * star * bright;
}
vec3 milkyWay(vec3 sky, vec3 dir, float much) {
    const vec3 N = vec3(0.2873, 0.7086, 0.6444), U = vec3(-0.9578, 0.2125, 0.1933), V = vec3(0.0, -0.6728, 0.7398);
    float d = dot(dir, N); d_ = d;
    pixel_ = max(length(vec2(dFdx(d), dFdy(d))), 0.0002); // before anything ends early, or it isn't defined
    if (much < 0.01 || abs(d) > 0.62) return sky;
    float along = atan(dot(dir, V), dot(dir, U)); along_ = along;
    float heart = 0.5 + 0.5 * cos(along); heart *= heart;
    vec3 c = sky;
#if MILKY_LOOK == 1 // wet in wet: no edges at all, light that bleeds into the night
    float f = cloudy_(3.0, 0.1), g = cloudy_(4.0, 0.6), y = d + (f - 0.5) * 0.26, w = 0.13 + 0.10 * heart;
    float glow = exp(-y * y / (w * w)), wide_ = exp(-d * d / (w * w * 5.0)), lit = glow * (0.42 + 0.50 * smoothstep(0.32, 0.68, g)) * (0.60 + 0.40 * heart);
    float rift = smoothstep(0.075, 0.0, abs(y + (g - 0.5) * 0.24 + 0.015)) * smoothstep(0.35, 0.60, f + 0.15 * heart);
    c += HEX(0x3a4fae) * wide_ * 0.26;
    c = mix(c, mix(HEX(0x5a70cc), HEX(0xf0dce0), smoothstep(0.25, 0.95, lit)), smoothstep(0.0, 0.95, lit) * 0.66 * (1.0 - 0.78 * rift));
    c += HEX(0xb05a9c) * smoothstep(0.52, 0.75, P(2.0, 0.32, 0.4).y) * glow * 0.20;
    c += spray(0.05 + 0.22 * glow, 110.0, 0.75, 0.0);
#elif MILKY_LOOK == 2 // one sweep of a broad, half dry brush: the bristles run along it
    vec3 inks[3] = vec3[3](HEX(0x3a5cae), HEX(0x6a94cc), HEX(0xcdd0dc));
    for (int i = 0; i < 3; i++) {
        float k = float(i), y = d + (P(1.0, 0.0, 0.2 + k * 0.3).x - 0.5) * 0.10 + (k - 1.0) * 0.025, w = (0.20 - 0.055 * k) * (0.75 + 0.45 * heart);
        float hair = textureLod(paint, vec2(along * 1.0 / TAU_ + k * 0.4, y * (5.0 + 2.0 * k) + k * 0.23), 0.0).x * 0.55 + textureLod(paint, vec2(along * 2.0 / TAU_ + k * 0.7, y * (15.0 + 4.0 * k)), 0.0).z * 0.45;
        float dry = P(3.0, 0.5, 0.5 + k * 0.2).w, need = 0.30 + 0.42 * smoothstep(0.1, 1.0, abs(y) / w) + (0.5 - dry) * 0.30 + (1.0 - heart) * 0.05 * (1.0 + k);
        c = mix(c, inks[i], smoothstep(need - 0.012, need + 0.030, hair) * smoothstep(1.05, 0.90, abs(y) / w) * (0.30 + 0.07 * k));
    }
    c += spray(0.05 + 0.10 * exp(-d * d * 30.0), 100.0, 0.8, 0.0);
#elif MILKY_LOOK == 3 // stars and nothing else: a river of thousands, dark where dust stands before them
    float f = cloudy_(3.0, 0.1), g = cloudy_(5.0, 0.6), y = d + (f - 0.5) * 0.22, w = 0.17 + 0.11 * heart;
    float much_ = exp(-y * y / (w * w)) * (0.60 + 0.40 * heart) * (0.35 + 0.65 * smoothstep(0.28, 0.60, g));
    float rift = smoothstep(0.055, 0.015, abs(y + (g - 0.5) * 0.25 + 0.01)) * smoothstep(0.38, 0.52, f + 0.12 * heart);
    much_ *= 1.0 - 0.92 * rift;
    c += mix(HEX(0x4a62b8), HEX(0xd8c8d8), much_) * much_ * 0.52;
    c += spray(0.02 + 0.98 * much_, 230.0, 0.95, 0.0) + spray(0.03 + 0.65 * much_, 120.0, 1.10, 40.0) + spray(0.02 + 0.10 * much_, 42.0, 1.0, 90.0);
#elif MILKY_LOOK == 4 // like our clouds: a few large, calm washes laid over one another, all in the blue of the night
    vec4 big = P(2.0, 0.42, 0.15), mid = P(5.0, 0.95, 0.55);
    float w = 0.17 + 0.10 * heart, y = d + (big.z - 0.5) * 0.16, F = exp(-y * y / (w * w)) + (big.x - 0.5) * 0.45 + (mid.x - 0.5) * 0.22;
    vec3 inks[3] = vec3[3](HEX(0x2f4f9a), HEX(0x5f86c8), HEX(0xc9d8ee));
    for (int i = 0; i < 3; i++) {
        float lim = 0.42 + 0.30 * float(i) - 0.10 * heart, in_ = smoothstep(lim - 0.008, lim + 0.008, F), rim = in_ * smoothstep(lim + 0.07, lim, F);
        c = mix(c, inks[i] * (1.0 - 0.16 * rim), in_ * 0.46);
    }
    float lane = abs(y + (mid.z - 0.5) * 0.16) - 0.012 - 0.050 * heart * smoothstep(0.35, 0.65, big.w);
    c = mix(c, sky * 0.80, smoothstep(0.006, -0.006, lane) * smoothstep(0.55, 0.75, F) * 0.80);
    c += spray(0.05 + 0.10 * exp(-d * d * 25.0), 95.0, 0.85, 0.0);
#else // as on a long exposure: a golden heart, brown dust in fine threads, blue arms
    float f = cloudy_(3.0, 0.1), g = cloudy_(6.0, 0.6 + f * 0.12), k = cloudy_(5.0, 0.9 + f * 0.20), y = d + (f - 0.5) * 0.14;
    float bulge = exp(-(along * along * 1.6 + d * d * 26.0)), w = 0.12 + 0.09 * heart, body = exp(-y * y / (w * w)) * (0.45 + 0.55 * heart);
    float lit = clamp(body * (0.42 + 1.1 * (g - 0.42)) + bulge * 0.34, 0.0, 1.0);
    float thread = 1.0 - smoothstep(0.0, 0.055, abs(k - 0.5)), dust = clamp(thread * 0.75 + smoothstep(0.54, 0.70, k) * 0.8, 0.0, 1.0) * exp(-y * y / (w * w * 0.40)) * (0.4 + 0.6 * heart);
    vec3 light_ = mix(HEX(0x5068b8), HEX(0xf2d4a4), smoothstep(0.20, 0.85, lit + bulge * 0.25 - 0.08));
    c = mix(c, light_, smoothstep(0.0, 0.95, lit) * 0.74);
    c = mix(c, mix(HEX(0x12142e), HEX(0x3a2430), 0.35 + 0.5 * bulge), dust * 0.80 * smoothstep(0.05, 0.4, lit));
    c += HEX(0xe0507a) * smoothstep(0.64, 0.70, P(9.0, 1.5, 0.3).y) * body * 0.10;
    c += spray(0.05 + 0.55 * lit * (1.0 - dust), 190.0, 0.65, 0.0) + spray(0.04, 60.0, 0.9, 50.0);
#endif
    return mix(sky, c, much * smoothstep(0.62, 0.45, abs(d)));
}
#endif
