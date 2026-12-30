// Solid blocks, drawn the way the game does.
#include "/lib/common.glsl"

#ifdef VSH
in vec3 mc_Entity;
uniform mat4 gbufferModelViewInverse;

out vec2 texcoord;
out vec2 lmcoord;
out vec4 tint;
out vec3 seenPos;
out float viewDist;
flat out int blockId;

void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    gl_Position = ftransform(); // the same sum as the stand-ins use, or layers on a mob flicker
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    tint = gl_Color;
    seenPos = mat3(gbufferModelViewInverse) * view.xyz;
    viewDist = -view.z;
    blockId = int(mc_Entity.x + 0.5);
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
in float viewDist;
flat in int blockId;

/* RENDERTARGETS: 0,4 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outNote;

void main() {
    vec4 tex = texture(gtexture, texcoord);
#ifdef CUTOUT
    if (tex.a < 0.1) discard;
#endif
    vec4 color = tex * tint * vec4(texture(lightmap, lmcoord).rgb, 1.0);
    color.rgb = gameFog(color.rgb, fogDistance(seenPos));
    outColor = color;
    float bright = max(tex.r, max(tex.g, tex.b));
    float glow = blockId == ID_GLOW ? smoothstep(0.35, 0.85, bright) : 0.0;
    outNote = vec4(glow, KIND_BLOCK, viewDist, dot(outColor.rgb, vec3(0.33)));
}
#endif
