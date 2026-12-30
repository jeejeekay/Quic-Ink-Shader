// See-through blocks. Water gets the ink look: turquoise over a bright floor, deeper and darker,
// and a veil that hides whatever sinks. All of it happens here, where the water is drawn, by reading
// the depth picture: no pass over the whole screen, so it costs only where there is water.
#include "/lib/common.glsl"

#ifdef VSH
#include "/lib/palette.glsl"
#include "/lib/paper.glsl"
in vec3 mc_Entity;
uniform mat4 gbufferModelViewInverse;
uniform float sunAngle;
uniform vec3 sunPosition;
uniform float rainStrength;

out vec2 texcoord;
out vec2 lmcoord;
out vec4 tint;
out vec3 seenPos;
out float viewDist;
out float upward;
out vec2 place;
flat out int blockId;
flat out vec3 toLight;
flat out vec3 water0;
flat out vec3 water1;
flat out vec3 water2;
flat out vec3 water3;
flat out vec3 lightest;
flat out vec3 accentA;
flat out vec3 accentB;
flat out vec3 sky0;
flat out vec3 sky1;
flat out vec3 sky2;
flat out vec3 sky3;
flat out vec4 levelBig;
flat out vec4 levelSmall;
flat out float lampUp;
uniform vec3 cameraPosition;
uniform float frameTimeCounter;

void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    gl_Position = ftransform();
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    tint = gl_Color;
    seenPos = (gbufferModelViewInverse * view).xyz; // whole matrix: the bobbing of a walk is a shift, too
    viewDist = -view.z;
    upward = gl_Normal.y;
    place = paperAt(seenPos + cameraPosition);
    blockId = int(mc_Entity.x + 0.5);

    // the same for the whole sea, so worked out per corner and not per pixel
    toLight = water0 = water1 = water2 = water3 = lightest = accentA = accentB = sky0 = sky1 = sky2 = sky3 = vec3(0.0);
    levelBig = levelSmall = vec4(0.0);
    lampUp = 0.0;
#ifdef WATER
    if (blockId == ID_WATER) {
        float height = sin(sunAngle * 6.2831853);
        vec4 time = timeOfDay(sunAngle);
        toLight = normalize(mat3(gbufferModelViewInverse) * sunPosition) * (height < 0.0 ? -1.0 : 1.0);
        waterColors(time, water0, water1, water2, water3);
        lightest = lightColor(time);
        levelBig = strokeLevel(frameTimeCounter, vec4(0.0, 2.0, 4.0, 1.0));
        levelSmall = strokeLevel(frameTimeCounter * 1.4, vec4(3.0, 0.5, 5.0, 2.0));
        lampUp = smoothstep(-0.02, 0.10, toLight.y) * (1.0 - rainStrength);
        waterAccents(time, accentA, accentB);
        skyColors(time, sky0, sky1, sky2, sky3);
        vec3 wet_ = vec3(0.30, 0.40, 0.24);
        sky0 = mix(sky0, dot(sky0, wet_) * vec3(0.80, 0.88, 0.94), rainStrength * 0.75);
        sky1 = mix(sky1, dot(sky1, wet_) * vec3(0.80, 0.88, 0.94), rainStrength * 0.75);
        sky2 = mix(sky2, dot(sky2, wet_) * vec3(0.80, 0.88, 0.94), rainStrength * 0.75);
        sky3 = mix(sky3, dot(sky3, wet_) * vec3(0.80, 0.88, 0.94), rainStrength * 0.75);
        // rain: greyer and darker
        vec3 grey = vec3(0.30, 0.34, 0.35);
        water0 = mix(water0, dot(water0, grey) * vec3(0.85, 0.95, 0.95), rainStrength * 0.6);
        water1 = mix(water1, dot(water1, grey) * vec3(0.75, 0.95, 0.95), rainStrength * 0.6);
        water2 *= 1.0 - 0.25 * rainStrength;
        water3 *= 1.0 - 0.25 * rainStrength;
        // the biome's own colour, as light as the ink it replaces. An odd one (a toxic cave) always shows
        vec3 own = tint.rgb / max(max(tint.r, tint.g), max(tint.b, 0.01));
        float share = max(float(WATER_BIOME) * 0.01, smoothstep(0.45, 0.8, distance(own, vec3(0.28, 0.52, 1.0))));
        own /= dot(own, vec3(0.33));
        water0 = mix(water0, own * dot(water0, vec3(0.33)), share * 0.7);
        water1 = mix(water1, own * dot(water1, vec3(0.33)), share);
        water2 = mix(water2, own * dot(water2, vec3(0.33)), share);
        water3 = mix(water3, own * dot(water3, vec3(0.33)), share);
        accentA = mix(accentA, water1, share);
        accentB = mix(accentB, water2, share);
    }
