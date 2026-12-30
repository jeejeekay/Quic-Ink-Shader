// See-through blocks. Water gets the ink look: turquoise over a bright floor, deeper and darker,
// and a veil that hides whatever sinks. All of it happens here, where the water is drawn, by reading
// the depth picture: no pass over the whole screen, so it costs only where there is water.
#include "/lib/common.glsl"
#include "/lib/palette.glsl"

#ifdef VSH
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
flat out int blockId;
flat out vec3 toLight;
flat out vec3 water0;
flat out vec3 water1;
flat out vec3 water2;
flat out vec3 water3;
flat out vec3 lightest;

void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    gl_Position = ftransform();
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    tint = gl_Color;
    seenPos = mat3(gbufferModelViewInverse) * view.xyz;
    viewDist = -view.z;
    upward = gl_Normal.y;
    blockId = int(mc_Entity.x + 0.5);

    // the same for the whole sea, so worked out per corner and not per pixel
    toLight = water0 = water1 = water2 = water3 = lightest = vec3(0.0);
#ifdef WATER
    if (blockId == ID_WATER) {
        float height = sin(sunAngle * 6.2831853);
        vec3 time = timeOfDay(height);
        toLight = normalize(mat3(gbufferModelViewInverse) * sunPosition) * (height < 0.0 ? -1.0 : 1.0);
        waterColors(time, water0, water1, water2, water3);
        lightest = lightColor(time);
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
    }
#endif
}
#endif

#ifdef FSH
#include "/lib/fog.glsl"
#include "/lib/wash.glsl"
uniform sampler2D gtexture;
uniform sampler2D lightmap;
uniform sampler2D ripples; // r, g slope, b height of the ripples; a cells for the foam
uniform sampler2D depthtex1; // everything solid
uniform sampler2D colortex4;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjectionInverse;
uniform vec3 cameraPosition;
uniform vec3 skyColor;
uniform float frameTimeCounter;
uniform float viewWidth;
uniform float viewHeight;
uniform float rainStrength;
uniform int isEyeInWater;

in vec2 texcoord;
in vec2 lmcoord;
in vec4 tint;
in vec3 seenPos;
in float viewDist;
in float upward;
flat in int blockId;
flat in vec3 toLight;
flat in vec3 water0;
flat in vec3 water1;
flat in vec3 water2;
flat in vec3 water3;
flat in vec3 lightest;

// Blended as "ONE ONE_MINUS_SRC_ALPHA": colours go out already multiplied by how much they cover
#if TEST_VIEW > 0
/* RENDERTARGETS: 0,6,5 */
layout(location = 2) out vec4 outNote;
#else
/* RENDERTARGETS: 0,6 */
#endif
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outGlow;

vec3 deepness(float t) { return ramp4(water0, water1, water2, water3, t); }

