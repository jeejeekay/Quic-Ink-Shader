// How blocks look less flat (Jake's choice from five mock-ups: calm with soft ink edges). Soft coloured light per
// corner, pictures calmed toward the colour of their block, and a little depth from their brightness. The ink is
// in program/final.glsl. Tried and dropped: more contrast, a relief from one neighbouring pixel (it looked like
// the picture lying over itself, shifted), washes over the land.

#ifdef VSH
#include "/lib/palette.glsl"
// shade: what the game has worked out, the shade of the side times that of the corner. sky: how open the place is
vec3 blockLight(vec3 normal, float shade, float sky) {
#if defined BLOCK_LIGHT && !defined WORLD_NETHER && !defined WORLD_END
    // take the two apart
    vec3 n = abs(normal);
    float side = n.y > 0.9 ? (normal.y > 0.0 ? 1.0 : 0.5) : n.z > 0.9 ? 0.8 : n.x > 0.9 ? 0.6 : 1.0, corner = min(shade / side, 1.0);
    vec3 lamp = sunAt(sunAngle);
#ifdef WORLD_VENUS
    lamp.x = -lamp.x;
#endif
    vec4 t = timeOfDay(sunAngle);
    lamp = normalize((lamp.y < -0.05 ? -lamp : lamp) + vec3(0.0, 0.0, 0.5)); // or the moon; a little from the south, so that north and south differ
    float lit = side == 1.0 && n.y < 0.9 ? 0.7 : max(smoothstep(-0.35, 0.75, dot(normal, lamp)), normal.y > 0.9 ? 0.6 : 0.0); // plants: from all round
    float open = smoothstep(0.70, 0.97, sky) * (1.0 - 0.75 * rainStrength);
    vec3 sun = TIMES(0xfff6e4, 0xffc490, 0xffc4bc, 0xc4d0ff) * 1.08, air = TIMES(0xc6d2f0, 0xb49ad6, 0xb6a4e8, 0x94a4e0) * 1.10;
#if defined WORLD_MARS
    sun = vec3(1.08, 1.00, 0.90); air = vec3(1.00, 0.88, 0.88);
#elif defined WORLD_VENUS || defined WORLD_MERCURY
    sun = vec3(1.08, 0.98, 0.86); air = vec3(1.00, 0.85, 0.82);
#endif
    side = mix(mix(side, 1.0, 0.30), 0.74 + 0.28 * lit, 0.6 * open * (1.0 - step(0.9, normal.y)));
    // corners: a blue wash rather than black
    return side * mix(vec3(0.62, 0.62, 0.80), vec3(1.0), corner) * mix(vec3(1.0), mix(air, sun, lit), 0.75 * open);
#else
    return vec3(shade);
#endif
}
#endif

#ifdef FSH
// The pixels of the picture, calmed toward the colour of the whole block: its smallest copy (needs the game's
// mipmaps at 4). Pictures with holes have no fair average and stay as they are
#if BLOCK_CALM > 0
vec3 blockCalm(vec3 pic, vec2 middle) {
    vec4 all = textureLod(gtexture, middle, 4.0);
    return mix(pic, all.rgb, float(BLOCK_CALM) * 0.01 * smoothstep(0.90, 0.99, all.a));
}
#endif
#if BLOCK_DEPTH > 0
// Depth as from a normal map made of the picture's brightness: bright is high. Only the slope toward the light
// counts, so two looks do, one on each side, at the copy of half the size: soft bumps, not one per pixel
float blockDepth(vec2 uv, vec4 sprite, vec3 pos, float away) {
    vec3 px = dFdx(pos), py = dFdy(pos);
    vec2 ux = dFdx(uv), uy = dFdy(uv);
    float area = ux.x * uy.y - uy.x * ux.y;
    if (away > 24.0 || abs(area) < 1.0e-14) return 1.0;
    vec3 lamp = sunAt(sunAngle);
    lamp = normalize((lamp.y < -0.05 ? -lamp : lamp) + vec3(0.25, 0.55, 0.45)); // always from above
    vec2 to = vec2(dot(px * uy.y - py * ux.y, lamp), dot(py * ux.x - px * uy.x, lamp)) * sign(area);
    to *= 1.5 / max(length(to), 1.0e-9) / vec2(textureSize(gtexture, 0));
    vec2 low = sprite.xy - sprite.zw, high = sprite.xy + sprite.zw;
    float slope = dot(textureLod(gtexture, clamp(uv - to, low, high), 1.0).rgb - textureLod(gtexture, clamp(uv + to, low, high), 1.0).rgb, vec3(0.30, 0.55, 0.15));
    return 1.0 + clamp(slope * 0.9, -0.14, 0.14) * float(BLOCK_DEPTH) * 0.01 * (1.0 - smoothstep(12.0, 24.0, away));
}
#endif
#endif
