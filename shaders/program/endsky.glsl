// The End: paint in place of the game's noise (lib/deeps.glsl). The game lays six squares round the eye
#include "/lib/common.glsl"

#ifdef VSH
uniform mat4 gbufferModelViewInverse;
out vec3 ray;
void main() {
    gl_Position = ftransform();
    ray = mat3(gbufferModelViewInverse) * (gl_ModelViewMatrix * gl_Vertex).xyz;
}
#endif

#ifdef FSH
#include "/lib/fog.glsl"
in vec3 ray;

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;

void main() {
#ifdef SKY
    outColor = vec4(deeps(normalize(ray)).rgb + grain(gl_FragCoord.xy), 1.0);
#else
    discard; // (the game draws its own then, tools/build.py switches this program off)
#endif
}
#endif
