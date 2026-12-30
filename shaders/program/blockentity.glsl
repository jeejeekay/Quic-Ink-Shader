// Things in blocks that move or change: chests, signs, and what is in tanks. Drawn the way the game does.
// It is only here so that lava in a tank glows: Oculus' stand-in can't say what is lit from within.
#include "/lib/common.glsl"
#ifdef GLOW_BLOCK_ENTITIES
// (Oculus only offers a switch that a program asks about; the switching is done in shaders.properties)
#endif

#ifdef VSH
in vec3 mc_Entity;
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;
uniform float frameTimeCounter;
uniform float sunAngle;
#include "/lib/palette.glsl"

flat out int fluid; // 1: water
flat out vec3 ink;
flat out vec3 accent;
flat out vec3 lightest;
out vec2 place;
out vec2 texcoord;
out vec2 lmcoord;
out vec4 tint;
out vec3 seenPos;
out float viewDist;

void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    gl_Position = ftransform();
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    tint = gl_Color;
    seenPos = mat3(gbufferModelViewInverse) * view.xyz;
    viewDist = -view.z;
    vec3 normal = gl_Normal * mat3(gbufferModelView), world = seenPos + cameraPosition;
    vec3 side = abs(normal);
    place = side.y > 0.7 ? world.xz : vec2(world.x + world.z, world.y);
    // Water in tanks and pipes: only its colour gives it away, the game's 3f76e4 however shaded
    vec3 pure = tint.rgb / max(max(tint.r, tint.g), max(tint.b, 0.01));
    fluid = distance(pure, vec3(0.276, 0.518, 1.0)) < 0.05 ? 1 : 0;
    ink = accent = lightest = vec3(0.0);
#ifdef WATER
    if (fluid == 1) {
        vec3 time = timeOfDay(sin(sunAngle * 6.2831853)), c0, c2, c3, other;
        waterColors(time, c0, ink, c2, c3);
        ink = mix(ink, c2, 0.35);
        waterAccents(time, other, accent);
        lightest = lightColor(time);
    }
#endif
    // Models (chests) are shaded by the game's two lamps. What is built like a block (fluids) has its
    // shade in the colour already; Oculus marks such corners with a block number, -1 for "none"
    if (mc_Entity.x > -0.5) {
#ifdef WORLD_NETHER
        const vec3 lampA = vec3(0.1617, 0.8085, -0.5659), lampB = vec3(-0.1617, -0.8085, 0.5659);
#else
        const vec3 lampA = vec3(0.1617, 0.8085, -0.5659), lampB = vec3(-0.1617, 0.8085, 0.5659);
#endif
        tint.rgb *= min(1.0, (max(0.0, dot(lampA, normal)) + max(0.0, dot(lampB, normal))) * 0.6 + 0.4);
    }
}
#endif

#ifdef FSH
#include "/lib/fog.glsl"
#include "/lib/glow.glsl"
uniform float frameTimeCounter;
#include "/lib/paint.glsl"
#include "/lib/lava.glsl"
uniform sampler2D gtexture;
uniform sampler2D lightmap;
uniform vec4 entityColor;

flat in int fluid;
flat in vec3 ink;
flat in vec3 accent;
flat in vec3 lightest;
in vec2 place;
in vec2 texcoord;
in vec2 lmcoord;
in vec4 tint;
in vec3 seenPos;
in float viewDist;

/* RENDERTARGETS: 0,4,6 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outNote;
layout(location = 2) out vec4 outGlow;

void main() {
    vec4 color = texture(gtexture, texcoord) * tint;
    color.rgb = mix(color.rgb, entityColor.rgb, entityColor.a);
    float glow = selfLit(lmcoord.x, color.rgb), dist = fogDistance(seenPos);
    vec3 shine = color.rgb * glow;
#ifdef WATER
    if (fluid == 1) { // the same paint as the sea, in small
        float time = frameTimeCounter;
        vec2 sway = vec2(sin(place.y * 5.0 + time * 1.3), sin(place.x * 4.0 - time * 1.1)) * 0.05;
        Strokes big = strokesAt(place + time * vec2(0.05, 0.03), sway, 3.4, time * 1.5, vec4(0.0, 2.0, 4.0, 1.0));
        Strokes small = strokesAt(place.yx + time * vec2(-0.04, 0.06), sway, 1.5, time * 2.0, vec4(3.0, 0.5, 5.0, 2.0));
        float thick = thickness(big, small, 1.1 * float(WATER_WASH) * 0.01);
        color.rgb = glaze(mix(ink, accent, big.wet.y * 0.35), thick);
        float lift = smoothstep(0.80, 0.83, small.hills.w);
        color = vec4(mix(color.rgb, lightest, lift * 0.55), clamp(0.55 + 0.22 * thick, 0.0, 0.92));
    }
#endif
#ifdef LAVA
    if (glow > 0.0 && color.r > 0.6 && color.b < color.r * 0.45 && color.a > 0.9 && fluid == 0) {
        color.rgb = liveLava(color.rgb, place * 3.0 + vec2(0.0, frameTimeCounter * 0.3), length(seenPos), 1.0, shine);
        color.rgb = mix(color.rgb, vec3(1.0, 0.55, 0.14), 0.25); // small and under glass: keep it bright
    }
#endif
    outGlow = vec4(shine * gameFogFade(dist) * color.a, color.a);
    color.rgb *= texture(lightmap, lmcoord).rgb;
    color.rgb = gameFog(color.rgb, dist);
    outColor = color;
    outNote = vec4(glow, KIND_BLOCK, viewDist, dot(color.rgb, vec3(0.33)));
}
#endif
