// The skies of Ad Astra. Without air (the Moon, the orbits): near black, with nebulas of thin paint. With
// air (AIR is set: Mars, Venus, Mercury, Glacio): lib/airs.glsl.
// Ad Astra draws the game's sky disc, then its stars, a sunrise fan, and squares for sun and planets
// (bodies.glsl). Oculus calls all of it "custom sky", so what is what is told by the shape.
#include "/lib/common.glsl"
#include "/lib/palette.glsl"

#ifdef VSH
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjectionInverse;
out vec3 ray;
out vec4 tint;
out vec3 star;
flat out int kind; // 1 the disc, 2 a star, 3 the fan
flat out float dip;
#ifdef AIR
#include "/lib/airs.glsl"
flat out vec3 c0;
flat out vec3 c1;
flat out vec3 c2;
flat out vec3 c3;
flat out vec3 cloudy;
flat out vec3 dusk;
flat out vec3 when; // day, low sun, night
#endif
void main() {
#ifdef AIR
    airColors(sunAngle, when, c0, c1, c2, c3, cloudy, dusk);
#endif
    dip = horizonDip();
    tint = gl_Color;
    ray = vec3(0.0);
    star = floor(gl_Vertex.xyz * 0.5);
    float wide = length(gl_Vertex.xz);
    if (abs(gl_Vertex.y - 16.0) < 0.001 && (wide < 0.01 || abs(wide - 512.0) < 1.0)) {
        kind = 1;
        vec2 at = gl_Vertex.xz / 512.0 * 3.0;
        gl_Position = vec4(at, 0.99999, 1.0);
        ray = mat3(gbufferModelViewInverse) * vec3(at.x * gbufferProjectionInverse[0][0], at.y * gbufferProjectionInverse[1][1], -1.0);
    } else {
        kind = length(gl_Vertex.xyz) < 110.0 ? 2 : 3;
        gl_Position = ftransform();
    }
}
#endif

#ifdef FSH
#include "/lib/paint.glsl"
#ifdef WORLD_VENUS
#include "/lib/fog.glsl"
#endif
in vec3 ray;
in vec4 tint;
in vec3 star;
flat in int kind;
flat in float dip;

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;

#ifdef AIR
#include "/lib/airs.glsl"
flat in vec3 c0;
flat in vec3 c1;
flat in vec3 c2;
flat in vec3 c3;
flat in vec3 cloudy;
flat in vec3 dusk;
flat in vec3 when;

