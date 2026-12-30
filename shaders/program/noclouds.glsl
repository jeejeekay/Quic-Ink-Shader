// The game's own clouds: gone, ours are painted into the sky (lib/clouds.glsl).
#include "/lib/common.glsl"
#ifdef CLOUDS
// (Oculus only offers a switch that a program asks about; the switching is done in shaders.properties)
#endif
#ifdef VSH
void main() { gl_Position = vec4(2.0, 2.0, 2.0, 1.0); }
#endif
#ifdef FSH
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;
void main() { discard; }
#endif
