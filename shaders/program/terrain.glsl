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
#include "/lib/glow.glsl"
#include "/lib/paper.glsl"
#include "/lib/blocks.glsl"
#ifndef CUTOUT
#include "/lib/shore.glsl"
#endif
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
#if defined WATER_EDGE && !defined CUTOUT
    land = vec3(0.0);
#endif
    if (blockId >= ID_GLOW) { // what glows, and liquids: they need to know where in the world they are
        vec3 world = seenPos + cameraPosition;
        place = paperAt(world);
        if (blockId == ID_LAVA) place = lavaFlow(place, frameTimeCounter); // falls run down
#if defined WATER_EDGE && !defined CUTOUT
        if (gl_Normal.y > 0.5 && blockId > ID_LIQUIDS && blockId < ID_TANK_PIPE) land = landAt(world.y, 1.0 - gl_Color.a);
#endif
        if (blockId == ID_GLOW) life = breath(world, frameTimeCounter);
    }
    lmcoord.x = withHeld(lmcoord.x, seenPos);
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
#ifndef CUTOUT
#include "/lib/shore.glsl"
#endif

/* RENDERTARGETS: 0,4,6 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outNote;
layout(location = 2) out vec4 outGlow;

void main() {
    vec4 pic = texture(gtexture, texcoord);
#ifdef CUTOUT
    // (Embeddium has no layer for the outer glass of fish tanks and puts it here, where nothing can be see-through:
    // it hid water and fish. Only its brightest edge stays)
    if (pic.a < (blockId >= ID_TANK_PIPE ? 0.5 : 0.1)) discard;
#endif
    vec3 color = pic.rgb * tint;
    float glow = 0.0, inner = 0.0, dist = fogDistance(seenPos);
    vec3 shine = vec3(0.0);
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
#ifdef WATER
        else if (blockId > ID_LIQUIDS && blockId < ID_TANK_PIPE) { // liquids the game draws as solid: oil, fuels, acid
            Liquid l = liquidOf(blockId - ID_LIQUIDS);
            float far_ = length(seenPos);
            vec4 hills = texture(paint, (place + downhill(frameTimeCounter, 0.35)) / 22.0), painted = liquidPaint(l, hills, clamp(far_ * 0.003, 0.010, 0.25), frameTimeCounter);
#if defined WATER_EDGE && !defined CUTOUT
            if (land.x > 0.0 && far_ < 110.0) liquidRim(painted, l, shoreAt() * 0.5, 0.075, hills.w, 0.006 + far_ * 0.0012);
#endif
            color = painted.rgb;
            color *= mix(1.0, max(tint.r, max(tint.g, tint.b)), 0.5);
            glow = l.glow;
            shine = color * glow;
            inner = glow * 1.4; // lit from within
        }
#endif
    }
    color *= max(texture(lightmap, lmcoord).rgb, vec3(inner));
    outColor = vec4(gameFog(color, dist, seenPos), pic.a);
    outNote = vec4(glow, kind, dot(outColor.rgb, vec3(0.33)), 1.0);
    outGlow = vec4(glow > 0.0 ? shine * gameFogFade(dist) : vec3(0.0), 1.0);
}
#endif
