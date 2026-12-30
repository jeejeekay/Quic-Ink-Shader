// See-through blocks. Water gets the ink look: turquoise over a bright floor, deeper and darker,
// and a veil that hides whatever sinks. All of it happens here, where the water is drawn, by reading
// the depth picture: no pass over the whole screen, so it costs only where there is water.
#include "/lib/common.glsl"

#ifdef VSH
#include "/lib/held.glsl"
#include "/lib/paper.glsl"
in vec3 mc_Entity;
uniform mat4 gbufferModelViewInverse;

out vec2 texcoord;
out vec2 lmcoord;
out vec4 tint;
out vec3 seenPos;
flat out float upward;
out vec3 land; // x 1 at corners that touch land, y 1 where it lies all round, z 1 where water runs in from above
out vec2 place;
flat out int blockId;
flat out float low; // the side of a shallow stream, not of a waterfall
flat out vec4 biome; // its colour, and how much of it shows
uniform sampler2D gtexture;
in vec4 mc_midTexCoord;

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    blockId = int(mc_Entity.x + 0.5);
    vec4 at = gl_Vertex;
    low = 0.0;
    if (blockId == ID_WATER && abs(gl_Normal.y) < 0.5) {
        // the picture runs down a side as far as the side is high
        vec2 half_ = abs(texcoord - mc_midTexCoord.xy) * vec2(textureSize(gtexture, 0));
        low = 1.0 - smoothstep(0.60, 0.87, half_.y / max(half_.x, 0.001));
        if (texcoord.y > mc_midTexCoord.y) at.y -= 0.004; // the game leaves a gap below it, a row of dark dots
    }
    vec4 view = gl_ModelViewMatrix * at;
    gl_Position = gl_ProjectionMatrix * view;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    tint = vec4(gl_Color.rgb * gl_Color.a, 1.0); // alpha: the shade in the corners (separateAo)
    land = vec3(0.0);
#ifdef WATER_EDGE
    // Is there land at this corner? The game darkens the corners of water next to solid blocks: each of the
    // three neighbours on its own level takes a fifth of the gap above the water, each of the four one level
    // higher (a cliff, a pier) a fifth of the rest. So both can be told apart. This comes from the world, not
    // from the screen: whatever stands in front, it holds. Needs smooth lighting in the game
    if (gl_Normal.y > 0.5) {
        float h = fract((gbufferModelViewInverse * view).y + cameraPosition.y), gap = 1.0 - h, dark = 1.0 - gl_Color.a;
        if (gap < 0.04 || gap > 0.98) land = vec3(1.0, 0.0, 1.0); // drawn up to the full height: water runs in from above, and foams
        else if (gap < 0.3) land.xy = step(vec2(0.1, 0.5) * gap, vec2(dark - floor(dark / (0.2 * h) + 0.02) * 0.2 * h));
        else land.xy = step(vec2(0.04, 0.5 * gap), vec2(dark)); // a stream, sloping: the two can't be told apart there
    }
#endif
    seenPos = (gbufferModelViewInverse * view).xyz; // whole matrix: the bobbing of a walk is a shift, too
    upward = gl_Normal.y;
    place = paperAt(seenPos + cameraPosition);
    lmcoord.x = withHeld(lmcoord.x, seenPos);
    bendWorld(seenPos, view, gl_Position);
    // the biome's own colour, as light as the ink it replaces. An odd one (a toxic cave) always shows
    vec3 own = tint.rgb / max(max(tint.r, tint.g), max(tint.b, 0.01));
    biome = vec4(own / dot(own, vec3(0.33)), max(float(WATER_BIOME) * 0.01, smoothstep(0.45, 0.8, distance(own, vec3(0.28, 0.52, 1.0)))));
}
#endif

#ifdef FSH
#include "/lib/fog.glsl"
#ifndef PAINTED_SKY
#include "/lib/palette.glsl"
#endif
#include "/lib/paint.glsl"
uniform sampler2D gtexture;
uniform sampler2D lightmap;
uniform sampler2D ripples; // r, g slope, b height of the ripples; a the grain of the paper
uniform sampler2D depthtex1; // everything solid
uniform sampler2D colortex4;
uniform mat4 gbufferModelViewInverse;
uniform vec3 skyColor;
uniform float viewWidth;
uniform float viewHeight;

in vec2 texcoord;
in vec2 lmcoord;
in vec4 tint;
in vec3 seenPos;
flat in float upward;
#define viewDist (1.0 / gl_FragCoord.w)
in vec3 land;
in vec2 place;
flat in int blockId;
flat in float low;
flat in vec4 biome;

