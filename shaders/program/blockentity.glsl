// Things in blocks that move or change: chests, signs, and what is in tanks. Drawn the way the game does.
// It is only here so that lava in a tank glows: Oculus' stand-in can't say what is lit from within.
#include "/lib/common.glsl"
#ifdef GLOW_BLOCK_ENTITIES
// (Oculus only offers a switch that a program asks about; the switching is done in shaders.properties)
#endif

#ifdef VSH
in vec3 mc_Entity;
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;

out vec2 texcoord;
out vec2 lmcoord;
out vec4 tint;
out vec3 seenPos;
out float viewDist;

void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    gl_Position = ftransform();
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    tint = gl_Color;
    seenPos = mat3(gbufferModelViewInverse) * view.xyz;
    viewDist = -view.z;
    // Models (chests) are shaded by the game's two lamps. What is built like a block (fluids) has its
    // shade in the colour already; Oculus marks such corners with a block number, -1 for "none"
    if (mc_Entity.x > -0.5) {
#ifdef WORLD_NETHER
        const vec3 lampA = vec3(0.1617, 0.8085, -0.5659), lampB = vec3(-0.1617, -0.8085, 0.5659);
#else
        const vec3 lampA = vec3(0.1617, 0.8085, -0.5659), lampB = vec3(-0.1617, 0.8085, 0.5659);
#endif
        vec3 normal = gl_Normal * mat3(gbufferModelView);
        tint.rgb *= min(1.0, (max(0.0, dot(lampA, normal)) + max(0.0, dot(lampB, normal))) * 0.6 + 0.4);
    }
}
#endif

#ifdef FSH
#include "/lib/fog.glsl"
#include "/lib/glow.glsl"
uniform sampler2D gtexture;
uniform sampler2D lightmap;
uniform vec4 entityColor;

in vec2 texcoord;
in vec2 lmcoord;
in vec4 tint;
in vec3 seenPos;
in float viewDist;

/* RENDERTARGETS: 0,4,6 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outNote;
layout(location = 2) out vec4 outGlow;

void main() {
    vec4 color = texture(gtexture, texcoord) * tint;
    color.rgb = mix(color.rgb, entityColor.rgb, entityColor.a);
    float glow = selfLit(lmcoord.x, color.rgb), dist = fogDistance(seenPos);
    outGlow = vec4(color.rgb * glow * gameFogFade(dist) * color.a, color.a);
    color.rgb *= texture(lightmap, lmcoord).rgb;
    color.rgb = gameFog(color.rgb, dist);
    outColor = color;
    outNote = vec4(glow, KIND_BLOCK, viewDist, dot(color.rgb, vec3(0.33)));
}
#endif
