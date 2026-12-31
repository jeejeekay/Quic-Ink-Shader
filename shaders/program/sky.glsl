// The painted sky. The game draws a disc overhead first; it is stretched over the whole view here, so
// everything the game and other mods draw later still lands on top of it.
#include "/lib/common.glsl"
#include "/lib/palette.glsl"
#include "/lib/dome.glsl"
#ifdef CLOUDS
#include "/lib/clouds.glsl"
#endif

#ifdef VSH
uniform int renderStage;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjectionInverse;
#include "/lib/paper.glsl"
out vec3 ray;
out vec4 tint;
flat out float own; // a number of its own for each star
// the same for the whole sky, so worked out per corner and not per pixel
flat out vec3 c0;
flat out vec3 c1;
flat out vec3 c2;
flat out vec3 c3;
flat out vec3 accentA;
flat out vec3 accentB;
flat out vec3 sun;
flat out vec4 t;
flat out float dip;
flat out vec3 below;
out vec3 onSky;
out vec3 onClouds;
out vec3 onStars; // turned along with them
#include "/lib/night.glsl"
flat out vec3 cloudLight;
flat out vec3 cloudWarm;
flat out vec3 cloudCool;
flat out vec4 level;
void main() {
    t = timeOfDay(sunAngle);
    sun = sunAt(sunAngle);
    skyColors(t, c0, c1, c2, c3);
    skyAccents(t, accentA, accentB);
    cloudColors(t, rainStrength, cloudLight, cloudWarm, cloudCool);
    dip = horizonDip();
    below = seaHaze(t);
    level = strokeLevel(frameTimeCounter * 0.25, vec4(0.0, 2.0, 4.0, 1.0));
    tint = gl_Color;
    ray = vec3(0.0);
    own = fract(sin(float(gl_VertexID / 4) * 12.9898) * 43758.5453);
    if (renderStage == MC_RENDER_STAGE_SKY) {
        vec2 at = gl_Vertex.xz / 512.0 * 3.0; // an eight-sided disc, three times as wide as the screen
        gl_Position = vec4(at, 0.99999, 1.0);
        ray = mat3(gbufferModelViewInverse) * vec3(at.x * gbufferProjectionInverse[0][0], at.y * gbufferProjectionInverse[1][1], -1.0);
    } else {
        gl_Position = ftransform();
        ray = mat3(gbufferModelViewInverse) * (gl_ModelViewMatrix * gl_Vertex).xyz;
    }
    onStars = vec3(ray.x * sun.x + ray.y * sun.y, ray.y * sun.x - ray.x * sun.y, ray.z);
#ifdef PLANETS
    planetsNow();
#endif
    // turned per corner: a direction for the dome may have any length
    onSky = drifting(ray * vec3(1.0, 1.9, 1.0), 2.0 - frameTimeCounter * 0.0025);
#ifdef CLOUDS
    onClouds = toClouds(ray);
#else
    onClouds = ray;
#endif
}
#endif

#ifdef FSH
#include "/lib/paint.glsl"
uniform int renderStage;
flat in vec3 c0;
flat in vec3 c1;
flat in vec3 c2;
flat in vec3 c3;
flat in vec3 accentA;
flat in vec3 accentB;
flat in vec3 sun;
flat in vec4 t;
flat in float dip;
flat in vec3 below;
in vec3 onSky;
in vec3 onClouds;
in vec3 onStars;
flat in vec3 cloudLight;
flat in vec3 cloudWarm;
flat in vec3 cloudCool;
flat in vec4 level;
in vec3 ray;
in vec4 tint;
flat in float own;

#include "/lib/night.glsl"

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;

// dir: as seen from the ground
vec3 paintedSky(vec3 dir) {
    if (dir.y < 0.0) { // behind the land and the sea, so keep it cheap
        vec3 c = mix(ramp4(c0, c1, c2, c3, skyHeight(dir, t, sun)), below, smoothstep(-0.10, -0.55, dir.y) * 0.9);
        return mix(c, dot(c, vec3(0.30, 0.40, 0.24)) * badWeather(), rainStrength * 0.75);
    }
#ifdef CLOUDS
    const float wet = float(SKY_WASH) * 0.0075; // calmer behind clouds
#else
    const float wet = float(SKY_WASH) * 0.01;
#endif
    float low = t.y + t.z;
    Strokes big = strokesOf(domeAt(onSky), level, 0.014);
    float edge, haze = smoothstep(0.0, 0.12, dir.y); // calm at the horizon, where it meets the haze
    float even = skyHeight(dir, t, sun), h = washes(even + (big.hills.z - 0.5) * (0.18 + 0.16 * low) * wet * haze, 7.0, edge);
    vec3 ink = ramp4(c0, c1, c2, c3, mix(even, h, haze));
    ink = mix(ink, accentA, big.wet.x * smoothstep(0.35, 0.95, big.hills.x) * (0.30 + 0.25 * low) * haze * wet * (1.0 - 0.6 * h));
    ink = mix(ink, accentB, big.wet.y * smoothstep(0.35, 0.95, big.hills.y) * (0.22 + 0.33 * low) * haze * wet);
    float thick = dot(big.wet, vec4(0.26, 0.22, 0.20, -0.30)) + dot(big.rim, vec4(0.34, 0.28, 0.26, 0.42)) - 0.28;
    ink = glazeFast(ink, 1.0 + (thick * (0.46 + 0.30 * low + 0.15 * t.w) + edge * 0.30) * wet * haze);
    if (low > 0.0) { // the sky catches fire round a low sun
        float near_ = max(dot(dir, sun), 0.0);
        ink = mix(ink, c0, low * (pow(near_, 14.0) * 0.45 + pow(near_, 90.0) * 0.4));
    }
    return rainStrength > 0.0 ? mix(ink, skyTone(dir, sunAngle, rainStrength), rainStrength * 0.8) : ink;
}

