// Solid blocks: the game's own pictures in better light (lib/blocks.glsl).
#include "/lib/common.glsl"

#ifdef VSH
#include "/lib/held.glsl"
in vec3 mc_Entity;
uniform mat4 gbufferModelViewInverse;

out vec2 texcoord;
out vec2 lmcoord;
out vec3 tint;
out vec3 seenPos;
flat out int blockId;
flat out float kind;
out float life;
out vec2 place;
#if defined WET_GROUND || (defined FROST && defined CUTOUT)
#define WEATHERED
out vec3 weathered; // wet (up to 0.5 on sides, 1 on top), white, and the shade without the block's own tint
#endif
#include "/lib/glow.glsl"
#include "/lib/paper.glsl"
#include "/lib/blocks.glsl"
#include "/lib/weather.glsl"
#ifdef CUTOUT
in vec4 mc_midTexCoord;
uniform sampler2D gtexture;
#endif

void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    gl_Position = ftransform(); // the same sum as the stand-ins use, or layers on a mob flicker
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    tint = gl_Color.rgb * blockLight(gl_Normal, gl_Color.a, lmcoord.y); // alpha: the shade (separateAo)
    seenPos = (gbufferModelViewInverse * view).xyz; // whole matrix: the bobbing of a walk is a shift, too
    blockId = int(mc_Entity.x + 0.5);
    place = vec2(0.0);
    life = 1.0;
    if (blockId >= ID_GLOW) { // what glows, and liquids: they need to know where in the world they are
        vec3 world = seenPos + cameraPosition;
        place = paperAt(world);
        if (blockId == ID_LAVA) place = lavaFlow(place, frameTimeCounter); // falls run down
        if (blockId == ID_GLOW) life = breath(world, frameTimeCounter);
    }
    lmcoord.x = withHeld(lmcoord.x, seenPos);
#ifdef WEATHERED
    float open = smoothstep(0.92, 0.96, lmcoord.y) * (blockId >= ID_GLOW && blockId != ID_GRASS ? 0.0 : 1.0), roof = step(0.9, gl_Normal.y);
    weathered = vec3(dampGround * open * (0.5 + 0.5 * roof), frosted * open * roof, 0.0);
    if (weathered.y > 0.0) weathered.z = dot(blockLight(gl_Normal, gl_Color.a, lmcoord.y), vec3(0.33));
#endif
    kind = KIND_BLOCK;
#ifdef CUTOUT
    // no ink on leaves and plants. Grass blocks come this way too, though they are whole; others show it in the
    // smallest copy of their picture (asked only as far as the ink goes)
    if (blockId != ID_GRASS && (view.z < -80.0 || textureLod(gtexture, mc_midTexCoord.xy, 4.0).a < 0.95)) kind = KIND_THIN;
#endif
    bendWorld(seenPos, view, gl_Position);
}
#endif

#ifdef FSH
#include "/lib/fog.glsl"
#include "/lib/glow.glsl"
#include "/lib/liquid.glsl"
#include "/lib/palette.glsl"
#include "/lib/lava.glsl"
uniform sampler2D gtexture;
uniform sampler2D lightmap;
uniform mat4 gbufferModelViewInverse;

in vec2 texcoord;
in vec2 lmcoord;
in vec3 tint;
in vec3 seenPos;
flat in int blockId;
flat in float kind;
in float life;
in vec2 place;
#if defined WET_GROUND || (defined FROST && defined CUTOUT)
#define WEATHERED
in vec3 weathered;
#endif
#if defined WET_GROUND && defined PAINTED_SKY
uniform vec3 seaSky0; // the sky's colours from the horizon up, once per frame
uniform vec3 seaSky1;
uniform vec3 seaSky2;
uniform vec3 seaSky3;
#endif

