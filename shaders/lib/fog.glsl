// The game's own fog, as in Minecraft 1.20.1. Quicreate, Alex's Caves and Ad Astra change it, so it
// is always read, never replaced.
uniform vec3 fogColor;
uniform float fogStart;
uniform float fogEnd;
uniform int fogShape;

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
uniform float sunAngle;
uniform float rainStrength;
uniform float blindness;
uniform float darknessFactor;
uniform int isEyeInWater;
uniform ivec2 eyeBrightnessSmooth;
// The far haze is the painted sky's colour, or there would be a seam. Thick fog (caves, blindness, what
// other mods do) keeps the game's
vec3 fogTone(vec3 pos) {
    float own = smoothstep(70.0, 110.0, fogEnd) * smoothstep(20.0, 120.0, float(eyeBrightnessSmooth.y)) * (isEyeInWater == 0 ? 1.0 : 0.0) * (1.0 - blindness) * (1.0 - darknessFactor);
    return mix(fogColor, skyTone(normalize(pos), sunAngle, rainStrength), own);
}
#else
vec3 fogTone(vec3 pos) { return fogColor; }
#endif

vec3 gameFog(vec3 color, float dist, vec3 pos) {
    return dist <= fogStart ? color : mix(color, fogTone(pos), dist < fogEnd ? smoothstep(fogStart, fogEnd, dist) : 1.0);
}

float gameFogFade(float dist) {
    return dist <= fogStart ? 1.0 : dist >= fogEnd ? 0.0 : 1.0 - smoothstep(fogStart, fogEnd, dist);
}
