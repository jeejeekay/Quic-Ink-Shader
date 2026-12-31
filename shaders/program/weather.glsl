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
flat out mat3 lane;    // where it hangs and how wide the stroke is
flat out vec3 every;
out vec2 fall;         // the same for the snow, in blocks
flat out float swing;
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
    // Every second strip goes, like the black squares of a chess board, and those that stay carry twice as much: what costs
    // is all the empty paper laid over the picture, not what is painted on it
    bool gone = false;
#ifdef PAINTED_RAIN
    gone = snow < 0.5;
#endif
#ifdef PAINTED_SNOW
    gone = gone || snow > 0.5;
#endif
    if (gone && mod(b.x + b.y, 2.0) > 0.5) {
        gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
        return;
    }
    vec3 own = hash3(column + 11.0);
    fall = vec2(own.x < 0.5 ? strip.x : 1.0 - strip.x, world.y + own.y * 8.0 + mod(frameTimeCounter * (0.7 + 0.8 * own.z), 8.0));
    swing = own.y * 40.0 + frameTimeCounter * (0.6 + 0.6 * own.x) - mod(frameTimeCounter * (0.7 + 0.8 * own.z), 8.0) * 0.8;
    for (int i = 0; i < 3; i++) {
        vec3 h = hash3(column + float(i) * 37.0);
#if RAIN_LOOK == 1 // long, hair-thin threads
        float tall = 1.3 + 1.4 * h.z, wide = 0.0030 + 0.0022 * h.y, gap = 1.9 + 2.0 * h.y;
#elif RAIN_LOOK == 2 // short dashes of a small brush
        float tall = 0.30 + 0.30 * h.z, wide = 0.0055 + 0.0035 * h.y, gap = 1.0 + 1.1 * h.y;
#else // a few threads before wide, faint curtains
        float tall = i == 2 ? 7.0 + 5.0 * h.z : 0.9 + 0.9 * h.z, wide = i == 2 ? 0.16 + 0.12 * h.y : 0.0035 + 0.0025 * h.y, gap = i == 2 ? 16.0 : 2.2 + 2.2 * h.y;
#endif
        every[i] = gap / tall;
        lane[i] = vec3(i == 2 && RAIN_LOOK == 3 ? 0.5 : 0.10 + 0.80 * h.x, wide, 0.0);
        lanes[i] = (world.y + mod(frameTimeCounter * (11.0 + 5.0 * h.x) * (i == 2 && RAIN_LOOK == 3 ? 0.35 : 1.0), every[i] * tall)) / tall + h.z * 7.0 * every[i];
    }
#if defined SKY && defined WORLD_OVERWORLD
    paleInk = mix(skyTone(vec3(0.6, 0.12, 0.8), sunAngle, rainStrength), vec3(1.0), 0.60);
    deepInk = mix(skyTone(vec3(0.6, 0.12, 0.8), sunAngle, rainStrength), skyTone(vec3(0.6, 0.8, 0.0), sunAngle, rainStrength), 0.55) * 0.88;
#else
    paleInk = mix(fogColor, vec3(1.0), 0.60);
    deepInk = fogColor * 0.80;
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
flat in float swing;
in vec2 strip;
flat in vec2 column;
flat in float snow;
flat in vec3 paleInk;
flat in vec3 deepInk;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;

#ifdef PAINTED_RAIN
vec4 rain(float px) {
    float sum = 0.0;
    for (int i = 0; i < 3; i++) {
        float side = abs(strip.x - lane[i].x);
        if (side > max(lane[i].y, px * 0.6) + px * 0.5) continue; // most of the strip is empty
        float at = mod(lanes[i], every[i]);
        if (at >= 1.0) continue;
#if RAIN_LOOK == 3
        if (i == 2) { // a curtain: a broad wash, soft all round
            float t = at * (1.0 - at) * 4.0, across = 1.0 - side / lane[i].y;
            sum += 0.11 * t * t * across * across * (3.0 - 2.0 * across);
            continue;
        }
#endif
        float wide = lane[i].y * sqrt(1.0 - at) * smoothstep(0.0, 0.06, at), least = max(wide, px * 0.6);
        sum = max(sum, smoothstep(least + px * 0.5, least - px * 0.5, side) * wide / least * (RAIN_LOOK == 2 ? 0.55 : 0.50));
    }
    // never darker than what a thin wash of the sky's own colour does: a breath of blue against the sky, pale before the land
    return vec4(mix(paleInk, deepInk, smoothstep(-0.10, 0.18, seenPos.y / length(seenPos))), sum);
}
#endif
#ifdef PAINTED_SNOW
uniform sampler2D flakeMap; // r how far to the edge of a flake, g how much paint is in it, b how pale it is
vec4 flakes(float px) {
    vec2 at = vec2(fall.x + 0.055 * sin(fall.y * 0.8 + swing), fall.y / 8.0); // they swing as they sink
    vec3 h = texture(flakeMap, at).rgb;
    float d = (0.5 - h.r) * 0.1; // in blocks, less than 0 inside
    float a = smoothstep(px * 0.6, -px * 0.6, d);
    if (a <= 0.0) return vec4(0.0);
    // thin paint: what is behind shows through the middle, and the pigment gathers at the edge
    float rim = smoothstep(-0.012, 0.0, d);
    return vec4(mix(vec3(0.80, 0.87, 0.98), vec3(1.0), h.b), a * h.g * (0.72 + 0.28 * rim));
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
        color.a *= min(tint.a * 1.3, 1.0) * smoothstep(1.0, 4.0, length(seenPos.xz)); // hardly any right before the eye
    } else {
        color = texture(gtexture, texcoord) * tint;
        if (color.a < 0.1) discard;
        color.rgb *= texture(lightmap, lmcoord).rgb;
    }
    outColor = vec4(gameFog(color.rgb, fogDistance(seenPos), seenPos), color.a);
}
#endif
