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

vec3 gameFog(vec3 color, float dist) {
    return dist <= fogStart ? color : mix(color, fogColor, dist < fogEnd ? smoothstep(fogStart, fogEnd, dist) : 1.0);
}

float gameFogFade(float dist) {
    return dist <= fogStart ? 1.0 : dist >= fogEnd ? 0.0 : 1.0 - smoothstep(fogStart, fogEnd, dist);
}
