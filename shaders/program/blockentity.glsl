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
#include "/lib/paper.glsl"
in vec4 mc_midTexCoord;
uniform sampler2D gtexture;

flat out int fluid; // -1, or a LIQUID_...
out vec4 brink; // on top of a liquid: at which sides the tank ends, west, east, north, south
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
    // (Ad Astra's liquids are the water's picture in a colour of their own, too)
    fluid = distance(pure, vec3(0.276, 0.518, 1.0)) < 0.05 ? LIQUID_WATER : -1;
    brink = vec4(0.0);
    if (mc_Entity.x < -0.5) { // built like a block: nothing but liquids
        if (distance(pure, vec3(1.0, 0.179, 0.188)) < 0.05) fluid = LIQUID_FUEL;
        else if (distance(pure, vec3(0.424, 1.0, 0.980)) < 0.05) fluid = LIQUID_CRYO;
        else if (distance(pure, vec3(0.571, 0.863, 1.0)) < 0.05 || distance(pure, vec3(0.908, 0.958, 1.0)) < 0.04) fluid = LIQUID_GAS;
        else if (distance(pure, vec3(0.948, 1.0, 0.931)) < 0.04 && tint.g < 0.26) fluid = LIQUID_OIL;
        else if (distance(pure, vec3(1.0)) < 0.02) { // those of Alex's Caves have pictures: ask the smallest copy
            vec3 all = textureLod(gtexture, mc_midTexCoord.xy, 4.0).rgb;
            if (distance(all, vec3(0.106, 0.761, 0.047)) < 0.12) fluid = LIQUID_ACID;
            if (distance(all, vec3(0.408, 0.075, 0.596)) < 0.12) fluid = LIQUID_SODA;
        }
#ifdef WATER_EDGE
        // Corners a hair in from the edge of a block lie at the wall of a tank; those between two blocks of a wide
        // tank lie right on it
        if (normal.y > 0.9) {
            vec2 f = fract(world.xz), wall = step(abs(abs(f - 0.5) - 0.4336), vec2(0.012)), low = step(f, vec2(0.5));
            brink = vec4(wall.x * low.x, wall.x * (1.0 - low.x), wall.y * low.y, wall.y * (1.0 - low.y));
        }
#endif
    }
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
#include "/lib/liquid.glsl"
#include "/lib/palette.glsl"
#include "/lib/lava.glsl"
uniform sampler2D gtexture;
uniform sampler2D lightmap;
uniform vec4 entityColor;
uniform float alphaTestRef;

flat in int fluid;
in vec4 brink;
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
    bool molten = false;
#ifdef LAVA
    molten = lmcoord.x > 0.955 && pure.r > 0.6 && pure.b < pure.r * 0.45 && color.a > 0.9 && fluid < 0;
    if (molten) {
        color.rgb = liveLava(pure, place, length(seenPos), shine);
        glow = 1.0;
        color.rgb = mix(color.rgb, vec3(1.0, 0.55, 0.14), 0.25) * mix(1.0, shade, 0.35); // small and under glass: keep it bright
    }
#endif
#ifdef LIVING_LIQUIDS
    bool painted = fluid >= 0;
#else
    bool painted = fluid == LIQUID_WATER;
#endif
#ifndef WATER
    painted = false;
#endif
    if (painted) { // the same paint as the sea, in small
        Liquid l = liquidOf(fluid);
        vec4 hills = tankHills(onDome, frameTimeCounter);
        color = liquidPaint(l, hills, clamp(viewDist * 0.0025, 0.012, 0.20), frameTimeCounter);
        glow = l.glow;
        if (fluid == LIQUID_WATER && brink.x + brink.y + brink.z + brink.w > 0.0) liquidRim(color, l, tankEdge(fract(onDome.xz), brink), 0.075, hills.w, 0.006 + viewDist * 0.0012);
        shine = color.rgb * glow;
    } else if (fluid == LIQUID_ACID) {
        glow = ACID_GLOW;
        shine = color.rgb * glow;
    }
    outGlow = vec4(shine * gameFogFade(dist) * color.a, color.a);
    color.rgb *= max(texture(lightmap, lmcoord).rgb, vec3(painted ? glow * 1.4 : 0.0)); // acid is lit from within
    color.rgb = gameFog(color.rgb, dist, seenPos);
    outColor = color;
    outNote = vec4(glow, gameFogFade(dist) < 0.25 ? KIND_THIN : KIND_BLOCK, dot(color.rgb, vec3(0.33)), 1.0);
}
#endif
