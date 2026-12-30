// Create's moving parts, through Colorwheel.
#include "/lib/common.glsl"

#ifdef VSH
out vec2 texcoord;
out vec3 seenPos;
out float viewDist;
uniform mat4 gbufferModelViewInverse;

void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    gl_Position = ftransform();
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    seenPos = mat3(gbufferModelViewInverse) * view.xyz;
    viewDist = -view.z;
}
#endif

#ifdef FSH
#include "/lib/fog.glsl"
uniform sampler2D gtexture;
uniform sampler2D lightmap;

in vec2 texcoord;
in vec3 seenPos;
in float viewDist;

/* RENDERTARGETS: 0,4 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outNote;

void main() {
    vec4 color;
    vec2 light;
    float ao;
    vec4 overlay;
    clrwl_computeFragment(texture(gtexture, texcoord), color, light, ao, overlay);
    color.rgb = mix(color.rgb, overlay.rgb, overlay.a);
    color.rgb *= texture(lightmap, light).rgb;
    color.rgb = gameFog(color.rgb, fogDistance(seenPos));
    outColor = color;
    outNote = vec4(0.0, KIND_CREATE, viewDist, dot(color.rgb, vec3(0.33)));
}
#endif
