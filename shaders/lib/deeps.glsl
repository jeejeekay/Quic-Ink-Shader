#ifndef DEEPS_GLSL
#define DEEPS_GLSL 1
// The Nether and the End. Neither has a sky or a time of day: what lies behind everything is paint, and far land fades
// into the very same paint, so that shapes grow out of it. rgb the colour, a the hills that shape the banks
#ifdef WORLD_NETHER
// Smoke. Its colour is the game's own fog of the biome: red, crimson, violet, the blue-green of the soul sand, grey
vec4 deeps(vec3 dir) {
    float most = max(fogColor.r, max(fogColor.g, fogColor.b));
    vec3 hue = fogColor / max(most, 0.02);
    float k = clamp(sqrt(most / 0.20), 0.80, 1.35), edge = 0.0;
#ifdef PLAIN_FOG
    vec4 h = vec4(0.5);
#else
    vec4 h = domeAt(drifting(dir * vec3(1.0, 1.9, 1.0), frameTimeCounter * 0.010));
#endif
    float v = 0.46 + dir.y * 0.50 + (h.x - 0.5) * 0.60 + (h.z - 0.5) * 0.22;
#ifndef PLAIN_FOG
    v = washesSoft(v, 6.0, 0.06, edge);
#endif
#if NETHER_LOOK == 1 // smoke lit from below by the lava
    vec3 c = ramp4(hue * 0.66 + vec3(0.13, 0.055, 0.02), hue * 0.40 + vec3(0.04, 0.015, 0.01), hue * 0.17 + 0.012, hue * 0.06 + 0.008, v) * k;
    c *= 1.0 - 0.18 * edge;
#elif NETHER_LOOK == 2 // thin, bright washes on paper
    vec3 c = ramp4(mix(hue, vec3(1.0, 0.92, 0.80), 0.50) * 0.92, mix(hue, vec3(1.0, 0.85, 0.72), 0.24) * 0.74, hue * 0.50 + 0.03, hue * 0.27 + 0.02, v) * min(k, 1.05);
    c *= 1.0 - 0.12 * edge;
#else // dark ink with glowing rims
    vec3 c = ramp4(hue * 0.20 + 0.02, hue * 0.11 + 0.012, hue * 0.06 + 0.008, hue * 0.03 + 0.005, v) * k;
    c += (hue * 0.75 + vec3(0.18, 0.07, 0.02)) * edge * edge * 0.55 * (1.0 - 0.75 * v);
#endif
    return vec4(mix(c, fogColor, max(isEyeInWater == 0 ? 0.0 : 1.0, max(blindness, darknessFactor))), h.y);
}
#else
vec4 deeps(vec3 dir) {
    float edge = 0.0, edge2 = 0.0, up = dir.y;
#ifdef PLAIN_FOG
    vec4 h = vec4(0.5), g = vec4(0.5);
#else
#if END_LOOK == 3
    vec4 h = domeAt(drifting(vec3(dir.x, dir.y * 1.3, dir.z), frameTimeCounter * 0.006)), g;
    float a = (1.0 - up) * 1.9 + frameTimeCounter * 0.010, ca = cos(a), sa = sin(a); // the whole sky turns round the zenith, faster further out
    vec3 whirl = vec3(dir.x * ca - dir.z * sa, up * 0.55, dir.x * sa + dir.z * ca);
    g = domeAt(whirl);
#else
    vec4 h = domeAt(drifting(dir * vec3(1.0, 1.5, 1.0), frameTimeCounter * 0.004)), g = domeAt(drifting(dir.zxy * vec3(1.0, 1.2, 1.0), 3.0 - frameTimeCounter * 0.005));
#endif
#endif
#if END_LOOK == 1 // violet depths with a river of pale paint
    float river = exp(-pow(dot(dir, vec3(0.42, 0.50, 0.757)) / 0.38, 2.0)), v = river * (0.35 + 0.75 * g.z) + (h.x - 0.5) * 0.55 + 0.20 - 0.12 * up;
#ifndef PLAIN_FOG
    v = washesSoft(v, 6.0, 0.05, edge);
#endif
    vec3 c = ramp4(HEX(0x0d0a1e), HEX(0x251a48), HEX(0x58408c), HEX(0xb598d8), v);
    c = mix(c, HEX(0x1f6672), smoothstep(0.60, 0.63, h.y) * 0.34);
    c = mix(c, HEX(0xa85a94), smoothstep(0.62, 0.65, g.w) * 0.30 * (0.3 + river));
    c *= 1.0 - 0.14 * edge;
#elif END_LOOK == 2 // pale: lavender over a horizon the colour of the End's stone
    float low = sqrt(up * up + 0.004) - 0.063, v = low * (up < 0.0 ? 1.15 : 0.95) + 0.05 + (h.x - 0.5) * (0.14 + 0.28 * smoothstep(0.0, 0.25, abs(up)));
#ifndef PLAIN_FOG
    v = washesSoft(v, 7.0, 0.05, edge);
#endif
    vec3 c = ramp4(HEX(0xe6dcb8), HEX(0xb9a0cc), HEX(0x6f5ba2), HEX(0x2f2558), v);
    c = mix(c, HEX(0xf2c8d0), smoothstep(0.60, 0.64, g.y) * 0.26);
    c = mix(c, HEX(0x7fb8b4), smoothstep(0.64, 0.67, h.w) * 0.22);
    c *= 1.0 - 0.10 * edge;
#else // one great whirl of ink round a dark eye overhead
    float ring = exp(-pow((up - 0.52) / 0.24, 2.0)), v = ring * (0.30 + 0.80 * g.x) + (g.z - 0.5) * 0.50 + 0.14 - smoothstep(0.80, 0.97, up) * 0.5;
#ifndef PLAIN_FOG
    v = washesSoft(v, 6.0, 0.05, edge);
#endif
    vec3 c = ramp4(HEX(0x0a0818), HEX(0x2a1a44), HEX(0x7a4a8e), HEX(0xe4c4dc), v);
    c = mix(c, HEX(0x2a7480), smoothstep(0.58, 0.61, g.y) * 0.30);
    c *= 1.0 - 0.14 * edge;
#endif
    return vec4(mix(c, fogColor, max(isEyeInWater == 0 ? 0.0 : 1.0, max(blindness, darknessFactor))), h.y);
}
#endif
#endif