// The colours of this hour and how the paint lies: the same for the whole sea, so worked out once per frame
// (shaders.properties, written by tools/build.py from lib/palette.glsl)
uniform vec3 seaInk0; // light to dark
uniform vec3 seaInk1;
uniform vec3 seaInk2;
uniform vec3 seaInk3;
uniform vec3 seaBleedA;
uniform vec3 seaBleedB;
uniform vec3 seaLight;
uniform vec3 seaSky0; // from the horizon up
uniform vec3 seaSky1;
uniform vec3 seaSky2;
uniform vec3 seaSky3;
uniform vec4 seaLevelBig;
uniform vec4 seaLevelSmall;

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
// How far to the land, in blocks; 1 for "too far to matter". land.x is a slope within each half of a block,
// and the way it falls tells how the land lies there
float shoreAt() {
    vec2 at = seenPos.xz + cameraPosition.xz, ax = dFdx(seenPos.xz), ay = dFdy(seenPos.xz);
    float fx = dFdx(land.x), fy = dFdy(land.x), area = ax.x * ay.y - ay.x * ax.y;
    if (land.x < 0.3) return 1.0;
    vec2 p = fract(at), slope = abs(area) < 1.0e-12 ? vec2(0.0) : floor(vec2(fx * ay.y - fy * ax.y, fy * ax.x - fx * ay.x) / area + 0.5);
    if (slope == vec2(0.0)) { // all of it touches land: the inside of a corner, or a trench, which stays plain
        vec2 rim = min(p, 1.0 - p);
        if (land.z > 0.001) return 0.62 - 0.75 * texture(paint, at / 6.0).z; // water runs in from several sides: it churns
        return land.y > 0.001 ? min(rim.x, rim.y) : 1.0;
    }
    if (slope.x * slope.y == 0.0) return 1.0 - land.x; // a straight shore
    vec2 corner = step(0.0, slope), off = abs(p - corner);
    return land.x + dot(slope, corner - p) > 1.5 ? min(off.x, off.y) : length(off); // land on two sides, or only its tip
}
#endif

// the biome's colour, as light as the ink was
vec3 local(vec3 c) { return biome.a > 0.0 ? mix(c, biome.rgb * dot(c, vec3(0.33)), biome.a) : c; }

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
    // One look gives everything: the broad strokes, and small ones cut from the same maps at other heights
    vec2 a = at + slope * 1.5 + downhill(time, 0.42);
    Strokes big;
    if (away < 1.0) big = strokesCut(a, 125.0, pixel, seaLevelBig);
    if (away > 0.0) {
        Strokes big2 = strokesCut(a, 340.0, pixel, seaLevelBig);
        big = away < 1.0 ? blend(big, big2, away) : big2;
    }
    Strokes small = strokesOf(big.hills.wzyx, seaLevelSmall, clamp(pixel * 0.09, 0.004, 0.30));
    float thick = 0.94 + (thickness(big, small, 0.80 * wet, 0.35) - 1.0);

    if (isEyeInWater == 1) { // from below: a bright window upward, thin paint across it
        float up = smoothstep(0.12, 0.62, dir.y);
        float glint = smoothstep(0.24, 0.29, height + (small.hills.z - 0.5) * 0.35);
        vec3 paint_ = glazeFast(mix(mix(seaInk1, seaInk0, up * 0.7), seaBleedB, big.wet.y * 0.22), thick);
        float rims = max(max(big.rim.x, big.rim.y), max(small.rim.x, big.rim.z));
        float over = mix(0.92, float(SURFACE_BELOW) * 0.01 * (0.45 + 0.45 * thick), up) + rims * 0.22;
        return vec4(mix(local(paint_), seaLight, glint * 0.8) * lit, clamp(max(over, glint * 0.55), 0.0, 0.96));
    }

    // what is behind the water: how far through it, and how deep below the surface
    vec2 uv = gl_FragCoord.xy / vec2(viewWidth, viewHeight);
    float depth = texture(depthtex1, uv).r;
    float path = 1000.0, down = 1000.0, floorLight = 0.0;
    bool creature = false;
    if (depth < 1.0) {
        float backDist = gbufferProjection[3][2] / (depth * 2.0 - 1.0 + gbufferProjection[2][2]);
        path = max(backDist - viewDist, 0.0) * far / viewDist;
        down = path * -dir.y;
        vec4 note = texture(colortex4, uv);
        creature = note.g < 0.25;
        // as bright as the block would be by day, or the turquoise would go out at night
        floorLight = creature ? 0.0 : note.b / max(dot(light, vec3(0.33)), 0.2);
    }
    // the side of a waterfall or a tank is thin, whatever is behind it: often enough only the void
    // (but a shallow stream looks like the water it runs over, or its rim would be a pale stripe)
    if (upward < 0.5) { path = min(path, mix(6.0, 40.0, low)); down = min(down, 40.0) * low; }

    // colour by depth. Turquoise is light that comes back from the floor, so a creature gets none
    float d = (creature ? 1000.0 : max(down, path * 0.30)) * (24.0 / float(VEIL_END));
    float t = d < 4.0 ? d * 0.04 : d < 14.0 ? 0.16 + (d - 4.0) * 0.029 : d < 30.0 ? 0.45 + (d - 14.0) * 0.0219 : min(0.8 + (d - 30.0) * 0.0067, 1.0);
    float edge;
    t = washes(t + (big.hills.z - 0.5) * 0.30 * wet * smoothstep(0.5, 9.0, d) - height * 0.03 * calm, 6.0, edge);
    // other pigments bleed in, wet in wet
    vec3 ink = ramp4(seaInk0, seaInk1, seaInk2, seaInk3, t);
    ink = mix(ink, seaBleedA * (1.15 - 0.55 * t), big.wet.x * smoothstep(0.35, 0.95, big.hills.x) * 0.20 * wet);
    ink = mix(ink, seaBleedB * (1.20 - 0.35 * t), big.wet.y * smoothstep(0.35, 0.95, big.hills.y) * (0.08 + 0.24 * t) * wet);
    thick += edge * 0.28 * wet;
    ink = glazeFast(ink, thick);

    // the veil. It ends at exactly 1: what is below is gone, not just faint. Its edge runs like wet paint
    float veil = max(smoothstep(float(VEIL_START), float(VEIL_END), down), smoothstep(float(VEIL_START) * 1.5, float(VEIL_END) * 1.42, path));
    float run = creature ? 0.0 : (big.hills.w - 0.5) * wet * 0.45;
    veil = clamp(veil + run * veil * (1.0 - veil) * 4.0, 0.0, 1.0);
    // thin water: strokes over what lies below, stronger where the paint is thick
    // denser from above than from below (Jake): you look at the paint, not through it
    float cover = clamp((0.80 + 0.18 * smoothstep(0.0, 7.0, path)) * (0.82 + 0.18 * thick) * float(WATER_COVER) * 0.01, 0.0, 0.97);
    vec3 thin = creature ? seaInk3 * 0.8 : mix(seaInk3 * 0.9, ink, 0.6 + 0.4 * smoothstep(0.08, 0.45, floorLight));
    float alpha = mix(cover, 1.0, veil);
    vec3 color = mix(thin * cover, ink, veil) / max(alpha, 0.001);
    color = local(color) * lit;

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
        vec3 mirrored = ramp4(seaSky0, seaSky1, seaSky2, seaSky3, sqrt(mirror.y) * 0.95);
