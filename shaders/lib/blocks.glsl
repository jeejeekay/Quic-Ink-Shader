// How blocks look less flat. Three things, each cheap: coloured light (per corner), relief (one more look at the
// block's picture, close by only) and washes of paint over the land (one look).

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
    lamp = lamp.y < -0.05 ? -lamp : lamp; // the moon
    lamp = normalize(lamp + vec3(0.0, 0.0, 0.35)); // a little from the south, so that north and south differ
    float lit = side == 1.0 && n.y < 0.9 ? 0.7 : max(smoothstep(-0.20, 0.75, dot(normal, lamp)), normal.y > 0.9 ? 0.45 : 0.0); // plants: from all round
    float open = smoothstep(0.70, 0.97, sky) * (1.0 - 0.75 * rainStrength);
    vec3 sun = TIMES(0xfff3dc, 0xffb070, 0xffb0ac, 0xb4c4ff) * 1.24, air = TIMES(0xb4c6f4, 0xa98ad6, 0xa892e8, 0x8496e0) * 1.12;
#if defined WORLD_MARS
    sun = vec3(1.16, 1.05, 0.92); air = vec3(0.98, 0.80, 0.80);
#elif defined WORLD_VENUS || defined WORLD_MERCURY
    sun = vec3(1.18, 1.03, 0.84); air = vec3(0.98, 0.76, 0.72);
#endif
    side = mix(side, 0.54 + 0.56 * lit, 0.60 * open * (1.0 - step(0.9, normal.y)));
    // corners: the paint lies thicker there, and it is blue rather than black
    vec3 deep = pow(vec3(max(corner, 0.05)), mix(vec3(1.10, 1.22, 1.28), vec3(1.42, 1.30, 0.98), smoothstep(0.2, 0.8, sky)));
    return side * deep * mix(vec3(1.0), mix(air, sun, lit), 0.78 * open);
#else
    return vec3(shade);
#endif
}
#endif

#ifdef FSH
// The land in soft washes of its own colour, warmer here and cooler there, so that it doesn't look tiled
#if BLOCK_WASH > 0
vec3 blockWash(vec3 color, vec2 place) {
    const float much = float(BLOCK_WASH) * 0.01;
    vec4 h = texture(paint, place / 47.0);
    float x = h.x - 0.56, stroke = smoothstep(-0.012, 0.012, x), rim = stroke * max(1.0 - x / 0.05, 0.0);
    color *= 1.0 + much * (0.06 - 0.11 * stroke - 0.07 * rim + (h.z - 0.5) * 0.14);
    return color * mix(vec3(1.0), mix(vec3(1.08, 1.01, 0.92), vec3(0.91, 1.00, 1.09), smoothstep(0.30, 0.70, h.y)), much);
}
#endif
#if BLOCK_RELIEF > 0
// Every pixel of a block's picture that is brighter than its neighbour toward the light stands out a little
float blockRelief(vec3 pic, vec2 uv, vec4 sprite, vec3 pos, float away) {
    vec3 px = dFdx(pos), py = dFdy(pos);
    vec2 ux = dFdx(uv), uy = dFdy(uv);
    float area = ux.x * uy.y - uy.x * ux.y;
    if (away > 28.0 || abs(area) < 1.0e-14) return 1.0;
    vec3 lamp = sunAt(sunAngle);
    lamp = normalize((lamp.y < -0.05 ? -lamp : lamp) + vec3(0.25, 0.55, 0.45)); // always from above, or dawn would dig trenches
    vec2 to = vec2(dot(px * uy.y - py * ux.y, lamp), dot(py * ux.x - px * uy.x, lamp)) * sign(area);
    to /= max(max(abs(to.x), abs(to.y)), 1.0e-9); // toward the light on the picture
    vec2 near_ = clamp(uv + to / vec2(textureSize(gtexture, 0)), sprite.xy - sprite.zw, sprite.xy + sprite.zw);
    const vec3 eye = vec3(0.30, 0.55, 0.15);
    float rise = dot(pic, eye) - dot(textureLod(gtexture, near_, 0.0).rgb, eye);
    return 1.0 + clamp(rise * 1.5, -0.22, 0.26) * float(BLOCK_RELIEF) * 0.01 * (1.0 - smoothstep(14.0, 28.0, away));
}
#endif
#endif