vec3 airSky(vec3 dir) {
    const float wet = float(SKY_WASH) * 0.01;
    float time = frameTimeCounter, up = max(dir.y, 0.0);
    vec2 at = dir.xz / (up + 0.28) * 9.0;
    Strokes big = strokesAt(at * AIR_STRETCH + time * AIR_WIND, 34.0, 0.02, time * 0.25, vec4(0.0, 2.0, 4.0, 1.0));
    Strokes small = strokesAt(at.yx * AIR_STRETCH.yx + time * AIR_WIND.yx * 1.6, 17.0, 0.02, time * 0.3, vec4(3.0, 0.5, 5.0, 2.0));
    float edge, haze = smoothstep(0.0, 0.14, up), h = washes(pow(up, 0.62) + (big.hills.z - 0.5) * 0.26 * wet * haze, 7.0, edge);
    vec3 ink = glaze(ramp4(c0, c1, c2, c3, h), 1.0 + (thickness(big, small, 0.55, 0.6) - 1.0 + edge * 0.3) * wet * haze);
    // round a low sun. On Mars it is blue
    vec3 sun = sunAt(sunAngle);
#ifdef WORLD_VENUS
    sun.x = -sun.x; // runs backwards
#endif
    float to = max(dot(dir, sun), 0.0);
    ink = mix(ink, dusk, when.y * (to * to * to * 0.55 + smoothstep(0.90, 1.0, to) * 0.35));
    // dust, vapour or snow in broad soft washes
    float veil = smoothstep(0.62 - AIR_CLOUDS * 0.45, 0.98 - AIR_CLOUDS * 0.35, big.hills.x * 0.65 + small.hills.y * 0.35) * haze;
    ink = mix(ink, glaze(cloudy, 1.0 + 0.8 * small.wet.x), veil * (0.35 + 0.55 * AIR_CLOUDS));
#ifdef WORLD_GLACIO
    // northern lights: ribbons hanging over the ice, by night and a little at dusk
    vec4 fold = texture(paint, at / 58.0 + time * vec2(0.0016, 0.0007));
    float ribbon = exp(-abs(fold.x - 0.5) * 26.0) + 0.6 * exp(-abs(fold.w - 0.45) * 30.0);
    ribbon *= (when.z + 0.35 * when.y) * smoothstep(0.08, 0.30, up) * (0.45 + 0.75 * small.hills.z);
    ink += mix(HEX(0x3ff0a8), HEX(0xb060f0), smoothstep(0.35, 0.75, fold.y)) * ribbon * 0.62;
#endif
    return ink;
}
#else
vec3 nebula(vec3 dir) {
    const float wet = float(SKY_WASH) * 0.01;
    float time = frameTimeCounter;
    vec2 at = dir.xz / (abs(dir.y) + 0.55) * 11.0 + step(dir.y, 0.0) * 0.0;
    Strokes big = strokesAt(at + dir.y * 6.0 + time * 0.006, 30.0, 0.02, time * 0.12, vec4(0.0, 2.0, 4.0, 1.0));
    Strokes small = strokesAt(at.yx - dir.y * 4.0 - time * 0.005, 14.0, 0.02, time * 0.15, vec4(3.0, 0.5, 5.0, 2.0));
    // a river of light across the sky
    float river = exp(-pow(dot(dir, normalize(vec3(0.45, 0.35, 0.82))) / 0.34, 2.0)), edge;
    float glow = washes(river * (0.45 + 0.75 * big.hills.z) + (big.hills.x - 0.5) * 0.30, 5.0, edge);
    vec3 ink = ramp4(HEX(0x05070f), HEX(0x0d1430), HEX(0x26285e), HEX(0x5d5a9a), glow * wet);
    ink = mix(ink, HEX(0x123f52), big.wet.y * (0.30 + 0.45 * river) * wet);
    ink = mix(ink, HEX(0x4a2264), big.wet.w * (0.10 + 0.42 * river) * wet);
    ink = mix(ink, HEX(0x8a4a6a), small.wet.x * river * glow * 0.45 * wet);
    return glaze(ink, 1.0 + (thickness(big, small, 0.5, 0.5) - 1.0 + edge * 0.3) * wet);
}

#endif

void main() {
    if (kind == 3) discard; // no air, no red sky
    if (kind == 2) {
        float own = fract(sin(dot(star, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
        outColor = tint * vec4(vec3(1.25), 1.0) * (0.55 + 0.9 * own * own); // no twinkle without air
        return;
    }
    vec3 dir = normalize(ray);
#ifdef AIR
    // the game's haze at the horizon stays, and thick fog hides it all (sandstorms, Venus)
    vec3 seen = lifted(dir, dip);
#ifdef WORLD_VENUS
    vec3 color = mix(murk(dir).rgb, airSky(seen), smoothstep(0.06, 0.45, seen.y) * 0.85);
#else
    vec3 color = seen.y < 0.0 ? fogColor : mix(fogColor, airSky(seen), smoothstep(-0.01, 0.20, seen.y) * smoothstep(40.0, 100.0, fogEnd));
#endif
#else
    vec3 color = nebula(dir);
#endif
#ifdef WORLD_MOON
    color = mix(fogColor, color, smoothstep(-0.02, 0.16, lifted(dir, dip).y)); // where the ground fades out
#endif
    outColor = vec4(color * (1.0 - blindness) * (1.0 - 0.8 * darknessFactor) + grain(gl_FragCoord.xy), 1.0);
}
#endif