/* RENDERTARGETS: 0,4,6 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outNote;
layout(location = 2) out vec4 outGlow;

void main() {
    vec4 pic = texture(gtexture, texcoord);
#ifdef CUTOUT
    if (pic.a < 0.1) discard;
#endif
    vec3 color = pic.rgb * tint;
    float glow = 0.0, inner = 0.0, dist = fogDistance(seenPos);
    vec3 shine = vec3(0.0);
#ifdef WEATHERED
    float gloss = 0.0;
#ifdef WET_GROUND
    if (weathered.x > 0.02) { // like wet paper: darker and richer, and pools on flat ground
        color *= 1.0 - 0.60 * min(weathered.x * 1.4, 1.0) * (1.0 - color);
        if (weathered.x > 0.5 * dampGround + 0.01) {
            float hills = texture(paint, (seenPos.xz + cameraPosition.xz) / 24.0).x, cut = 0.80 - 0.32 * dampGround;
            gloss = weathered.x * (0.22 + 0.78 * smoothstep(cut - 0.012, cut + 0.012, hills));
        }
    }
#endif
#if defined FROST && defined CUTOUT
    if (weathered.y > 0.02) { // it settles in patches that grow together
        vec2 at = seenPos.xz + cameraPosition.xz;
        float hills = texture(paint, at / 11.0).y * 0.7 + texture(paint, at / 2.7).z * 0.3, cut = 0.86 - 0.62 * weathered.y;
        color = mix(color, min(vec3(1.10, 1.16, 1.24) * weathered.z, vec3(1.0)), smoothstep(cut - 0.02, cut + 0.02, hills) * 0.80);
    }
#endif
#endif
    if (blockId >= ID_GLOW) {
        if (blockId == ID_GLOW) {
            glow = glowOf(pic.rgb);
            shine = color * glow * life;
        }
#ifdef LAVA
        else if (blockId == ID_LAVA) {
            color = liveLava(pic.rgb, place, length(seenPos), shine);
            glow = 1.0;
        }
#else
        else if (blockId == ID_LAVA) {
            glow = 1.0;
            shine = pic.rgb * vec3(1.0, 0.80, 0.55) * 0.8;
        }
#endif
#ifdef LIVING_LIQUIDS
        else if (blockId > ID_LIQUIDS && blockId < ID_TANK_PIPE) { // liquids the game draws as solid: oil, fuels, acid
            Liquid l = liquidOf(blockId - ID_LIQUIDS);
            float far_ = length(seenPos);
            vec4 hills = texture(paint, (place + downhill(frameTimeCounter, 0.35)) / 22.0);
            color = liquidPaint(l, hills, clamp(far_ * 0.003, 0.010, 0.25), frameTimeCounter).rgb * mix(1.0, max(tint.r, max(tint.g, tint.b)), 0.5);
            glow = l.glow;
            shine = color * glow;
            inner = glow * 1.4; // lit from within
        }
#else
        else if (blockId == ID_LIQUIDS + LIQUID_ACID) { // the game's own acid, with a soft glow
            glow = ACID_GLOW;
            shine = color * glow;
        }
#endif
    }
    color *= max(texture(lightmap, lmcoord).rgb, vec3(inner));
#if defined WET_GROUND
    if (gloss > 0.0) { // the sky in it, the more the flatter you look
        vec3 dir = normalize(seenPos);
        float flat_ = 1.0 + min(dir.y, 0.0);
#ifdef PAINTED_SKY
        vec3 mirrored = ramp4(seaSky0, seaSky1, seaSky2, seaSky3, sqrt(abs(dir.y)) * 0.95);
#else
        vec3 mirrored = fogColor;
#endif
        color = mix(color, mirrored, gloss * (0.12 + 0.68 * flat_ * flat_));
    }
#endif
    outColor = vec4(gameFog(color, dist, seenPos), pic.a);
    // no ink on what the fog hides (lava, sandstorms): the last pass doesn't know the fog any more
    float clear_ = gameFogFade(dist);
    outNote = vec4(glow, clear_ < 0.25 ? KIND_THIN : kind, dot(outColor.rgb, vec3(0.33)), 1.0);
    outGlow = vec4(glow > 0.0 ? shine * clear_ : vec3(0.0), 1.0);
}
#endif
