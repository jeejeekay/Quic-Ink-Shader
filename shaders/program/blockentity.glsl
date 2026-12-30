// Things in blocks that move or change: chests, signs, and what is in tanks. Drawn the way the game does.
// It is only here so that lava in a tank glows: Oculus' stand-in can't say what is lit from within.
#include "/lib/common.glsl"
#ifdef GLOW_BLOCK_ENTITIES
// (Oculus only offers a switch that a program asks about; the switching is done in shaders.properties)
#endif

#ifdef VSH
#include "/lib/held.glsl"
in vec3 mc_Entity;
uniform mat4 gbufferModelViewInverse;
#include "/lib/palette.glsl"
#include "/lib/paper.glsl"

flat out int fluid; // 1: water
flat out vec3 ink;
flat out vec3 accent;
flat out vec3 lightest;
out vec2 place;
out vec3 onDome;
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
    seenPos = (gbufferModelViewInverse * view).xyz; // whole matrix: the bobbing of a walk is a shift, too
    vec3 normal = gl_Normal * mat3(gbufferModelView), world = seenPos + cameraPosition;
    place = lavaFlow(paperAt(world) * 3.0, frameTimeCounter);
    onDome = world;
    lmcoord.x = withHeld(lmcoord.x, seenPos);
    bendWorld(seenPos, view, gl_Position);
    viewDist = -view.z;
    // Water in tanks and pipes: only its colour gives it away, the game's 3f76e4 however shaded
    vec3 pure = tint.rgb / max(max(tint.r, tint.g), max(tint.b, 0.01));
    fluid = distance(pure, vec3(0.276, 0.518, 1.0)) < 0.05 ? 1 : 0;
    ink = accent = lightest = vec3(0.0);
#ifdef WATER
    if (fluid == 1) {
        vec4 time = timeOfDay(sunAngle);
        vec3 c0, c2, c3, other;
        waterColors(time, c0, ink, c2, c3);
        ink = mix(mix(ink, c2, 0.35), vec3(0.24, 0.66, 0.84), 0.40); // a tank is a lamp for its own colour, by night too
        waterAccents(time, other, accent);
        lightest = lightColor(time);
    }
#endif
    // Models (chests) are shaded by the game's two lamps. What is built like a block (fluids) has its
    // shade in the colour already; Oculus marks such corners with a block number, -1 for "none"
    if (mc_Entity.x < -0.5) tint = vec4(tint.rgb * tint.a, 1.0);
    else {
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
#include "/lib/paint.glsl"
#include "/lib/palette.glsl"
#include "/lib/lava.glsl"
#include "/lib/dome.glsl"
uniform sampler2D gtexture;
uniform sampler2D lightmap;
uniform vec4 entityColor;
uniform float alphaTestRef;

flat in int fluid;
flat in vec3 ink;
flat in vec3 accent;
flat in vec3 lightest;
in vec2 place;
in vec3 onDome;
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
    vec4 color = texture(gtexture, texcoord);
    if (color.a * tint.a <= alphaTestRef) discard; // cut-out pictures, such as chains: nobody else drops the empty pixels
    // what it is must not depend on which side is in the shade
    float shade = max(tint.r, max(tint.g, tint.b));
    vec3 pure = color.rgb * tint.rgb / max(shade, 0.01);
    color *= tint;
    color.rgb = mix(color.rgb, entityColor.rgb, entityColor.a);
    float glow = selfLit(lmcoord.x, pure), dist = fogDistance(seenPos);
    vec3 shine = color.rgb * glow;
#ifdef WATER
    if (fluid == 1) { // the same paint as the sea, in small
        // Every place in the room has its place on the dome, so strokes run on round every edge and corner,
        // top, sides and the far side seen through the glass, and never lie squashed on one of them
        float time = frameTimeCounter;
        vec3 at = onDome * 1.7 + vec3(sin(onDome.y * 2.1 + time * 0.9) * 0.10, time * 0.24, sin(onDome.x * 1.8 - time * 0.8) * 0.10);
        vec4 hills = domeAt(vec3(cos(at.x), cos(at.y + 1.0), 1.55 + cos(at.z + 2.0)));
        float soft = clamp(viewDist * 0.0025, 0.012, 0.20);
        Strokes big = strokesOf(hills, strokeLevel(time * 1.2, vec4(0.0, 2.0, 4.0, 1.0)), soft), small = strokesOf(hills.wzxy, vec4(0.74, 0.70, 0.78, 0.80), soft);
        float thick = thickness(big, small, 1.1 * float(WATER_WASH) * 0.01, 0.9);
        color.rgb = glazeFast(mix(ink, accent, big.wet.y * 0.45), thick);
        float lift = smoothstep(0.88 - soft, 0.88 + soft, hills.z);
        color = vec4(mix(color.rgb, lightest, lift * 0.55), clamp(0.66 + 0.20 * thick, 0.0, 0.94));
    }
#endif
#ifdef LAVA
    if (lmcoord.x > 0.955 && pure.r > 0.6 && pure.b < pure.r * 0.45 && color.a > 0.9 && fluid == 0) {
        color.rgb = liveLava(pure, place, length(seenPos), shine);
        glow = 1.0;
        color.rgb = mix(color.rgb, vec3(1.0, 0.55, 0.14), 0.25) * mix(1.0, shade, 0.35); // small and under glass: keep it bright
    }
#endif
    outGlow = vec4(shine * gameFogFade(dist) * color.a, color.a);
    color.rgb *= texture(lightmap, lmcoord).rgb;
    color.rgb = gameFog(color.rgb, dist, seenPos);
    outColor = color;
    outNote = vec4(glow, KIND_BLOCK, viewDist, dot(color.rgb, vec3(0.33)));
}
#endif