#endif
}
#endif

#ifdef FSH
#include "/lib/fog.glsl"
#ifndef PAINTED_SKY
#include "/lib/palette.glsl"
uniform float rainStrength;
uniform int isEyeInWater;
#endif
#include "/lib/paint.glsl"
uniform sampler2D gtexture;
uniform sampler2D lightmap;
uniform sampler2D ripples; // r, g slope, b height of the ripples; a the grain of the paper
uniform sampler2D depthtex1; // everything solid
uniform sampler2D colortex4;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjectionInverse;
uniform vec3 cameraPosition;
uniform vec3 skyColor;
uniform float frameTimeCounter;
uniform float viewWidth;
uniform float viewHeight;
uniform mat4 gbufferProjection;

in vec2 texcoord;
in vec2 lmcoord;
in vec4 tint;
in vec3 seenPos;
in float viewDist;
in float upward;
in vec2 place;
flat in int blockId;
flat in vec3 toLight;
flat in vec3 water0;
flat in vec3 water1;
flat in vec3 water2;
flat in vec3 water3;
flat in vec3 lightest;
flat in vec3 accentA;
flat in vec3 accentB;
flat in vec3 sky0;
flat in vec3 sky1;
flat in vec3 sky2;
flat in vec3 sky3;
flat in vec4 levelBig;
flat in vec4 levelSmall;
flat in float lampUp; // how much of a path of light there can be

// Blended as "ONE ONE_MINUS_SRC_ALPHA": colours go out already multiplied by how much they cover
#if TEST_VIEW > 0
/* RENDERTARGETS: 0,6,5 */
layout(location = 2) out vec4 outNote;
#else
/* RENDERTARGETS: 0,6 */
#endif
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outGlow;

#ifdef WATER_EDGE
// Is there a block at this place, seen from the camera? 1 yes, 0 no, -1 can't be told (off the screen or
// behind the hand). Its pixel then shows something a little nearer than the place itself
float blockAt(vec3 pos) {
    vec3 view = pos * mat3(gbufferModelViewInverse); // (turned back; the walk's bobbing is small enough to leave out)
    vec2 at = vec2(gbufferProjection[0][0] * view.x, gbufferProjection[1][1] * view.y) / -view.z * 0.5 + 0.5;
    if (view.z > -0.3 || at != clamp(at, 0.002, 0.998)) return -1.0;
    float seen = gbufferProjection[3][2] / (texture(depthtex1, at).r * 2.0 - 1.0 + gbufferProjection[2][2]);
    if (seen < 1.0) return -1.0;
    if (seen > -view.z + 0.03 || seen < -view.z - 3.0) return 0.0;
    return sameSpot(texture(colortex4, at).b, seen) ? 1.0 : 0.0; // blocks only, or every fish would wear a collar
}
// A whole side of a block is either land or not, so any place along it will do: if one can't be seen, the next
bool landAt(vec3 cell, vec2 way) {
    vec3 along = vec3(way.y, 0.0, way.x);
    float is = blockAt(cell + vec3(way.x, 0.0, way.y) * 0.62);
    if (is < 0.0) is = blockAt(cell + vec3(way.x, 0.0, way.y) * 0.62 + along * 0.42);
    if (is < 0.0) is = blockAt(cell + vec3(way.x, 0.0, way.y) * 0.62 - along * 0.42);
    return is > 0.5;
}
// how far to the shore, in blocks, up to half a block
float shoreAt(vec3 world) {
    vec2 in_ = fract(world.xz), side = step(0.5, in_) * 2.0 - 1.0, off = 0.5 - abs(in_ - 0.5);
    vec3 cell = vec3(floor(world.x) + 0.5, world.y + 0.03, floor(world.z) + 0.5) - cameraPosition;
    float shore = 1.0;
    if (off.x < 0.48 && landAt(cell, vec2(side.x, 0.0))) shore = off.x;
    if (off.y < min(shore, 0.48) && landAt(cell, vec2(0.0, side.y))) shore = off.y;
    if (shore > 0.99 && length(off) < 0.48 && blockAt(cell + vec3(side.x, 0.0, side.y) * 0.62) > 0.5) shore = length(off);
    return shore;
}
#endif

