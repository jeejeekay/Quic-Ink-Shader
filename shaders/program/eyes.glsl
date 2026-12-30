// Glowing layers of mobs and bosses (RenderType.eyes, entityTranslucentEmissive).
// Oculus uses one program for both. In the game the first is added to the picture and the second
// covers it, so the blending is "ONE ONE_MINUS_SRC_ALPHA" and the colour is prepared to fit.
#include "/lib/common.glsl"

#ifdef VSH
uniform mat4 gbufferModelViewInverse;

out vec2 texcoord;
out vec4 tint;
out vec3 seenPos;
out float viewDist;

void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    gl_Position = ftransform(); // the same sum as the stand-ins use, or layers on a mob flicker
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    tint = gl_Color;
    seenPos = (gbufferModelViewInverse * view).xyz; // whole matrix: the bobbing of a walk is a shift, too
    bendWorld(seenPos, view, gl_Position);
    viewDist = -view.z;
}
#endif

#ifdef FSH
#include "/lib/fog.glsl"
uniform sampler2D gtexture;
uniform vec4 entityColor;
uniform float alphaTestRef; // 0.0001 for eyes, 0.1 for the layers that cover

in vec2 texcoord;
in vec4 tint;
in vec3 seenPos;
in float viewDist;

/* RENDERTARGETS: 0,4,6 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outNote;
layout(location = 2) out vec4 outGlow;

void main() {
    vec4 color = texture(gtexture, texcoord) * tint;
    if (color.a <= alphaTestRef) discard;
    float dist = fogDistance(seenPos);
    float glow = max(color.r, max(color.g, color.b));
    if (alphaTestRef > 0.05) {
        color.rgb = mix(color.rgb, entityColor.rgb, entityColor.a);
        outColor = vec4(gameFog(color.rgb, dist, seenPos) * color.a, color.a);
        glow *= color.a;
    } else {
        color.rgb *= color.a; // light is added, as much as the layer says: pulsing glows (Hullbreaker) fade by alpha alone
        outColor = vec4(color.rgb * gameFogFade(dist), 0.0);
    }
    outGlow = vec4(color.rgb * glow * gameFogFade(dist) * 0.8, alphaTestRef > 0.05 ? color.a : 0.0);
    outNote = vec4(glow, KIND_NONE, viewDist, 0.0);
}
#endif
