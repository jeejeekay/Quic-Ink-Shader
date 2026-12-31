// Mobs, bosses, players, items, boats, name tags and particles. They look exactly as in the game; they are only
// here so that they sink with the bent world, get the painted haze, and the light of a torch in the hand.
// They wipe out the note of the block behind them, and its glow, as much as they cover.
#include "/lib/common.glsl"

#ifdef VSH
#include "/lib/held.glsl"
#if defined LIGHTNING && !defined HAND && !defined PARTICLES
uniform vec4 lightningBoltPosition;
flat out float bolt;
#endif
uniform mat4 gbufferModelViewInverse;
out vec2 texcoord;
out vec2 lmcoord;
out vec4 tint;
out vec3 seenPos;
#ifdef HAND
flat out float lamp; // how brightly the thing in this hand shines, 0 to 1
#elif defined GLOW_BEAMS
flat out float full;
#endif

void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    gl_Position = ftransform(); // the same sum as the stand-ins use, or layers on a mob flicker
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    tint = gl_Color;
    seenPos = (gbufferModelViewInverse * view).xyz;
    // the game's two lamps. Things without sides (text, particles, lightning) all have this one normal
#ifdef HAND
    // HAND: your own hands. A lamp in one of them lights both, and shines itself
    lamp = 0.0;
#ifdef HELD_LIGHT
    // which hand: by its side of the screen, with room for a swing across the middle
    float middle = heldBlockLightValue2 == 0 ? -0.4 : heldBlockLightValue == 0 ? 0.4 : 0.0;
    lamp = float(view.x > middle ? heldBlockLightValue : heldBlockLightValue2) / 15.0;
#endif
#endif
    if (gl_Normal != vec3(0.0, 0.0, 1.0)) {
#ifdef WORLD_NETHER
        const vec3 lampA = vec3(0.1617, 0.8085, -0.5659), lampB = vec3(-0.1617, -0.8085, 0.5659);
#else
        const vec3 lampA = vec3(0.1617, 0.8085, -0.5659), lampB = vec3(-0.1617, 0.8085, 0.5659);
#endif
        vec3 normal = gl_Normal * mat3(gbufferModelView);
        tint.rgb *= min(1.0, (max(0.0, dot(lampA, normal)) + max(0.0, dot(lampB, normal))) * 0.6 + 0.4);
    }
#ifdef GLOW_BEAMS
    // (Oculus only offers a switch that a program asks about in this way)
#endif
#if !defined HAND && defined GLOW_BEAMS
    // Light 15 means "at full brightness": beams, warnings, sparks, flames (and whoever stands in fire)
    full = step(239.0, gl_MultiTexCoord1.x);
#ifndef PARTICLES
    if (gl_Normal == vec3(0.0, 0.0, 1.0)) full *= 0.35; // warnings on the ground: large, and they must stay easy to read
#endif
#endif
#if defined LIGHTNING && !defined HAND && !defined PARTICLES
    // a bolt of lightning is known by its colour, always the same (it has no picture and no light of its own)
    bolt = lightningBoltPosition.w > 0.5 && all(lessThan(abs(gl_Color - vec4(0.45, 0.45, 0.50, 0.30)), vec4(0.004))) ? 1.0 : 0.0;
#endif
    lmcoord.x = withHeld(lmcoord.x, seenPos);
#ifndef HAND
    bendWorld(seenPos, view, gl_Position);
#endif
}
#endif

#ifdef FSH
#include "/lib/fog.glsl"
uniform sampler2D gtexture;
uniform sampler2D lightmap;
uniform vec4 entityColor; // red when hurt, white when a creeper swells
in vec2 texcoord;
in vec2 lmcoord;
in vec4 tint;
in vec3 seenPos;

#include "/lib/glow.glsl"
#ifdef HAND
flat in float lamp;
#elif defined GLOW_BEAMS
flat in float full;
#endif
#if defined LIGHTNING && !defined HAND && !defined PARTICLES
flat in float bolt;
#endif
/* DRAWBUFFERS:046 */
void main() {
#if defined LIGHTNING && !defined HAND && !defined PARTICLES
    if (bolt > 0.5) {
        gl_FragData[2] = vec4(vec3(0.62, 0.60, 1.0) * 3.0 * tint.a * gameFogFade(fogDistance(seenPos)), tint.a);
        gl_FragData[1] = vec4(0.0, 0.0, 0.0, tint.a);
        gl_FragData[0] = tint;
        return;
    }
#endif
    vec4 color = texture(gtexture, texcoord);
#ifdef HAND
    // Items have their pictures on the big sheet of all blocks and items, arms and maps don't
    float shines = lamp > 0.0 && textureSize(gtexture, 0).x >= 1024 ? lamp : 0.0;
    vec3 pure = color.rgb;
#endif
    color *= tint;
    color.rgb = mix(color.rgb, entityColor.rgb, entityColor.a);
#if !defined HAND && defined GLOW_BEAMS
    vec3 shine = vec3(0.0);
    if (full > 0.0) {
        // Quicreate's beams and orbs are built of plain white squares in a colour: all of them glows. Of other things
        // only what is bright and has a colour, or smoke, name tags and white mobs would
        float most = max(color.r, max(color.g, color.b)), least = min(color.r, min(color.g, color.b));
        // A laser is far brighter than any lamp; you know it by its strong colour (jets of water are paler)
        float power = 0.85 * most * (1.0 + step(0.575, 1.0 - least / max(most, 0.01)) * float(BEAM_STRENGTH) * 0.10);
        shine = color.rgb * full * color.a * (textureSize(gtexture, 0).x <= 8 ? power : 0.9 * glowOf(color.rgb) * smoothstep(0.20, 0.55, 1.0 - least / max(most, 0.01)));
    }
#endif
#if defined PARTICLES && defined RAIN_DROPS
    // the game's splashes: untinted, in a hard blue of their own. In the rain they get the pale paint of our drops
    if (rainStrength > 0.05 && tint.g > 0.95 && tint.r > 0.95 && color.b > 0.55 && color.r < 0.45 && color.b - color.r > 0.35) color.rgb = mix(vec3(0.80, 0.91, 1.12), vec3(1.0), color.g * 0.6);
#endif
    color.rgb *= texture(lightmap, lmcoord).rgb;
    color.rgb = gameFog(color.rgb, fogDistance(seenPos), seenPos);
#ifdef HAND
    // a lamp is lit from within: no side of it lies in the shade
    color.rgb = mix(color.rgb, max(color.rgb, pure * 1.08), smoothstep(0.0, 0.7, shines));
    gl_FragData[2] = vec4(pure * glowOf(pure) * shines * 0.7, color.a);
#elif defined GLOW_BEAMS
    gl_FragData[2] = vec4(shine * gameFogFade(fogDistance(seenPos)), color.a);
#else
    gl_FragData[2] = vec4(0.0, 0.0, 0.0, color.a);
#endif
    gl_FragData[1] = vec4(0.0, 0.0, 0.0, color.a);
    gl_FragData[0] = color; // written this way, Oculus adds the right test for empty pixels to each kind
}
#endif
