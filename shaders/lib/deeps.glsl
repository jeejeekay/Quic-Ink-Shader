#ifndef DEEPS_GLSL
#define DEEPS_GLSL 1
// The Nether and the End: neither has a sky or a time of day, so what lies behind everything is paint.
// Things far off never fade into its crisp shapes: then those lie across a pillar or a dragon as if it were glass (Jake,
// 2027-01-01). They fade into a calm colour first
vec3 otherFogs(vec3 c) { return mix(c, fogColor, max(isEyeInWater == 0 ? 0.0 : 1.0, max(blindness, darknessFactor))); }

#ifdef WORLD_NETHER
// Dark ink with glowing rims. Its colour is the game's own fog of the biome: red, crimson, violet, the blue-green of the soul
// sand, grey. rims: how much of them shows, 0 is the calm colour
vec3 deeps(vec3 dir, float rims, out float bank) {
    float most = max(fogColor.r, max(fogColor.g, fogColor.b)), edge = 0.0;
    vec3 hue = fogColor / max(most, 0.02);
#ifdef PLAIN_FOG
    vec4 h = vec4(0.5);
#else
    vec4 h = domeAt(drifting(dir * vec3(1.0, 1.9, 1.0), frameTimeCounter * 0.010));
#endif
    bank = h.y;
    float v = 0.46 + dir.y * 0.50 + ((h.x - 0.5) * 0.60 + (h.z - 0.5) * 0.22) * (0.35 + 0.65 * rims);
#ifndef PLAIN_FOG
    if (rims > 0.0) v = mix(v, washesSoft(v, 6.0, 0.06, edge), rims);
#endif
    vec3 c = ramp4(hue * 0.20 + 0.02, hue * 0.11 + 0.012, hue * 0.06 + 0.008, hue * 0.03 + 0.005, v) * clamp(sqrt(most / 0.20), 0.80, 1.35);
    c += (hue * 0.75 + vec3(0.18, 0.07, 0.02)) * edge * edge * 0.55 * (1.0 - 0.75 * v) * rims;
    return otherFogs(c);
}

#else
// The End's mist: soft banks of violet round the horizon and in the void below. Thicker while the dragon lives, as the
// game's own fog is then
vec3 deepMist(vec3 dir, out float bank) {
#ifdef PLAIN_FOG
    vec4 h = vec4(0.5);
#else
    vec4 h = domeAt(drifting(dir * vec3(1.0, 2.2, 1.0), frameTimeCounter * 0.008));
#endif
    bank = h.y;
    return otherFogs(ramp4(HEX(0x6b5596), HEX(0x4b3a78), HEX(0x33265c), HEX(0x1d1540), clamp(0.40 + dir.y * (dir.y < 0.0 ? -0.55 : 0.75) + (h.x - 0.5) * 0.55, 0.0, 1.0)));
}
// how much of the sky the mist covers
float mistOver(float up) {
    float thick = 1.0 - smoothstep(110.0, 190.0, fogEnd);
    return up < 0.0 ? 1.0 : mix(1.0 - smoothstep(0.03, 0.34, up), 1.0 - 0.72 * smoothstep(0.10, 0.75, up), thick);
}
#ifndef PLAIN_FOG
// The sky: one great whirl of ink round a dark eye overhead. The further out, the faster it turns
vec3 deepSky(vec3 dir) {
    float up = dir.y, bank, hide = mistOver(up);
    vec3 mist_ = deepMist(dir, bank);
    hide = clamp(hide + (bank - 0.5) * 0.9 * hide * (1.0 - hide), 0.0, 1.0);
    if (hide >= 1.0) return mist_;
    float a = (1.0 - up) * 1.9 + frameTimeCounter * 0.010, ca = cos(a), sa = sin(a), edge;
    vec4 g = domeAt(vec3(dir.x * ca - dir.z * sa, up * 0.55, dir.x * sa + dir.z * ca));
    float ring = exp(-pow((up - 0.52) / 0.24, 2.0)), v = washesSoft(ring * (0.30 + 0.80 * g.x) + (g.z - 0.5) * 0.50 + 0.14 - smoothstep(0.80, 0.97, up) * 0.5, 6.0, 0.05, edge);
    vec3 c = ramp4(HEX(0x0a0818), HEX(0x2a1a44), HEX(0x7a4a8e), HEX(0xe4c4dc), v);
    c = mix(c, HEX(0x2a7480), smoothstep(0.58, 0.61, g.y) * 0.30) * (1.0 - 0.14 * edge);
    return mix(otherFogs(c), mist_, hide);
}
#endif
#endif
#endif