vec4 inkWater() {
    float far = length(seenPos);
    vec3 dir = seenPos / far;
    vec3 light = texture(lightmap, lmcoord).rgb;
    // out in the open the ink colours are what they are; in a cave they are as dark as the cave
    vec3 lit = mix(light, vec3(1.0), smoothstep(0.35, 0.9, lmcoord.y));

    // ripples: two layers that drift apart, gone where they would only flicker
    vec2 at = seenPos.xz + cameraPosition.xz;
    float calm = 1.0 / (1.0 + far * far * 0.00025);
    vec4 r1 = texture(ripples, at / 42.0 + frameTimeCounter * vec2(0.006, 0.003));
    vec4 r2 = texture(ripples, (at.yx * vec2(1.0, -1.0)) / 25.0 + frameTimeCounter * vec2(-0.005, 0.007));
    vec2 slope = (r1.rg * 2.0 - 1.0) + (r2.gr * 2.0 - 1.0) * vec2(-0.6, 0.6);
    float height = (r1.b * 0.62 + r2.b * 0.38) * 2.0 - 1.0;

    // the wet paint: big soft blots, and smaller ones that the ripples push about
    const float wet = float(WATER_WASH) * 0.01;
    float blot = texture(ripples, at / 170.0 + frameTimeCounter * 0.0006).b - 0.5;
    float bleed = (texture(ripples, at / 37.0 + slope * 0.02 + blot * 0.3).b - 0.5) * calm;

    if (isEyeInWater == 1) { // from below: a bright window upward, paint at the sides
        float up = smoothstep(0.12, 0.62, dir.y);
        float crest = smoothstep(0.02, 0.45, height + bleed * wet * 0.5);
        vec3 paint = mix(mix(water1, water0, up * 0.6 + crest * 0.4), lightest, crest * crest * 0.55);
        return vec4(paint * lit, mix(0.90, float(SURFACE_BELOW) * 0.01, up) * (0.75 + 0.35 * crest));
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
    float d = (creature ? 1000.0 : max(down, path * 0.62)) * (24.0 / float(VEIL_END));
    float t = d < 4.0 ? d * 0.04 : d < 14.0 ? 0.16 + (d - 4.0) * 0.029 : d < 30.0 ? 0.45 + (d - 14.0) * 0.0219 : min(0.8 + (d - 30.0) * 0.0067, 1.0);
    float edge;
    t = wash(t - height * 0.04 * calm, 6.0, (blot * 1.5 + bleed * 0.9) * wet * smoothstep(0.0, 6.0, d), edge);
    vec3 ink = deepness(t) * (1.0 - edge * 0.10 * wet * calm) * (1.0 + (blot * 0.35 + bleed * 0.25) * wet);

    // the veil. It ends at exactly 1: what is below is gone, not just faint. Its edge runs like wet paint
    float run = creature ? 0.0 : (blot + bleed) * wet * 0.22;
    float veil = max(smoothstep(float(VEIL_START), float(VEIL_END), down), smoothstep(float(VEIL_START) * 1.5, float(VEIL_END) * 1.42, path));
    veil = clamp(veil + run * veil * (1.0 - veil) * 4.0, 0.0, 1.0);
    float cover = min((0.15 + 0.43 * smoothstep(0.0, 15.0, path)) * float(WATER_COVER) * 0.01, 0.95);
    // over a dark floor it is a little less turquoise, but never none: blocks side by side must not look cut off
    vec3 thin = creature ? water3 * 0.9 : mix(water3 * 0.9, ink, 0.55 + 0.45 * smoothstep(0.08, 0.45, floorLight));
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
        float glass = (0.02 + 0.70 * facing * facing * facing * facing * facing) * shine * open;
        color = mix(color, mix(fogColor, skyColor, smoothstep(0.0, 0.7, mirror.y)), glass);
        // light on the crests: a thin wash
        float crest = smoothstep(0.08, 0.50, height + bleed * 0.5) * calm * 0.16 * open * shine;
        // and the path of the sun or the moon: left white, like paper
        vec3 flat_ = normalize(mirror * vec3(1.0, 0.25, 1.0)), lamp = normalize(toLight * vec3(1.0, 0.25, 1.0));
        float g = pow(max(dot(mirror, toLight), 0.0), 90.0) * 0.32 + pow(max(dot(flat_, lamp), 0.0), 420.0) * 0.5;
        g *= (0.35 + 1.3 * smoothstep(-0.1, 0.35, height)) * smoothstep(-0.02, 0.10, toLight.y) * (1.0 - rainStrength) * open * shine;
        g = smoothstep(0.10, 0.55, g) * 0.52;
        color = mix(mix(color, water0, crest), lightest, g);
        alpha = max(alpha, max(glass, g));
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
    outColor = vec4(gameFog(color.rgb, fogDistance(seenPos)) * color.a, color.a);
    outGlow = vec4(0.0, 0.0, 0.0, color.a); // covers what glows behind it as much as it covers the rest
#if TEST_VIEW > 0
    outNote = vec4(viewDist, blockId == ID_WATER ? KIND_WATER : KIND_GLASS, 0.0, 1.0);
#endif
}
#endif
