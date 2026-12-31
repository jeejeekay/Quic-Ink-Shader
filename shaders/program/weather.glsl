// Rain and snow. The game hangs one tall strip of picture over every column of blocks near you, turned toward you. On such
// strips all drops run down the same few lanes, and overhead there is nothing. So the strips are not used as pictures at
// all: each becomes a small cloud of drops or flakes of its own that flies freely. It starts high up at some place over its
// column, at another place every time, falls with the wind and ends at the ground or roof where the strip ended.
//
// Keep it plain: NVIDIA's compiler refuses to write to out[i] with a counted i ("lvalue in assignment too complex"), and
// then the game writes an error into its log many times a second. So no arrays, no matrices and no loops for what goes out.
#include "/lib/common.glsl"
#include "/lib/weather.glsl"
#if defined RAIN_DROPS || defined SNOW_FLAKES
#define FREE
#endif

#ifdef VSH
#include "/lib/palette.glsl"
uniform mat4 gbufferModelViewInverse;
out vec2 texcoord;
out vec2 lmcoord;
out vec4 tint;
out vec3 seenPos;
flat out float kind; // 0 the game's own picture, 1 rain, 2 snow
out vec2 spot;       // place on the little cloud, in blocks from its middle
out vec2 ground;     // x / y: how high the ground is, seen from the eye. Only the lower corners know it
flat out vec4 acrossA; // eight drops: where across, where along, how long
flat out vec4 acrossB;
flat out vec4 alongA;
flat out vec4 alongB;
flat out vec4 tallA;
flat out vec4 tallB;
flat out vec4 seed;
flat out vec3 paint0; // three colours of the sky as it is now
flat out vec3 paint1;
flat out vec3 paint2;

vec4 hash4(float a, float b) {
    vec4 p = fract(vec4(a, b, a, b) * vec4(0.1031, 0.1030, 0.0973, 0.1099) + a * 0.0137);
    p += dot(p, p.wzxy + 33.33);
    return fract((p.xxyz + p.yzzw) * p.zywx);
}

void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    gl_Position = ftransform();
    texcoord = gl_MultiTexCoord0.xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    tint = gl_Color;
    seenPos = (gbufferModelViewInverse * view).xyz;
    kind = 0.0;
    spot = vec2(0.0);
    ground = vec2(0.0);
    acrossA = acrossB = alongA = alongB = tallA = tallB = seed = vec4(0.0);
    paint0 = paint1 = paint2 = vec3(1.0);
#ifdef FREE
    // the picture of the rain runs exactly from side to side, that of the snow is shifted by any amount
    bool snow = abs(texcoord.x - floor(texcoord.x + 0.5)) >= 0.00002;
#ifndef RAIN_DROPS
    if (!snow) return;
#endif
#ifndef SNOW_FLAKES
    if (snow) return;
