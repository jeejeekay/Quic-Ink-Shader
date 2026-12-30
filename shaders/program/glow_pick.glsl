// Halo, step 1 of 2, at a quarter of the size: collects the light of what glows and is in sight.
#include "/lib/common.glsl"

#ifdef VSH
out vec2 uv;
void main() {
    gl_Position = ftransform();
    uv = gl_MultiTexCoord0.xy;
}
#endif

#ifdef FSH
uniform sampler2D colortex4;
uniform sampler2D colortex6;
uniform sampler2D depthtex1;
uniform mat4 gbufferProjectionInverse;
uniform float viewWidth;
uniform float viewHeight;
uniform int isEyeInWater;
in vec2 uv;

/* RENDERTARGETS: 7 */
layout(location = 0) out vec4 outLight;

// four pixels at once: their light, if the thing in sight there is what wrote the note
vec3 lightAt(vec2 at, vec2 pixel) {
    vec3 light = texture(colortex6, at).rgb;
    if (max(light.r, max(light.g, light.b)) < 0.004) return vec3(0.0); // almost all of the picture
    vec2 spot = at + pixel * 0.5;
    vec4 p = gbufferProjectionInverse * vec4(vec3(spot, texture(depthtex1, spot).r) * 2.0 - 1.0, 1.0);
    float dist = -p.z / p.w;
    if (!sameSpot(texture(colortex4, spot).b, dist)) return vec3(0.0); // a mob stands in front
#ifdef WATER
    if (isEyeInWater == 1) light *= 1.0 - smoothstep(float(DIVE_SIGHT) * 0.32, float(DIVE_SIGHT), dist);
#endif
    return light;
}

void main() {
    vec2 pixel = 1.0 / vec2(viewWidth, viewHeight);
    outLight = vec4(0.25 * (lightAt(uv + pixel * vec2(-1.0, -1.0), pixel) + lightAt(uv + pixel * vec2(1.0, -1.0), pixel)
        + lightAt(uv + pixel * vec2(-1.0, 1.0), pixel) + lightAt(uv + pixel, pixel)), 1.0);
}
#endif
