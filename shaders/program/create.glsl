// Create's moving parts, through Colorwheel.
#define PLAIN_FOG
#include "/lib/common.glsl"

#ifdef VSH
out vec2 texcoord;
out vec3 seenPos;
uniform mat4 gbufferModelViewInverse;

void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    gl_Position = ftransform();
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    seenPos = (gbufferModelViewInverse * view).xyz; // whole matrix: the bobbing of a walk is a shift, too
    bendWorld(seenPos, view, gl_Position);
}
#endif

#ifdef FSH
#include "/lib/fog.glsl"
#include "/lib/glow.glsl"
#include "/lib/held.glsl"
uniform sampler2D gtexture;
uniform sampler2D lightmap;

in vec2 texcoord;
in vec3 seenPos;

/* RENDERTARGETS: 0,4,6 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outNote;
layout(location = 2) out vec4 outGlow;

void main() {
    vec4 color;
    vec2 light;
    float ao;
    vec4 overlay;
    clrwl_computeFragment(texture(gtexture, texcoord), color, light, ao, overlay);
    color.rgb = mix(color.rgb, overlay.rgb, overlay.a);
    float glow = selfLit(light.x, color.rgb), dist = fogDistance(seenPos);
    outGlow = vec4(color.rgb * glow * gameFogFade(dist), color.a);
    color.rgb *= texture(lightmap, vec2(withHeld(light.x, seenPos), light.y)).rgb;
    color.rgb = gameFog(color.rgb, dist, seenPos);
    outColor = color;
    outNote = vec4(glow, gameFogFade(dist) < 0.25 ? KIND_THIN : KIND_CREATE, dot(color.rgb, vec3(0.33)), 1.0);
}
#endif
