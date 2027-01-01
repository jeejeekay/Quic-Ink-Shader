// Soft coloured light on blocks, per corner (the ink is in program/final.glsl). Jake's choice after trying it in game:
// this light and thin ink lines, nothing else. Tried and dropped: more contrast, relief and depth from the brightness of
// the pictures, washes over the land, and softened pictures.
uniform vec3 blockSun; // once per frame, from shaders.properties (tools/build.py writes them there from these two lines)
// sun: TIMES(0xfff6e4, 0xffc490, 0xffc4bc, 0xc4d0ff) * 1.08
// air: TIMES(0xc6d2f0, 0xb49ad6, 0xb6a4e8, 0x94a4e0) * 1.10
uniform vec3 blockAir;
uniform vec3 blockLamp; // to the sun or the moon, a little from the south, so that north and south differ
#ifdef BLOCK_LIGHT
// (Oculus only offers a switch that a program asks about in this way)
#endif
// shade: what the game has worked out, the shade of the side times that of the corner. sky: how open the place is
vec3 blockLight(vec3 normal, float shade, float sky) {
#if defined BLOCK_LIGHT && !defined WORLD_NETHER && !defined WORLD_END
    // take the two apart
    vec3 n = abs(normal);
    float side = n.y > 0.9 ? (normal.y > 0.0 ? 1.0 : 0.5) : n.z > 0.9 ? 0.8 : n.x > 0.9 ? 0.6 : 1.0, corner = min(shade / side, 1.0);
    vec3 lamp = blockLamp;
#ifdef WORLD_VENUS
    lamp.x = -lamp.x;
#endif
    float lit = side == 1.0 && n.y < 0.9 ? 0.7 : max(smoothstep(-0.35, 0.75, dot(normal, lamp)), normal.y > 0.9 ? 0.6 : 0.0); // plants: from all round
    float open = smoothstep(0.70, 0.97, sky) * (1.0 - 0.75 * rainStrength);
#if defined WORLD_MARS
    const vec3 sun = vec3(1.08, 1.00, 0.90), air = vec3(1.00, 0.88, 0.88);
#elif defined WORLD_VENUS || defined WORLD_MERCURY
    const vec3 sun = vec3(1.08, 0.98, 0.86), air = vec3(1.00, 0.85, 0.82);
#else
    vec3 sun = blockSun, air = blockAir;
#endif
    side = mix(mix(side, 1.0, 0.30), 0.74 + 0.28 * lit, 0.6 * open * (1.0 - step(0.9, normal.y)));
    // corners: a blue wash rather than black
    return side * mix(vec3(0.62, 0.62, 0.80), vec3(1.0), corner) * mix(vec3(1.0), mix(air, sun, lit), 0.75 * open);
#elif defined BLOCK_LIGHT && defined WORLD_END
    // the game's light there is greenish: under a violet sky it is violet, and the shade is softer
    return mix(shade, 1.0, 0.18) * vec3(1.20, 1.03, 1.30);
#else
    return vec3(shade);
#endif
}
