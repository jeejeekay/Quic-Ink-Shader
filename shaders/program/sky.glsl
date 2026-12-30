// The painted sky. The game draws a disc overhead first; it is stretched over the whole view here, so
// everything the game and other mods draw later still lands on top of it.
#include "/lib/common.glsl"
#include "/lib/palette.glsl"

#ifdef VSH
uniform int renderStage;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjectionInverse;
out vec3 ray;
out vec4 tint;
out vec3 star;
uniform float sunAngle;
// the same for the whole sky, so worked out per corner and not per pixel
flat out vec3 c0;
flat out vec3 c1;
flat out vec3 c2;
flat out vec3 c3;
flat out vec3 accentA;
flat out vec3 accentB;
flat out vec3 sun;
flat out vec4 t;
void main() {
    t = timeOfDay(sunAngle);
    sun = sunAt(sunAngle);
    skyColors(t, c0, c1, c2, c3);
    skyAccents(t, accentA, accentB);
    tint = gl_Color;
    ray = star = vec3(0.0);
    if (renderStage == MC_RENDER_STAGE_SKY) {
        vec2 at = gl_Vertex.xz / 512.0 * 3.0; // an eight-sided disc, three times as wide as the screen
        gl_Position = vec4(at, 0.99999, 1.0);
        ray = mat3(gbufferModelViewInverse) * vec3(at.x * gbufferProjectionInverse[0][0], at.y * gbufferProjectionInverse[1][1], -1.0);
    } else {
        gl_Position = ftransform();
        star = floor(gl_Vertex.xyz * 0.5); // about the same for all corners of a star
        ray = mat3(gbufferModelViewInverse) * (gl_ModelViewMatrix * gl_Vertex).xyz;
    }
}
#endif

#ifdef FSH
#include "/lib/paint.glsl"
uniform int renderStage;
uniform float sunAngle;
uniform float rainStrength;
uniform float blindness;
uniform float darknessFactor;
uniform float frameTimeCounter;
uniform vec3 cameraPosition;
flat in vec3 c0;
flat in vec3 c1;
flat in vec3 c2;
flat in vec3 c3;
flat in vec3 accentA;
flat in vec3 accentB;
flat in vec3 sun;
flat in vec4 t;
#ifdef CLOUDS
#include "/lib/clouds.glsl"
#endif
in vec3 ray;
in vec4 tint;
in vec3 star;

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;

vec3 paintedSky(vec3 dir) {
    if (dir.y < 0.0) return skyTone(dir, sunAngle, rainStrength);
#ifdef CLOUDS
    const float wet = float(SKY_WASH) * 0.006; // calmer behind clouds
#else
    const float wet = float(SKY_WASH) * 0.01;
#endif
    float time = frameTimeCounter;
    float low = t.y + t.z;

    // strokes lie on a dome that is flat overhead and runs out long and thin to the horizon
    vec2 at = dir.xz / (max(dir.y, 0.0) + 0.30) * 9.0;
    Strokes big = strokesAt(at + time * vec2(0.022, 0.013), 34.0, 0.02, time * 0.25, vec4(0.0, 2.0, 4.0, 1.0));
    Strokes small = strokesAt(at.yx * vec2(1.0, -1.0) + time * vec2(-0.015, 0.024), 15.0, 0.02, time * 0.3, vec4(3.0, 0.5, 5.0, 2.0));

    float edge, haze = smoothstep(0.0, 0.12, dir.y); // calm at the horizon, where it meets the haze
    float even = skyHeight(dir, t, sun), h = washes(even + (big.hills.z - 0.5) * (0.16 + 0.16 * low) * wet * haze, 7.0, edge);
    vec3 ink = ramp4(c0, c1, c2, c3, mix(even, h, haze));
    ink = mix(ink, accentA, big.wet.x * smoothstep(0.35, 0.95, big.hills.x) * (0.30 + 0.25 * low) * haze * wet * (1.0 - 0.6 * h));
    ink = mix(ink, accentB, big.wet.y * smoothstep(0.35, 0.95, big.hills.y) * (0.22 + 0.33 * low) * haze * wet);
    float thick = 1.0 + (thickness(big, small, 0.42 + 0.30 * low + 0.15 * t.w, 0.6) - 1.0 + edge * 0.30) * wet * haze;
    ink = glaze(ink, thick);
    // the sky catches fire round a low sun
    float near_ = max(dot(dir, normalize(sun + vec3(0.0, 0.02, 0.0))), 0.0);
    ink = mix(ink, c0, low * (pow(near_, 14.0) * 0.45 + pow(near_, 90.0) * 0.4));
    return rainStrength > 0.0 ? mix(ink, skyTone(dir, sunAngle, rainStrength), rainStrength * 0.8) : ink;
}

void main() {
    if (renderStage == MC_RENDER_STAGE_SKY) {
        vec3 dir = normalize(ray), color = paintedSky(dir);
#ifdef CLOUDS
        color = cloudOver(color, dir, t);
#endif
        outColor = vec4(color * (1.0 - blindness) * (1.0 - 0.8 * darknessFactor) + grain(gl_FragCoord.xy), 1.0);
    } else if (renderStage == MC_RENDER_STAGE_STARS) {
        // splashes of white from the brush, each with a tint and a slow twinkle of its own
        float own = fract(sin(dot(star, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
        vec3 color = own < 0.33 ? vec3(1.0, 0.86, 0.72) : own < 0.66 ? vec3(0.76, 0.90, 1.0) : vec3(0.95, 0.80, 1.0);
        outColor = vec4(color, 1.0) * tint * (1.15 + 0.45 * sin(frameTimeCounter * (0.6 + own) + own * 40.0)) * (0.5 + own);
#ifdef CLOUDS
        vec3 dir = normalize(ray);
        outColor *= 1.0 - cloudAt(dir).x;
#endif
    } else if (renderStage == MC_RENDER_STAGE_SUNSET || renderStage == MC_RENDER_STAGE_VOID) {
        discard; // painted already
    } else outColor = tint; // what other mods draw
}
#endif