#ifdef LIGHTNING
uniform vec4 lightningBoltPosition; // seen from the camera; w: there is one
#endif
#ifdef RAINBOW
// After the rain: six washes side by side, thin enough for the sky to show through. (A real one only shows with a low
// sun; this one always stands across from it at the same height, or nobody would see it by day)
vec3 rainbow(vec3 sky, vec3 dir, float cover) {
    float much = smoothstep(0.10, 0.45, afterRain) * (1.0 - rainStrength) * (1.0 - snowy) * smoothstep(0.02, 0.25, sun.y) * smoothstep(0.03, 0.20, abs(sun.x));
    if (much <= 0.0) return sky;
    float d = dot(dir, normalize(vec3(-sign(sun.x), -0.16, 0.40)));
    if (d >= 0.7385 || d <= 0.6294 || dir.y < 0.0) return sky; // the cosines of 0.74 and 0.89
    float x = (acos(d) - 0.74) / 0.15; // 0 inside, 1 outside
    vec4 h = domeAt(onSky);
    float v = clamp(x + (h.x - 0.5) * 0.10, 0.0, 0.999) * 6.0, i = floor(v), f = v - i, w = fwidth(x) * 6.0 + 0.10;
    vec3 c[7] = vec3[7](HEX(0x9a6ae0), HEX(0x5f8cf0), HEX(0x54c8d8), HEX(0xa8dc84), HEX(0xffe078), HEX(0xffa868), HEX(0xf8708c));
    int k = int(i);
    vec3 ink = mix(c[k], c[k + 1], smoothstep(1.0 - w, 1.0, f));
    float rim = smoothstep(0.75, 1.0, f) * 0.25; // pigment gathers where two washes meet
    return mix(sky, ink * (1.0 - 0.25 * rim), much * smoothstep(0.0, 0.10, x) * smoothstep(1.0, 0.90, x) * smoothstep(0.0, 0.16, dir.y) * (0.30 + 0.28 * h.y + rim * 0.3) * (1.0 - 0.60 * cover));
}
#endif

void main() {
    if (renderStage == MC_RENDER_STAGE_SKY) {
        vec3 dir = lifted(normalize(ray), dip), color = paintedSky(dir);
        if (dir.y > 0.0 && t.x < 1.0 && rainStrength < 1.0) {
            vec3 bare = color;
            float clear_ = (1.0 - rainStrength) * smoothstep(0.0, 0.16, dir.y);
#ifdef MILKY_WAY
            color = milkyWay(color, normalize(onStars), t.w * t.w * clear_);
#endif
#ifdef PLANETS
            color = planetsOver(color, bare, normalize(ray), (1.0 - t.x) * clear_);
#endif
        }
#ifdef CLOUDS
        float cover;
        color = cloudOver(color, onClouds, dir.y, cloudLight, cloudWarm, cloudCool, cover);
#else
        const float cover = 0.0;
#endif
#ifdef RAINBOW
        color = rainbow(color, dir, cover);
#endif
#ifdef LIGHTNING
        if (lightningBoltPosition.w > 0.5) { // the clouds are lit from within, most of all round the bolt
            float toward = max(dot(normalize(dir * vec3(1.0, 0.35, 1.0)), normalize(vec3(lightningBoltPosition.x, 20.0, lightningBoltPosition.z))), 0.0);
            toward *= toward; toward *= toward;
            color = mix(color, vec3(0.93, 0.90, 1.0), (0.14 + 0.72 * toward * toward) * (0.40 + 0.60 * cover) * (0.80 + 0.20 * sin(frameTimeCounter * 47.0)));
        }
#endif
        outColor = vec4(color * (1.0 - blindness) * (1.0 - 0.8 * darknessFactor) + grain(gl_FragCoord.xy), 1.0);
    } else if (renderStage == MC_RENDER_STAGE_STARS) {
        // splashes of white from the brush, each with a tint and a slow twinkle of its own
        vec3 color = own < 0.33 ? vec3(1.0, 0.86, 0.72) : own < 0.66 ? vec3(0.76, 0.90, 1.0) : vec3(0.95, 0.80, 1.0);
        outColor = vec4(color, 1.0) * tint * (1.15 + 0.45 * sin(frameTimeCounter * (0.6 + own) + own * 40.0)) * (0.5 + own);
#ifdef PLANETS
        outColor *= notBehindPlanet(normalize(ray));
#endif
#ifdef CLOUDS
        vec3 map;
        float h;
        outColor *= 1.0 - cloudCover(cloudShape(onClouds, normalize(ray).y, map, h));
#endif
    } else if (renderStage == MC_RENDER_STAGE_SUNSET || renderStage == MC_RENDER_STAGE_VOID) {
        discard; // painted already
    } else outColor = tint; // what other mods draw
}
#endif
