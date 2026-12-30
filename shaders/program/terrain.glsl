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
#if BLOCK_DEPTH > 0 || BLOCK_CALM > 0
in vec4 mc_midTexCoord;
flat out vec4 sprite; // middle and half the size of the block's picture
#endif
#include "/lib/glow.glsl"
#include "/lib/paper.glsl"
#include "/lib/blocks.glsl"

void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    gl_Position = ftransform(); // the same sum as the stand-ins use, or layers on a mob flicker
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    tint = vec4(gl_Color.rgb * blockLight(gl_Normal, gl_Color.a, lmcoord.y), 1.0); // alpha: the shade (separateAo)
#if BLOCK_DEPTH > 0 || BLOCK_CALM > 0
    sprite = vec4(mc_midTexCoord.xy, abs(texcoord - mc_midTexCoord.xy) * 0.98);
#endif
    seenPos = (gbufferModelViewInverse * view).xyz; // whole matrix: the bobbing of a walk is a shift, too
    blockId = int(mc_Entity.x + 0.5);
    vec3 world = seenPos + cameraPosition; // where on the lava: falls run down
    place = paperAt(world);
    if (blockId == ID_LAVA) place = lavaFlow(place, frameTimeCounter);
    lmcoord.x = withHeld(lmcoord.x, seenPos);
    bendWorld(seenPos, view, gl_Position);
    life = blockId == ID_GLOW ? breath(world, frameTimeCounter) : 1.0;
}
#endif

#ifdef FSH
#include "/lib/fog.glsl"
#include "/lib/glow.glsl"
#include "/lib/paint.glsl"
#include "/lib/palette.glsl"
#include "/lib/lava.glsl"
uniform sampler2D gtexture;
uniform sampler2D lightmap;
#include "/lib/blocks.glsl"
#if BLOCK_DEPTH > 0 || BLOCK_CALM > 0
flat in vec4 sprite;
#endif

in vec2 texcoord;
in vec2 lmcoord;
in vec4 tint;
in vec3 seenPos;
flat in int blockId;
in float life;
in vec2 place;

#ifdef CUTOUT
#define KIND_HERE KIND_THIN
#else
#define KIND_HERE KIND_BLOCK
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
    vec4 color = pic;
#if BLOCK_CALM > 0
    color.rgb = blockCalm(color.rgb, sprite.xy);
#endif
#if BLOCK_DEPTH > 0
    color.rgb *= blockDepth(texcoord, sprite, seenPos, length(seenPos));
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
    outNote = vec4(glow, KIND_HERE, dot(outColor.rgb, vec3(0.33)), 1.0);
    outGlow = vec4(glow > 0.0 ? shine * gameFogFade(dist) : vec3(0.0), 1.0);
}
#endif
