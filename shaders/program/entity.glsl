// Mobs, bosses, players, items, boats, name tags and particles. They look exactly as in the game; they are only
// here so that they sink with the bent world, get the painted haze, and the light of a torch in the hand.
// They leave no note: that is how the water knows them (creatures get no turquoise).
#include "/lib/common.glsl"

#ifdef VSH
#include "/lib/held.glsl"
uniform mat4 gbufferModelViewInverse;
out vec2 texcoord;
out vec2 lmcoord;
out vec4 tint;
out vec3 seenPos;
#ifdef HAND
flat out float lamp; // how brightly the thing in this hand shines, 0 to 1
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

#ifdef HAND
#include "/lib/glow.glsl"
flat in float lamp;
/* DRAWBUFFERS:046 */
#else
/* DRAWBUFFERS:0 */
#endif
void main() {
    vec4 color = texture(gtexture, texcoord);
#ifdef HAND
    // Items have their pictures on the big sheet of all blocks and items, arms and maps don't
    float shines = lamp > 0.0 && textureSize(gtexture, 0).x >= 1024 ? lamp : 0.0;
    vec3 pure = color.rgb;
#endif
    color *= tint;
    color.rgb = mix(color.rgb, entityColor.rgb, entityColor.a);
    color.rgb *= texture(lightmap, lmcoord).rgb;
    color.rgb = gameFog(color.rgb, fogDistance(seenPos), seenPos);
#ifdef HAND
    // a lamp is lit from within: no side of it lies in the shade
    color.rgb = mix(color.rgb, max(color.rgb, pure * 1.08), smoothstep(0.0, 0.7, shines));
    float dist = gbufferProjection[3][2] / (gl_FragCoord.z * 2.0 - 1.0 + gbufferProjection[2][2]);
    gl_FragData[1] = vec4(0.0, KIND_NONE, dist, 0.0);
    gl_FragData[2] = vec4(pure * glowOf(pure) * shines * 0.7, 1.0);
#endif
    gl_FragData[0] = color; // written this way, Oculus adds the right test for empty pixels to each kind
}
#endif
