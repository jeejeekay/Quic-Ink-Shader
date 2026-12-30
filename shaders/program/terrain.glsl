// Solid blocks: the game's own pictures in better light (lib/blocks.glsl).
#include "/lib/common.glsl"

#ifdef VSH
#include "/lib/held.glsl"
in vec3 mc_Entity;
uniform mat4 gbufferModelViewInverse;

out vec2 texcoord;
out vec2 lmcoord;
out vec4 tint;
out vec3 seenPos;
flat out int blockId;
out float life;
out vec2 place;
in vec4 mc_midTexCoord;
#if BLOCK_DEPTH > 0 || BLOCK_SOFT > 0
in vec4 at_tangent;
flat out vec4 sprite; // middle and half the size of the block's picture
flat out vec2 slope;
#endif
flat out float kind;
#include "/lib/glow.glsl"
#include "/lib/paper.glsl"
#include "/lib/blocks.glsl"

void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    gl_Position = ftransform(); // the same sum as the stand-ins use, or layers on a mob flicker
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    tint = vec4(gl_Color.rgb * blockLight(gl_Normal, gl_Color.a, lmcoord.y), 1.0); // alpha: the shade (separateAo)
#if BLOCK_DEPTH > 0 || BLOCK_SOFT > 0
    sprite = vec4(mc_midTexCoord.xy, abs(texcoord - mc_midTexCoord.xy) * 0.98);
    slope = blockSlope(gl_Normal, at_tangent);
#endif
    seenPos = (gbufferModelViewInverse * view).xyz; // whole matrix: the bobbing of a walk is a shift, too
    blockId = int(mc_Entity.x + 0.5);
    vec3 world = seenPos + cameraPosition; // where on the lava: falls run down
    place = paperAt(world);
    if (blockId == ID_LAVA) place = lavaFlow(place, frameTimeCounter);
    lmcoord.x = withHeld(lmcoord.x, seenPos);
    bendWorld(seenPos, view, gl_Position);
    kind = KIND_BLOCK;
#ifdef CUTOUT
    // no ink on leaves and plants. Grass blocks come this way too, though they are whole; others show it in the
    // smallest copy of their picture (asked only as far as the ink goes)
    if (blockId != ID_GRASS && (-view.z > 80.0 || textureLod(gtexture, mc_midTexCoord.xy, 4.0).a < 0.95)) kind = KIND_THIN;
#endif
    life = blockId == ID_GLOW ? breath(world, frameTimeCounter) : 1.0;
}
#endif

#ifdef FSH
#include "/lib/fog.glsl"
#include "/lib/glow.glsl"
#include "/lib/paint.glsl"
#include "/lib/palette.glsl"
#include "/lib/lava.glsl"
uniform sampler2D lightmap;
#include "/lib/blocks.glsl"
#if BLOCK_DEPTH > 0 || BLOCK_SOFT > 0
flat in vec4 sprite;
flat in vec2 slope;
#endif
flat in float kind;

in vec2 texcoord;
in vec2 lmcoord;
in vec4 tint;
in vec3 seenPos;
flat in int blockId;
in float life;
in vec2 place;

/* RENDERTARGETS: 0,4,6 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outNote;
layout(location = 2) out vec4 outGlow;

void main() {
#ifdef CUTOUT
    vec4 pic = texture(gtexture, texcoord);
    if (pic.a < 0.1) discard;
#else
    vec4 pic = texture(gtexture, texcoord, float(BLOCK_SOFT) * 0.016); // far off: a smaller copy, softer for nothing
#endif
    vec4 color = pic;
#if BLOCK_DEPTH > 0 || BLOCK_SOFT > 0
    color.rgb = blockSoft(color.rgb, texcoord, sprite, slope, length(seenPos));
#endif
    color *= tint * vec4(texture(lightmap, lmcoord).rgb, 1.0);
    float dist = fogDistance(seenPos);
    float glow = 0.0;
    vec3 shine = vec3(0.0);
    if (blockId == ID_GLOW) {
        glow = glowOf(pic.rgb);
        shine = pic.rgb * tint.rgb * glow * life;
    }
#ifdef LAVA
    else if (blockId == ID_LAVA) {
        color.rgb = liveLava(pic.rgb, place, length(seenPos), shine);
        glow = 1.0;
    }
#else
    else if (blockId == ID_LAVA) {
        glow = 1.0;
        shine = pic.rgb * vec3(1.0, 0.80, 0.55) * 0.8;
    }
#endif
    outColor = vec4(gameFog(color.rgb, dist, seenPos), color.a);
    outNote = vec4(glow, kind, dot(outColor.rgb, vec3(0.33)), 1.0);
    outGlow = vec4(glow > 0.0 ? shine * gameFogFade(dist) : vec3(0.0), 1.0);
}
#endif