#else
        vec3 mirrored = mix(fogColor, skyColor, smoothstep(0.0, 0.7, mirror.y));
#endif
        // painted as well, or the far sea would be plain grey
        color = mix(color, glazeFast(mirrored, 0.55 + 0.75 * thick), glass);
        // light on the crests: strokes where the paper was left white
        float lift = height * 0.8 + (small.hills.z - 0.5) * 0.62;
        float crest = smoothstep(0.33, 0.33 + 0.06 + min(pixel * 0.1, 0.3), lift) * smoothstep(0.25, 0.75, calm) * 0.40 * open * shine;
        // and the path of the sun or the moon: left white, like paper
        vec3 toLight = sunAt(sunAngle) * (sunAngle < 0.5 ? 1.0 : -1.0);
        float g = 0.0, toward = dot(mirror, toLight), lampUp = smoothstep(-0.02, 0.10, toLight.y) * (1.0 - rainStrength);
        if (lampUp > 0.0 && toward > 0.80) {
            vec3 flat_ = normalize(mirror * vec3(1.0, 0.25, 1.0)), lamp = normalize(toLight * vec3(1.0, 0.25, 1.0));
            g = min((exp2((toward - 1.0) * 130.0) * 0.32 + exp2((dot(flat_, lamp) - 1.0) * 606.0) * 0.5) * 1.5, 1.0) * lampUp * open * shine;
            // the shapes belong to the water, the light only decides which of them shine
            float shape = small.hills.x * 0.55 + (height * 0.5 + 0.5) * 0.45;
            g = smoothstep(-0.03 - pixel * 0.02, 0.03 + pixel * 0.02, shape - (1.02 - g * 0.85)) * 0.75;
        }
        color = mix(mix(color, mix(seaInk0, vec3(1.0), 0.35) * lit, crest), seaLight, g);
        alpha = max(alpha, max(max(glass, g), crest));
    }
#endif
#ifdef WATER_EDGE
    // where it meets the land: thin, pale paint that laps to and fro and runs out softly into the water
    float shore = upward > 0.5 && far < 110.0 ? shoreAt() : 1.0;
    if (shore < 0.5) {
        float lap = 0.5 + 0.5 * sin(time * 0.9 + big.hills.w * 14.0), ragged = texture(paint, at / 9.0).x;
        float wide = 0.17 + 0.08 * lap + 0.18 * ragged, soft = 0.02 + pixel * 0.5;
        float there = 1.0 - smoothstep(60.0, 110.0, far);
        float pale = 1.0 - smoothstep(wide * 0.55 - soft, wide * 0.55 + soft, shore);
        // paint that dries leaves its colour in a line at its edge, and fades outward from there
        float pool = (1.0 - pale) * (1.0 - smoothstep(wide * 0.55, wide + 0.06, shore));
        vec3 foam = mix(seaInk0, vec3(1.0), 0.72) * lit * (0.75 + 0.35 * light);
        color = mix(color, local(seaInk2) * lit, pool * 0.55 * there);
        color = mix(color, foam, pale * 0.80 * there);
        float a = max(pale * 0.80, pool * 0.60) * there;
        alpha = max(alpha, a);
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
