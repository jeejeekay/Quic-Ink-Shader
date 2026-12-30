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

void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    gl_Position = ftransform(); // the same sum as the stand-ins use, or layers on a mob flicker
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    tint = gl_Color;
    seenPos = (gbufferModelViewInverse * view).xyz;
    // the game's two lamps. Things without sides (text, particles, lightning) all have this one normal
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
    bendWorld(seenPos, view, gl_Position);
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

/* DRAWBUFFERS:0 */
void main() {
    vec4 color = texture(gtexture, texcoord) * tint;
    color.rgb = mix(color.rgb, entityColor.rgb, entityColor.a);
    color.rgb *= texture(lightmap, lmcoord).rgb;
    color.rgb = gameFog(color.rgb, fogDistance(seenPos), seenPos);
    gl_FragData[0] = color; // written this way, Oculus adds the right test for empty pixels to each kind
}
#endif