#endif
    int corner = gl_VertexID & 3;
    float side = corner == 1 || corner == 2 ? -1.0 : 1.0, top = corner < 2 ? 1.0 : 0.0;
    vec3 world = seenPos + cameraPosition;
    // back from the corner to the block: the strip lies across the line from your block to that one
    vec2 here = floor(cameraPosition.xz), b = floor(world.xz);
    for (int i = 0; i < 4; i++) {
        vec2 k = b - here;
        b = floor(world.xz - side * 0.5 * vec2(k.y, -k.x) / max(length(k), 0.5) + 0.001 * side);
    }
    ground = vec2(seenPos.y, 1.0) * (1.0 - top);
    vec2 id = mod(b, 512.0);
    vec4 own = hash4(id.x + 3.0, id.y + 7.0);

    // where on its way down it is, and the how manieth time: a new place and new drops every time
    float gust = 0.5 + 0.5 * sin(frameTimeCounter * 0.37) * sin(frameTimeCounter * 0.23 + 1.0);
    float speed = snow ? 1.0 + 0.7 * own.x : (10.5 + 4.0 * own.x) * (1.0 + 0.25 * thunderStrength);
    const float way = 23.0; // from 11.5 above the eye to 11.5 below it
    // (it falls through the world, not along with you: so the height goes by the world, too)
    float fallen = (frameTimeCounter * speed + cameraPosition.y) / way + own.y * 17.0, turn = floor(fallen), t = fallen - turn;
    vec4 h = hash4(id.x + mod(turn, 251.0) * 1.7, id.y + own.z * 91.0), g = hash4(id.y + mod(turn, 241.0) * 2.3 + 40.0, id.x + own.w * 77.0);
    seed = vec4(h.x, h.y, g.x, g.y);
    vec3 mid = vec3(b.x + h.x, 0.0, b.y + h.y);
    mid.xz -= cameraPosition.xz;
    mid.y = (0.5 - t) * way;

    vec2 wind = vec2(0.87, 0.49);
    vec3 ahead, up, right;
    vec2 half_;
    if (snow) {
        // wide, slow swings, no two alike
        float time = frameTimeCounter;
        mid.xz += wind * (0.35 * gust) * (mid.y + 4.0) * -0.25 + 0.55 * vec2(sin(time * (0.35 + 0.3 * g.x) + g.y * 6.3), cos(time * (0.30 + 0.3 * g.z) + g.w * 6.3));
        ahead = normalize(mid + vec3(0.0001, 0.0, 0.0));
        right = normalize(vec3(-ahead.z, 0.0, ahead.x) + vec3(0.0001, 0.0, 0.0));
        up = cross(right, ahead);
        half_ = vec2(0.78);
        kind = 2.0;
    } else {
        vec3 v = normalize(vec3(wind.x, 0.0, wind.y) * (0.10 + 0.10 * gust + 0.22 * thunderStrength) + vec3(0.0, -1.0, 0.0));
        mid.xz -= wind * (0.10 + 0.10 * gust + 0.22 * thunderStrength) * mid.y; // at the eye it falls where it belongs
        ahead = normalize(mid + vec3(0.0001, 0.0, 0.0));
        // strokes along the fall. Overhead one would look at them from the end and see nothing: there they turn toward you,
        // short ones that run out from the point where the rain comes from
        float c = dot(ahead, v), over = smoothstep(0.55, 0.95, abs(c));
        vec3 aside = normalize(v - ahead * c + vec3(0.0001, 0.0, 0.0002));
        up = -normalize(mix(v, aside, over));
        right = normalize(cross(up, ahead) + vec3(0.00001, 0.0, 0.0));
        half_ = vec2(0.85, 1.25);
        kind = 1.0;
        acrossA = (hash4(h.x * 311.0 + 1.0, h.y * 173.0) - 0.5) * 1.62;
        acrossB = (hash4(h.z * 253.0 + 2.0, h.w * 197.0) - 0.5) * 1.62;
        alongA = hash4(g.x * 277.0 + 3.0, g.y * 149.0);
        alongB = hash4(g.z * 239.0 + 4.0, g.w * 181.0);
        tallA = (0.34 + 0.50 * fract(alongA * 7.31)) * (1.0 - 0.60 * over);
        tallB = (0.34 + 0.50 * fract(alongB * 7.31)) * (1.0 - 0.60 * over);
        alongA = -1.22 + alongA * (2.40 - tallA); // of the foot
        alongB = -1.22 + alongB * (2.40 - tallB);
    }
    spot = vec2(-side, top * 2.0 - 1.0) * half_;
    seenPos = mid + right * spot.x + up * spot.y;
    gl_Position = gbufferProjection * (gbufferModelView * vec4(seenPos, 1.0));

    // the sky's own colours, never darker than it is
#if defined SKY && defined WORLD_OVERWORLD
    vec3 low = skyTone(vec3(0.6, 0.12, 0.8), sunAngle, rainStrength);
#else
    vec3 low = fogColor;
#endif
    float bright = max(dot(low, vec3(0.33)), 0.42); // (by night they catch some light, or they would be black)
    paint0 = mix(low / max(dot(low, vec3(0.33)), 0.05) * bright, vec3(1.0), 0.55);
    paint1 = vec3(0.66, 0.86, 1.16) * bright; // clear blue
    paint2 = vec3(0.85, 0.82, 1.17) * bright; // violet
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
flat in float kind;
in vec2 spot;
in vec2 ground;
flat in vec4 acrossA;
flat in vec4 acrossB;
flat in vec4 alongA;
flat in vec4 alongB;
flat in vec4 tallA;
flat in vec4 tallB;
flat in vec4 seed;
flat in vec3 paint0;
flat in vec3 paint1;
flat in vec3 paint2;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;

#ifdef RAIN_DROPS
// four drops at once: bright and round at the foot, thinner and fainter up the tail
vec4 four(vec4 across, vec4 along, vec4 tall, float px) {
    vec4 at = (vec4(spot.y) - along) / tall; // 0 at the foot, 1 at the end of the tail
    vec4 inside = step(vec4(0.0), at) * step(at, vec4(1.0));
    vec4 wide = 0.0135 * (1.0 - 0.85 * at) * smoothstep(vec4(0.0), vec4(0.04), at), least = max(wide, vec4(px * 0.55));
    vec4 line = clamp((least - abs(vec4(spot.x) - across)) / px + 0.5, 0.0, 1.0) * (wide / least);
    return line * inside * (1.0 - at) * (1.0 - 0.35 * at);
}
#endif

