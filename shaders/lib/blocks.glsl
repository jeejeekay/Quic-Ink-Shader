// How blocks look less flat (Jake's choice from five mock-ups: calm with soft ink edges). Soft coloured light per
// corner, pictures a little softer than they are, and a little depth from their brightness. The ink is in
// program/final.glsl. Tried and dropped: more contrast, a relief from one neighbouring pixel (it looked like the
// picture lying over itself, shifted), washes over the land, and calming a picture toward the average of its whole
// block: the dirt below the grass took on some of the green and no longer matched the dirt next to it.
uniform sampler2D gtexture;

#ifdef VSH
// Once per frame, from shaders.properties (tools/build.py writes them there from the two lines below)
// sun: TIMES(0xfff6e4, 0xffc490, 0xffc4bc, 0xc4d0ff) * 1.08
// air: TIMES(0xc6d2f0, 0xb49ad6, 0xb6a4e8, 0x94a4e0) * 1.10
uniform vec3 blockSun;
uniform vec3 blockAir;
uniform vec3 blockLamp; // to the sun or the moon, a little from the south, so that north and south differ
uniform vec3 depthLamp; // the same for the depth, always from above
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
#else
    return vec3(shade);
#endif
}
// Which way the light falls over the picture, one step long: the same for all of a side, so worked out here
vec2 blockSlope(vec3 normal, vec4 tangent) {
    return vec2(dot(tangent.xyz, depthLamp), dot(cross(tangent.xyz, normal) * tangent.w, depthLamp)) * 1.5 / vec2(textureSize(gtexture, 0));
}
#endif

#ifdef FSH
#if BLOCK_DEPTH > 0 || BLOCK_SOFT > 0
// Two looks at the picture's half-size copy, one toward the light and one away from it, give both:
// their difference is a slope as from a normal map (bright is high), and their middle is the picture softened right
// here, so grass stays grass and dirt stays dirt. Near by only; further off the copies of the picture do it by themselves
vec3 blockSoft(vec3 pic, vec2 uv, vec4 sprite, vec2 slope, float away) {
    float near_ = (1.0 - smoothstep(24.0, 40.0, away)) * 0.01;
    if (near_ <= 0.0) return pic;
    vec2 low = sprite.xy - sprite.zw, high = sprite.xy + sprite.zw;
    vec4 a = textureLod(gtexture, clamp(uv - slope, low, high), 1.0), b = textureLod(gtexture, clamp(uv + slope, low, high), 1.0);
    if (a.a * b.a < 0.98) return pic; // next to a hole
    float lift = clamp(dot(a.rgb - b.rgb, vec3(0.27, 0.50, 0.13)), -0.14, 0.14);
    return mix(pic, (a.rgb + b.rgb) * 0.5, float(BLOCK_SOFT) * near_) * (1.0 + lift * float(BLOCK_DEPTH) * near_);
}
#endif
#endif
