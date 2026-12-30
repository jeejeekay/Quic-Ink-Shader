// Halo, step 2 of 2, at an eighth of the size: spreads the light, near and far, from ever smaller
// copies of step 1. One pass does it all.
#include "/lib/common.glsl"

#ifdef VSH
out vec2 uv;
void main() {
    gl_Position = ftransform();
    uv = gl_MultiTexCoord0.xy;
}
#endif

#ifdef FSH
const bool colortex7MipmapEnabled = true;
uniform sampler2D colortex7;
in vec2 uv;

/* RENDERTARGETS: 8 */
layout(location = 0) out vec4 outHalo;

vec3 ring(float level, float reach) {
    vec2 d = reach / vec2(textureSize(colortex7, int(level)));
    vec3 c = textureLod(colortex7, uv, level).rgb * 2.0;
    c += textureLod(colortex7, uv + d * vec2(1.0, 0.4), level).rgb + textureLod(colortex7, uv + d * vec2(-0.4, 1.0), level).rgb;
    c += textureLod(colortex7, uv + d * vec2(-1.0, -0.4), level).rgb + textureLod(colortex7, uv + d * vec2(0.4, -1.0), level).rgb;
    return c / 6.0;
}

void main() {
    const float wide = float(GLOW_WIDTH) * 0.01;
    outHalo = vec4(ring(1.0, 1.0) * 0.26 + ring(2.0, 1.2) * 0.36 + (ring(3.0, 1.2) * 0.60 + ring(4.0, 1.2) * 0.85 + ring(5.0, 1.2) * 0.90) * wide, 1.0);
}
#endif
