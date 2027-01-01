// The game's own fog, as in Minecraft 1.20.1. Quicreate, Alex's Caves and Ad Astra change it, so it
// is always read, never replaced.

// pos: seen from the camera, not turned with it
float fogDistance(vec3 pos) {
    return fogShape == 1 ? max(length(pos.xz), abs(pos.y)) : length(pos);
}

#ifdef SKY
#ifdef WORLD_OVERWORLD
#define PAINTED_SKY
#endif
#endif
#ifdef PAINTED_SKY
#include "/lib/palette.glsl"
// The far haze is the painted sky's colour, or there would be a seam. Thick fog (caves, blindness, what
// other mods do) keeps the game's
vec3 fogTone(vec3 pos) {
    float own = smoothstep(70.0, 110.0, fogEnd) * smoothstep(20.0, 120.0, float(eyeBrightnessSmooth.y)) * (isEyeInWater == 0 ? 1.0 : 0.0) * (1.0 - blindness) * (1.0 - darknessFactor);
    return mix(fogColor, skyTone(lifted(normalize(pos), horizonDip()), sunAngle, rainStrength), own);
}
#elif defined WORLD_VENUS
#include "/lib/palette.glsl"
#ifndef PLAIN_FOG // (Create's parts can't read our pictures)
#include "/lib/dome.glsl"
#include "/lib/paint.glsl"
#endif
#include "/lib/airs.glsl"
// Venus: the game's fog goes black with the night. Here it is banks of sulphur that glow by themselves and
// roll past. rgb the colour, a the hills that shape the banks
vec4 murk(vec3 dir) {
    vec3 when, c0, c1, c2, c3, cloudy, dusk;
    airColors(sunAngle, when, c0, c1, c2, c3, cloudy, dusk);
    vec3 pale = THREE(0xffe6a4, 0xffc070, 0xc8743c), gold = THREE(0xf6bc5c, 0xf08a48, 0x994a34), rust = THREE(0xd98a40, 0xb8503e, 0x6a3038);
#ifdef PLAIN_FOG
    vec4 h = vec4(0.5);
    vec3 c = gold;
#else
    vec4 h = domeAt(drifting(dir * vec3(1.0, 2.6, 1.0), frameTimeCounter * 0.012));
    float edge, v = washesSoft(0.50 - dir.y * 0.45 + (h.x - 0.5) * 0.70 + (h.z - 0.5) * 0.25, 5.0, 0.07, edge);
    vec3 c = ramp4(pale, mix(pale, gold, 0.7), gold, rust, v) * (1.0 - 0.10 * edge);
    c = mix(c, HEX(0xd8cc60) * dot(when, vec3(1.0, 0.8, 0.5)), smoothstep(0.72, 0.76, h.y) * 0.22); // acid
#endif
    vec3 sun = sunAt(sunAngle);
    sun.x = -sun.x; // runs backwards
    float to = max(dot(dir, sun), 0.0);
    c = mix(c, vec3(1.0, 0.94, 0.72), to * to * to * to * 0.45 * (1.0 - when.z));
    // Higher up the sky shows through. Far land takes on the same colours, so that it grows out of the fog: with the
    // bright sulphur of the horizon all over it, a volcano would glow like gold in front of a night sky
    vec3 seen = lifted(dir, horizonDip());
    float open = smoothstep(0.06, 0.45, seen.y) * 0.85;
    if (open > 0.0) {
#ifdef PLAIN_FOG
        c = mix(c, ramp4(c0, c1, c2, c3, pow(seen.y, 0.62)), open);
#else
        c = mix(c, airSky(seen, when, c0, c1, c2, c3, cloudy, dusk), open);
#endif
    }
    // dimmer in caves, and other fogs win: water, lava, blindness
    c *= 0.30 + 0.70 * smoothstep(0.0, 140.0, float(eyeBrightnessSmooth.y));
    return vec4(mix(c, fogColor, max(isEyeInWater == 0 ? 0.0 : 1.0, max(blindness, darknessFactor))), h.y);
}
vec3 fogTone(vec3 pos) { return murk(normalize(pos)).rgb; }
#elif (defined WORLD_NETHER || defined WORLD_END) && defined SKY
#define PAINTED_DEEPS
#include "/lib/palette.glsl"
#ifndef PLAIN_FOG
#include "/lib/dome.glsl"
#include "/lib/paint.glsl"
#endif
#include "/lib/deeps.glsl"
vec3 fogTone(vec3 pos) {
    float bank;
#ifdef WORLD_NETHER
    return deeps(normalize(pos), 0.0, bank);
#else
    return deepMist(normalize(pos), bank);
#endif
}
#else
vec3 fogTone(vec3 pos) { return fogColor; }
#endif

// From high up the land fades much sooner, so that it melts into the haze instead of ending in a ring
float fogBegin() {
#ifdef CURVED
    return mix(fogStart, min(fogStart, fogEnd * 0.45), smoothstep(80.0, 300.0, STEADY - GROUND));
#elif defined WORLD_END && defined PAINTED_DEEPS
    return fogEnd * 0.42; // the islands grow out of the mist, also while the dragon lives (the game's own begins at your feet then)
#else
    return fogStart;
#endif
}