#ifdef SNOW_FLAKES
uniform sampler2D flakeMap; // sixteen flakes. r how far to the edge, 0.5 on it; g the wash inside
vec4 flakes(float px) {
    // nine squares, a flake in most of them: so every pixel asks for one only
    vec2 square = clamp(floor(spot / 0.52 + 1.5), 0.0, 2.0);
    float n = square.x + square.y * 3.0;
    vec4 h = fract(seed.xyzw * vec4(7.13, 11.71, 5.37, 9.19) + n * vec4(0.618, 0.382, 0.271, 0.553)), k = fract(seed.wzyx * 13.7 + n * vec4(0.447, 0.171, 0.733, 0.319));
    if (k.w > 0.78) return vec4(0.0);
    float time = frameTimeCounter, size = 0.042 + 0.050 * h.x * h.x;
    vec2 q = spot - (square - 1.0) * 0.52;
    q -= (h.yz - 0.5) * 0.18 + 0.055 * vec2(sin(time * (0.9 + k.x) + k.y * 6.3), cos(time * (0.7 + k.z) + k.w * 6.3));
    if (max(abs(q.x), abs(q.y)) > size * 1.25) return vec4(0.0);
    // it spins slowly and tumbles: seen from the side it is narrow
    float a = k.x * 6.3 + time * (k.y - 0.5) * 1.6, c = cos(a), s = sin(a), flip = 0.55 + 0.45 * abs(sin(time * (0.5 + 0.8 * k.z) + k.w * 6.3));
    q = vec2(q.x * c - q.y * s, (q.x * s + q.y * c) / flip) / size;
    if (max(abs(q.x), abs(q.y)) >= 1.24) return vec4(0.0);
    float pick = floor(h.w * 15.99), col = mod(pick, 4.0), row = floor(pick * 0.25);
    vec3 map = texture(flakeMap, (vec2(col, row) + 0.5 + q * 0.4) * 0.25).rgb;
    float d = (0.5 - map.r) * 0.8 * size, soft = px * 0.75; // in blocks, less than 0 inside
    float body = clamp(0.5 - d / soft, 0.0, 1.0), rim = clamp(1.0 - abs(d + 0.0015) / (0.0035 + soft), 0.0, 1.0);
    vec3 tone = k.z < 0.55 ? paint0 : k.z < 0.80 ? paint1 : paint2;
    // white paint with a breath of the sky in it, and pigment gathered at its edge: so it shows before a white sky, too
    vec3 color = mix(vec3(1.0), tone, 0.18 + 0.45 * map.g);
    color = mix(color, mix(paint1, paint2, k.x) * 0.92, rim * 0.55);
    return vec4(color, max(body * 0.94, rim * 0.35) * min(size * 1.6 / px, 1.0));
}
#endif

void main() {
    vec4 color = vec4(0.0);
    if (kind < 0.5) { // as the game has it
        color = texture(gtexture, texcoord) * tint;
        if (color.a < 0.1) discard;
        color.rgb *= texture(lightmap, lmcoord).rgb;
    } else {
        if (seenPos.y * ground.y < ground.x) discard; // under the ground or the roof
        float px = max(max(length(dFdx(spot)), length(dFdy(spot))), 0.0004), far_ = length(seenPos);
#ifdef RAIN_DROPS
        if (kind < 1.5) {
            float wide = max(length(vec2(dFdx(spot.x), dFdy(spot.x))), 0.0004);
            vec4 a = four(acrossA, alongA, tallA, wide), b = four(acrossB, alongB, tallB, wide);
            float pale = dot(a.xy, vec2(1.0)) + b.x, blue = a.z + b.y + b.z, violet = a.w + b.w, all_ = pale + blue + violet;
            if (all_ < 0.01) discard;
            color = vec4((paint0 * pale + paint1 * blue + paint2 * violet) / all_, min(all_, 1.0) * 0.74);
        }
#endif
#ifdef SNOW_FLAKES
        if (kind > 1.5) {
            color = flakes(px);
            if (color.a < 0.01) discard;
            color.rgb *= min(texture(lightmap, lmcoord).rgb * 1.45, vec3(1.0));
        }
#endif
        color.a *= min(tint.a * 1.6, 1.0) * smoothstep(0.35, 1.3, far_);
    }
    outColor = vec4(gameFog(color.rgb, fogDistance(seenPos), seenPos), color.a);
}
#endif
