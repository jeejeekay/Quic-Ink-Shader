// See-through blocks. Water gets the ink look: turquoise over a bright floor, deeper and darker,
// and a veil that hides whatever sinks. All of it happens here, where the water is drawn, by reading
// the depth picture: no pass over the whole screen, so it costs only where there is water.
#include "/lib/common.glsl"
#include "/lib/palette.glsl"

#ifdef VSH
#include "/lib/turn.glsl"
in vec3 mc_Entity;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjection;
uniform float sunAngle;
uniform vec3 sunPosition;
uniform float rainStrength;
uniform float viewHeight;

out vec2 texcoord;
out vec2 lmcoord;
out vec4 tint;
out vec3 seenPos;
out float viewDist;
out float upward;
flat out int blockId;
flat out vec2 turn;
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
    turn = vec2(0.0);
    toLight = water0 = water1 = water2 = water3 = lightest = vec3(0.0);
#ifdef WATER
    if (blockId == ID_WATER) {
        turn = ditherTurn(gbufferModelViewInverse, gbufferProjection[1][1], viewHeight);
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
#include "/lib/dither.glsl"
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
flat in vec2 turn;
flat in vec3 toLight;
flat in vec3 water0;
flat in vec3 water1;
flat in vec3 water2;
flat in vec3 water3;
flat in vec3 lightest;

// Blended as "ONE ONE_MINUS_SRC_ALPHA": colours go out already multiplied by how much they cover
#if TEST_VIEW > 0
/* RENDERTARGETS: 0,5 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outNote;
#else
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;
#endif

vec3 deepness(float t) { return ramp4(water0, water1, water2, water3, t); }

vec4 inkWater() {
    float far = length(seenPos);
    vec3 dir = seenPos / far;
    float dot_ = dots(gl_FragCoord.xy, turn);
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

    if (isEyeInWater == 1) { // from below: bright and broken up
        float up = smoothstep(0.30, 0.72, dir.y);
        float s = shades(smoothstep(-0.05, 0.42, height) * 0.75 + up * 0.4 - 0.1, 5.0, dot_);
        return vec4(mix(mix(water1, water0, min(s * 2.0, 1.0)), lightest, max(s * 2.0 - 1.0, 0.0)) * lit, 0.92);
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

    // colour by depth. Turquoise is light that comes back from a bright floor, so a creature gets none
    float d = creature ? 1000.0 : max(down, path * 0.62);
    float t = d < 4.0 ? d * 0.04 : d < 14.0 ? 0.16 + (d - 4.0) * 0.029 : d < 30.0 ? 0.45 + (d - 14.0) * 0.0219 : min(0.8 + (d - 30.0) * 0.0067, 1.0);
    float cloudy = texture(ripples, at / 300.0).b;
    t += (0.5 - cloudy) * 0.22 * smoothstep(6.0, 40.0, d) - height * 0.05 * calm;
    vec3 ink = deepness(shades(t, 5.0, dot_));

    // the veil. It ends at exactly 1: what is below is gone, not just faint
    float veil = max(smoothstep(float(VEIL_START), float(VEIL_END), down), smoothstep(float(VEIL_START) * 1.5, float(VEIL_END) * 1.42, path));
    // no dots where something dark sinks into bright water: they would look like dirt
    float dirt = creature ? 1.0 : smoothstep(0.04, 0.16, dot(ink, vec3(0.33)) - floorLight);
    veil = mix(stipple(veil, dot_, CLEAN), veil, dirt);
    float cover = 0.20 + 0.46 * smoothstep(0.0, 14.0, path);
    vec3 thin = mix(water3 * 0.9, ink, 0.12 + 0.88 * smoothstep(0.12, 0.5, floorLight));
    float alpha = mix(cover, 1.0, veil);
    vec3 color = mix(thin * cover, ink, veil) / alpha * lit;

#if WATER_SHINE > 0
    if (upward > 0.5) {
        const float shine = float(WATER_SHINE) * 0.01;
        vec3 normal = normalize(vec3(-slope.x, 11.0 / max(calm, 0.12), -slope.y));
        vec3 mirror = reflect(dir, normal);
        mirror.y = abs(mirror.y);
        float open = smoothstep(0.55, 0.95, lmcoord.y);
        // the sky in the water, more of it the flatter you look
        float facing = 1.0 - clamp(-dir.y, 0.0, 1.0);
        float glass = 0.03 + 0.77 * facing * facing * facing * facing * facing;
        glass = shades(glass * shine * open, 7.0, dot_);
        color = mix(color, mix(fogColor, skyColor, smoothstep(0.0, 0.7, mirror.y)), glass);
        // light on the crests
        float crest = stipple(smoothstep(0.12, 0.42, height) * calm * 0.6, dot_, CLEAN_SOFT) * 0.28 * open * shine;
        // and the path of the sun or the moon
        vec3 flat_ = normalize(mirror * vec3(1.0, 0.25, 1.0)), lamp = normalize(toLight * vec3(1.0, 0.25, 1.0));
        float g = pow(max(dot(mirror, toLight), 0.0), 90.0) * 0.32 + pow(max(dot(flat_, lamp), 0.0), 420.0) * 0.5;
        g *= (0.35 + 1.3 * smoothstep(-0.1, 0.35, height)) * smoothstep(-0.02, 0.10, toLight.y) * (1.0 - rainStrength) * open * shine;
        g = stipple(min(g, 1.0), dot_, CLEAN_SOFT) * 0.75;
        color = mix(mix(color, water0, crest), lightest, g);
        alpha = max(alpha, max(glass, g));
    }
#endif
#ifdef WATER_FOAM
    if (upward > 0.5 && !creature && depth < 1.0) {
        float foam = smoothstep(0.55, 0.05, down) * (0.45 + 0.9 * smoothstep(0.35, 0.8, texture(ripples, at / 13.0 + frameTimeCounter * 0.004).a));
        foam = stipple(clamp((foam - 0.45) * 2.0, 0.0, 1.0), dot_, CLEAN) * 0.8;
        color = mix(color, lightest * lit * (0.45 + 0.55 * light), foam);
        alpha = max(alpha, foam);
    }
#endif
    return vec4(color, alpha);
}

void main() {
    vec4 color;
#ifdef WATER
    if (blockId == ID_WATER) color = inkWater();
    else
#endif
    color = texture(gtexture, texcoord) * tint * vec4(texture(lightmap, lmcoord).rgb, 1.0);
    outColor = vec4(gameFog(color.rgb, fogDistance(seenPos)) * color.a, color.a);
#if TEST_VIEW > 0
    outNote = vec4(viewDist, blockId == ID_WATER ? KIND_WATER : KIND_GLASS, 0.0, 1.0);
#endif
}
#endif