#if MIST > 0 && defined PAINTED_SKY
#ifndef PLAIN_FOG
#include "/lib/paint.glsl"
#endif
// Low mist over the water and in the hollows, in banks that drift. Thick at dawn and in rain, thin at dusk and by
// night, none by day: then this ends at the first line that asks. It gets thinner upward; how much of it lies
// between the eye and a place has an exact answer, so no steps are needed
vec3 mist(vec3 color, vec3 pos) {
    if (rainStrength <= 0.0 && abs(sunAngle - 0.25) < 0.17) return color; // by day
    float s = sin(sunAngle * 6.2831853), low = 1.0 - smoothstep(0.02, 0.38, abs(s - 0.06));
    float much = max(low * (cos(sunAngle * 6.2831853) > 0.0 ? 1.0 : 0.40), max(rainStrength * 0.60, s < 0.0 ? 0.22 : 0.0)) * float(MIST) * 0.01;
    much *= smoothstep(40.0, 200.0, float(eyeBrightnessSmooth.y)) * (isEyeInWater == 0 ? 1.0 : 0.0);
    float way = length(pos.xz);
    if (much < 0.01 || way < 5.0) return color;
    // (heights as they are without the bend)
    float bend = max(way - CURVE_FLAT, 0.0) / max(far - CURVE_FLAT, 64.0), eye = cameraPosition.y - GROUND, there = eye + pos.y + bend * bend * float(CURVE);
#ifndef PLAIN_FOG
    vec4 banks = texture(paint, (pos.xz + cameraPosition.xz) / 210.0 + frameTimeCounter * vec2(0.0011, 0.0006));
    there -= (banks.y - 0.5) * 7.0;
#else
    vec4 banks = vec4(0.5);
#endif
    const float tall = 5.0;
    float a = max(min(eye, there), 0.0), b = max(max(eye, there), a + 0.01), over = there < 0.0 && eye > 0.0 ? eye / (eye - there) : 1.0;
    float full = tall * (exp(-a / tall) - exp(-b / tall)) / (b - a) * over; // how thick it is on the way, on average
    float hidden = 1.0 - exp(-full * (way - 5.0) * 0.085 * much * (0.18 + 1.6 * smoothstep(0.30, 0.78, banks.x)));
#ifndef PLAIN_FOG
    float edge; // a few veils of paint, one behind the other
    hidden = washesSoft(hidden, 6.0, 0.16, edge) * 0.86;
#else
    hidden *= 0.86;
#endif
    float white = 0.34;
#ifdef SNOW_LIGHT
    white += 0.30 * snowy * rainStrength;
#endif
    return mix(color, mix(fogTone(vec3(pos.x, 0.02 * way, pos.z)), vec3(1.0), white * (1.0 - smoothstep(-0.2, 0.0, -s))), hidden);
}
#else
vec3 mist(vec3 color, vec3 pos) { return color; }
#endif

// Under water the game's fog stands at 24 blocks when you fall in, and only opens slowly. The sea has a fog of its own
// (dive() in final.glsl), which goes by DIVE_SIGHT, so there the game's stays out. Quicreate's chunk search knows that, too
#ifdef WATER
#define OWN_FOG (isEyeInWater == 1 && blindness + darknessFactor <= 0.0)
#else
#define OWN_FOG false
#endif

vec3 gameFog(vec3 color, float dist, vec3 pos) {
    if (OWN_FOG) return color;
    float begin = fogBegin();
    color = mist(color, pos);
    if (dist <= begin) return color;
    float much = dist < fogEnd ? smoothstep(begin, fogEnd, dist) : 1.0;
#if (defined WORLD_VENUS || defined PAINTED_DEEPS) && !defined PLAIN_FOG
    // in veils, one behind the other, with wandering edges
#ifdef WORLD_VENUS
    vec4 fog = murk(normalize(pos));
#else
    vec4 fog;
#ifdef WORLD_NETHER
    fog.rgb = deeps(normalize(pos), smoothstep(0.80, 1.0, much), fog.a); // the glowing rims only where nothing is left to see
#else
    fog.rgb = deepMist(normalize(pos), fog.a);
#endif
    fog.a = mix(0.5, fog.a, smoothstep(0.25, 0.65, much)); // (no blotches on the ground at your feet)
#endif
    float edge, veils = washesSoft(much + (fog.a - 0.5) * much * (1.0 - much) * 1.6, 5.0, 0.10, edge);
    return mix(color, fog.rgb * (1.0 - 0.10 * edge * (1.0 - much)), mix(much, veils, 0.8 * (1.0 - much * much)));
#else
    return mix(color, fogTone(pos), much);
#endif
}

float gameFogFade(float dist) {
    if (OWN_FOG) return 1.0;
    float begin = fogBegin();
    return dist <= begin ? 1.0 : dist >= fogEnd ? 0.0 : 1.0 - smoothstep(begin, fogEnd, dist);
}