vec3 deepness(float t) { return ramp4(water0, water1, water2, water3, t); }

vec4 inkWater() {
    float far = length(seenPos);
    vec3 dir = seenPos / far;
    vec3 light = texture(lightmap, lmcoord).rgb;
    // out in the open the ink colours are what they are; in a cave they are as dark as the cave
    vec3 lit = mix(light, vec3(1.0), smoothstep(0.35, 0.9, lmcoord.y));

    // the swell: two layers that drift apart, gone where they would only flicker
    vec2 at = place;
    float calm = 1.0 / (1.0 + far * far * 0.00025), time = frameTimeCounter;
    vec4 r1 = texture(ripples, at / 42.0 + time * vec2(0.010, 0.005));
    vec4 r2 = texture(ripples, (at.yx * vec2(1.0, -1.0)) / 25.0 + time * vec2(-0.008, 0.012));
    vec2 slope = (r1.rg * 2.0 - 1.0) + (r2.gr * 2.0 - 1.0) * vec2(-0.6, 0.6);
    float height = (r1.b * 0.62 + r2.b * 0.38) * 2.0 - 1.0;

    // the paint: broad strokes and small ones that cross them, all pushed about by the swell
    const float wet = float(WATER_WASH) * 0.01;
    // one size close by and one far off, where the small one would only flicker. Both lie still in the world.
    // Only a narrow ring needs both: they are the dearest part of the water
    float pixel = far * 2.0 / (gbufferProjection[1][1] * viewHeight) / max(sqrt(abs(dir.y)), 0.12);
    float away = smoothstep(110.0, 160.0, length(seenPos.xz));
    Strokes big, small;
    vec2 a = at + slope * 1.5 + downhill(time, 0.42), b = (at + slope * 0.9 + downhill(time, 0.70)).yx * vec2(1.0, -1.0);
    if (away < 1.0) {
        big = strokesCut(a, 125.0, pixel, levelBig);
        small = strokesCut(b, 64.0, pixel, levelSmall);
    }
    if (away > 0.0) {
        Strokes big2 = strokesCut(a, 340.0, pixel, levelBig), small2 = strokesCut(b, 180.0, pixel, levelSmall);
        big = away < 1.0 ? blend(big, big2, away) : big2;
        small = away < 1.0 ? blend(small, small2, away) : small2;
    }
    float thick = 0.94 + (thickness(big, small, 0.80 * wet, 0.35) - 1.0);

    if (isEyeInWater == 1) { // from below: a bright window upward, thin paint across it
        float up = smoothstep(0.12, 0.62, dir.y);
        float glint = smoothstep(0.24, 0.29, height + (small.hills.z - 0.5) * 0.35);
        vec3 paint_ = glaze(mix(mix(water1, water0, up * 0.7), accentB, big.wet.y * 0.22), thick);
        float rims = max(max(big.rim.x, big.rim.y), max(small.rim.x, big.rim.z));
        float over = mix(0.92, float(SURFACE_BELOW) * 0.01 * (0.45 + 0.45 * thick), up) + rims * 0.22;
        return vec4(mix(paint_, lightest, glint * 0.8) * lit, clamp(max(over, glint * 0.55), 0.0, 0.96));
    }

    // what is behind the water: how far through it, and how deep below the surface
    vec2 uv = gl_FragCoord.xy / vec2(viewWidth, viewHeight);
    float depth = texture(depthtex1, uv).r;
    float path = 1000.0, down = 1000.0, floorLight = 0.0;
    bool creature = false;
    if (depth < 1.0) {
        vec4 back = gbufferProjectionInverse * vec4(vec3(uv, depth) * 2.0 - 1.0, 1.0);
        float backDist = -back.z / back.w;
        path = max(backDist - viewDist, 0.0) * far / viewDist;
        down = path * -dir.y;
        vec4 note = texture(colortex4, uv);
        creature = !sameSpot(note.b, backDist);
        // as bright as the block would be by day, or the turquoise would go out at night
        floorLight = creature ? 0.0 : note.a / max(dot(light, vec3(0.33)), 0.2);
    }
    // the side of a waterfall or a tank is thin, whatever is behind it: often enough only the void
    if (upward < 0.5) { path = min(path, 6.0); down = 0.0; }

    // colour by depth. Turquoise is light that comes back from the floor, so a creature gets none
    float d = (creature ? 1000.0 : max(down, path * 0.30)) * (24.0 / float(VEIL_END));
    float t = d < 4.0 ? d * 0.04 : d < 14.0 ? 0.16 + (d - 4.0) * 0.029 : d < 30.0 ? 0.45 + (d - 14.0) * 0.0219 : min(0.8 + (d - 30.0) * 0.0067, 1.0);
    float edge;
    t = washes(t + (big.hills.z - 0.5) * 0.30 * wet * smoothstep(0.5, 9.0, d) - height * 0.03 * calm, 6.0, edge);
    // other pigments bleed in, wet in wet
    vec3 ink = deepness(t);
    ink = mix(ink, accentA * (1.15 - 0.55 * t), big.wet.x * smoothstep(0.35, 0.95, big.hills.x) * 0.20 * wet);
    ink = mix(ink, accentB * (1.20 - 0.35 * t), big.wet.y * smoothstep(0.35, 0.95, big.hills.y) * (0.08 + 0.24 * t) * wet);
    thick += edge * 0.28 * wet;
    ink = glaze(ink, thick);

    // the veil. It ends at exactly 1: what is below is gone, not just faint. Its edge runs like wet paint
    float veil = max(smoothstep(float(VEIL_START), float(VEIL_END), down), smoothstep(float(VEIL_START) * 1.5, float(VEIL_END) * 1.42, path));
    float run = creature ? 0.0 : (big.hills.w - 0.5) * wet * 0.45;
    veil = clamp(veil + run * veil * (1.0 - veil) * 4.0, 0.0, 1.0);
    // thin water: strokes over what lies below, stronger where the paint is thick
    // denser from above than from below (Jake): you look at the paint, not through it
    float cover = clamp((0.80 + 0.18 * smoothstep(0.0, 7.0, path)) * (0.82 + 0.18 * thick) * float(WATER_COVER) * 0.01, 0.0, 0.97);
    vec3 thin = creature ? water3 * 0.8 : mix(water3 * 0.9, ink, 0.6 + 0.4 * smoothstep(0.08, 0.45, floorLight));
    float alpha = mix(cover, 1.0, veil);
    vec3 color = mix(thin * cover, ink, veil) / max(alpha, 0.001) * lit;

#if WATER_SHINE > 0
    if (upward > 0.5) {
        const float shine = float(WATER_SHINE) * 0.01;
        vec3 normal = normalize(vec3(-slope.x, 11.0 / max(calm, 0.12), -slope.y));
        vec3 mirror = reflect(dir, normal);
        mirror.y = abs(mirror.y);
        float open = smoothstep(0.55, 0.95, lmcoord.y);
        // the sky in the water, more of it the flatter you look
        float facing = 1.0 - clamp(-dir.y, 0.0, 1.0);
        float glass = (0.02 + 0.55 * facing * facing * facing * facing * facing) * shine * open;
#ifdef PAINTED_SKY
        vec3 mirrored = ramp4(sky0, sky1, sky2, sky3, sqrt(mirror.y) * 0.95);
#else
        vec3 mirrored = mix(fogColor, skyColor, smoothstep(0.0, 0.7, mirror.y));
#endif
        // painted as well, or the far sea would be plain grey
        color = mix(color, glaze(mirrored, 0.55 + 0.75 * thick), glass);
        // light on the crests: strokes where the paper was left white
        float lift = height * 0.8 + (small.hills.z - 0.5) * 0.62;
        float crest = smoothstep(0.33, 0.33 + 0.06 + min(pixel * 0.1, 0.3), lift) * smoothstep(0.25, 0.75, calm) * 0.40 * open * shine;
        // and the path of the sun or the moon: left white, like paper
        float g = 0.0, toward = dot(mirror, toLight);
        if (lampUp > 0.0 && toward > 0.80) {
            vec3 flat_ = normalize(mirror * vec3(1.0, 0.25, 1.0)), lamp = normalize(toLight * vec3(1.0, 0.25, 1.0));
            g = min((exp2((toward - 1.0) * 130.0) * 0.32 + exp2((dot(flat_, lamp) - 1.0) * 606.0) * 0.5) * 1.5, 1.0) * lampUp * open * shine;
            // the shapes belong to the water, the light only decides which of them shine
            float shape = small.hills.x * 0.55 + (height * 0.5 + 0.5) * 0.45;
            g = smoothstep(-0.03 - pixel * 0.02, 0.03 + pixel * 0.02, shape - (1.02 - g * 0.85)) * 0.75;
        }
        color = mix(mix(color, mix(water0, vec3(1.0), 0.35) * lit, crest), lightest, g);
        alpha = max(alpha, max(max(glass, g), crest));
    }
#endif
#ifdef WATER_EDGE
    // where it meets the land: thin, pale paint that laps to and fro and runs out softly into the water
    if (upward > 0.5 && far < 64.0) {
        float shore = shoreAt(seenPos + cameraPosition);
        if (shore < 0.48) {
            float lap = 0.5 + 0.5 * sin(time * 0.9 + big.hills.w * 14.0), ragged = small.hills.y * 0.5 + texture(paint, at / 9.0).x * 0.5;
            float wide = 0.17 + 0.08 * lap + 0.18 * ragged, soft = 0.02 + pixel * 0.5;
            // runs out far off and toward the border of the screen, where the land can't be seen any more
            vec2 rim = min(gl_FragCoord.xy, vec2(viewWidth, viewHeight) - gl_FragCoord.xy) / viewHeight;
            float there = (1.0 - smoothstep(40.0, 64.0, far)) * smoothstep(0.0, 0.07, min(rim.x, rim.y));
            float pale = 1.0 - smoothstep(wide * 0.55 - soft, wide * 0.55 + soft, shore);
            // paint that dries leaves its colour in a line at its edge, and fades outward from there
            float pool = (1.0 - pale) * (1.0 - smoothstep(wide * 0.55, wide + 0.06, shore));
            vec3 foam = mix(water0, vec3(1.0), 0.72) * lit * (0.75 + 0.35 * light);
            color = mix(color, water2 * lit, pool * 0.55 * there);
            color = mix(color, foam, pale * 0.80 * there);
            float a = max(pale * 0.80, pool * 0.60) * there;
            alpha = max(alpha, a);
        }
    }
#endif
    return vec4(color + grain(gl_FragCoord.xy), alpha);
}

void main() {
    vec4 color;
#ifdef WATER
    if (blockId == ID_WATER) color = inkWater();
    else
#endif
    color = texture(gtexture, texcoord) * tint * vec4(texture(lightmap, lmcoord).rgb, 1.0);
    outColor = vec4(gameFog(color.rgb, fogDistance(seenPos), seenPos) * color.a, color.a);
    outGlow = vec4(0.0, 0.0, 0.0, color.a); // covers what glows behind it as much as it covers the rest
#if TEST_VIEW > 0
    outNote = vec4(viewDist, blockId == ID_WATER ? KIND_WATER : KIND_GLASS, 0.0, 1.0);
#endif
}
#endif
