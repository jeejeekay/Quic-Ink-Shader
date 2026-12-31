// Rain and snow. The game hangs up one strip of picture for every column of blocks near you, turned toward you. The
// strips stay; what is on them is painted here: thin strokes that lean with the wind, and dabs of white that sway.
#include "/lib/common.glsl"
#include "/lib/weather.glsl"

#ifdef VSH
#include "/lib/palette.glsl"
uniform mat4 gbufferModelViewInverse;
out vec2 texcoord;
out vec2 lmcoord;
out vec4 tint;
out vec3 seenPos;
out vec3 lanes;        // how far along each of the three lanes is, in lengths of a stroke
flat out mat3 lane;    // where it hangs, how wide the stroke, and which paint
flat out vec3 every;
out vec2 fall;         // the same for the snow, in squares of half a block
out vec2 strip;       // across it, and the height in the world, in blocks
flat out vec2 column; // which block it hangs over
flat out float snow;
flat out vec3 paleInk;
flat out vec3 deepInk;
void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    gl_Position = ftransform();
    texcoord = gl_MultiTexCoord0.xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    tint = gl_Color;
    seenPos = (gbufferModelViewInverse * view).xyz;
    // the picture of the rain runs exactly from side to side, that of the snow is shifted by any amount
    snow = abs(texcoord.x - floor(texcoord.x + 0.5)) < 0.00002 ? 0.0 : 1.0;
    int corner = gl_VertexID & 3;
    float side = corner == 1 || corner == 2 ? -1.0 : 1.0;
    vec3 world = seenPos + cameraPosition;
    strip = vec2(0.5 - 0.5 * side, world.y);
    // back from the corner to the block: the strip lies across the line from your block to that one
    vec2 here = floor(cameraPosition.xz), b = floor(world.xz);
    for (int i = 0; i < 4; i++) {
        vec2 k = b - here;
        b = floor(world.xz - side * 0.5 * vec2(k.y, -k.x) / max(length(k), 0.5) + 0.001 * side);
    }
    column = mod(b, 1024.0);
    fall = vec2(strip.x, world.y + mod(frameTimeCounter * (0.8 + 0.7 * fract(column.x * 0.618 + column.y * 0.382)), 1024.0)) * 2.0;
    for (int i = 0; i < 3; i++) {
        vec3 h = hash3(column + float(i) * 37.0);
        float tall = 0.7 + 0.9 * h.z;
        every[i] = (3.6 + 3.4 * h.y) / tall;
        lane[i] = vec3(0.10 + 0.80 * h.x, 0.008 + 0.007 * h.y, fract(h.x * 9.0) < 0.62 ? 0.0 : 1.0);
        lanes[i] = (world.y + mod(frameTimeCounter * (11.0 + 5.0 * h.x), every[i] * tall)) / tall + h.z * 7.0 * every[i];
    }
#if defined SKY && defined WORLD_OVERWORLD
    paleInk = mix(skyTone(vec3(0.6, 0.12, 0.8), sunAngle, rainStrength), vec3(1.0), 0.45);
    deepInk = skyTone(vec3(0.6, 0.8, 0.0), sunAngle, rainStrength) * 0.80;
#else
    paleInk = mix(fogColor, vec3(1.0), 0.45);
    deepInk = fogColor * 0.75;
#endif
#ifdef PAINTED_RAIN
    if (snow < 0.5) { // everything leans the same way, more in a storm; at the height of the eye it hangs where it did
        float sway = 0.10 + 0.025 * sin(frameTimeCounter * 0.31) + 0.10 * thunderStrength;
        seenPos.xz -= vec2(0.87, 0.49) * sway * seenPos.y;
        gl_Position = gbufferProjection * (gbufferModelView * vec4(seenPos, 1.0));
    }
#endif
}
#endif

#ifdef FSH
#include "/lib/fog.glsl"
uniform sampler2D gtexture;
uniform sampler2D lightmap;
in vec2 texcoord;
in vec2 lmcoord;
in vec4 tint;
in vec3 seenPos;
in vec3 lanes;
flat in mat3 lane;
flat in vec3 every;
in vec2 fall;
in vec2 strip;
flat in vec2 column;
flat in float snow;
flat in vec3 paleInk;
flat in vec3 deepInk;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;

#ifdef PAINTED_RAIN
vec4 rain(float px) {
    vec4 c = vec4(0.0);
    for (int i = 0; i < 3; i++) {
        float side = abs(strip.x - lane[i].x);
        if (side > max(lane[i].y, px * 0.7) + px * 0.5) continue; // most of the strip is empty
        float at = mod(lanes[i], every[i]);
        if (at >= 1.0) continue;
        // a stroke: set down round at the foot, it runs out thin at the top
        float wide = lane[i].y * sqrt(1.0 - at) * smoothstep(0.0, 0.05, at), least = max(wide, px * 0.7);
        float a = smoothstep(least + px * 0.5, least - px * 0.5, side) * wide / least;
        if (a > c.a) c = vec4(lane[i].z < 0.5 ? paleInk : deepInk, a);
    }
    return c * vec4(vec3(1.0), 0.50);
}
#endif
#ifdef PAINTED_SNOW
vec4 flakes(float px) { // one dab in most squares of half a block; every column falls at a speed of its own
    vec3 h = hash3(floor(fall) + column * 3.0);
    vec2 q = fract(fall) - 0.5 - (h.yz - 0.5) * 0.30;
    float size = fract(h.x * 7.0), r = (0.026 + 0.066 * size * size * size) * step(h.x, 0.86);
    px *= 2.0;
    if (abs(q.y) > r * 1.8 + px || r == 0.0) return vec4(0.0);
    q.x -= 0.14 * sin(frameTimeCounter * (0.7 + h.y) + h.z * 6.3);
    // a dab of the brush: two drops of paint run into one
    float turn = h.y * 6.3 + frameTimeCounter * (h.z - 0.5), least = max(px, 0.001);
    float d = min(length(q) - r, length(q - vec2(cos(turn), sin(turn)) * r * 0.75) - r * 0.68);
    return vec4(mix(vec3(0.70, 0.79, 0.94), vec3(1.0), smoothstep(0.0, -r * 0.40, d)), 0.92 * smoothstep(least * 0.6, -least * 0.6, d) * min(r / least, 1.0));
}
#endif

void main() {
    float px = max(fwidth(strip.x), fwidth(strip.y) * 0.5);
    vec4 color;
    bool painted = false;
#ifdef PAINTED_RAIN
    if (snow < 0.5) { color = rain(fwidth(strip.x)); painted = true; }
#endif
#ifdef PAINTED_SNOW
    if (snow > 0.5) { color = flakes(px); painted = true; }
#endif
    if (painted) {
        if (color.a <= 0.004) discard;
        vec3 light = texture(lightmap, lmcoord).rgb;
        color.rgb *= snow > 0.5 ? min(light * 1.45, vec3(1.0)) : mix(light, vec3(1.0), 0.5);
        color.a *= min(tint.a * 1.3, 1.0) * smoothstep(0.8, 2.4, length(seenPos.xz)); // none right before the eye
    } else {
        color = texture(gtexture, texcoord) * tint;
        if (color.a < 0.1) discard;
        color.rgb *= texture(lightmap, lmcoord).rgb;
    }
    outColor = vec4(gameFog(color.rgb, fogDistance(seenPos), seenPos), color.a);
}
#endif
