#ifndef LIQUID_GLSL
#define LIQUID_GLSL 1
// Every liquid but the sea and lava, in one paint: what is in tanks and pipes, and pools of oil, fuel, acid and the
// like. Each is a body colour, a second pigment, the light on it, how well it covers and how much it glows.
#include "/lib/paint.glsl"
#include "/lib/dome.glsl"

// The colours of this hour and how the paint lies: the same for the whole sea, so worked out once per frame
// (shaders.properties, written by tools/build.py from lib/palette.glsl)
uniform vec3 seaInk0; // light to dark
uniform vec3 seaInk1;
uniform vec3 seaInk2;
uniform vec3 seaInk3;
uniform vec3 seaBleedA;
uniform vec3 seaBleedB;
uniform vec3 seaLight;

struct Liquid { vec3 ink; vec3 accent; vec3 light; float cover; float glow; };
Liquid liquidOf(int kind) {
    if (kind == LIQUID_OIL) return Liquid(vec3(0.085, 0.080, 0.100), vec3(0.25, 0.15, 0.34), vec3(0.56, 0.62, 0.74), 0.97, 0.0);
    if (kind == LIQUID_FUEL) return Liquid(vec3(0.84, 0.15, 0.15), vec3(1.00, 0.46, 0.18), vec3(1.00, 0.86, 0.64), 0.55, 0.0);
    if (kind == LIQUID_CRYO) return Liquid(vec3(0.38, 0.88, 0.94), vec3(0.58, 0.68, 1.00), vec3(0.96, 1.00, 1.00), 0.30, 0.0);
    if (kind == LIQUID_ACID) return Liquid(vec3(0.20, 0.76, 0.10), vec3(0.78, 0.90, 0.14), vec3(0.95, 1.00, 0.60), 0.80, 0.40);
    if (kind == LIQUID_SODA) return Liquid(vec3(0.48, 0.15, 0.68), vec3(0.88, 0.34, 0.72), vec3(0.98, 0.82, 1.00), 0.55, 0.0);
    if (kind == LIQUID_GAS) return Liquid(vec3(0.68, 0.84, 0.95), vec3(0.84, 0.90, 1.00), vec3(1.00), -0.50, 0.0);
    if (kind == LIQUID_VOID) return Liquid(vec3(0.12, 0.07, 0.21), vec3(0.34, 0.17, 0.58), vec3(0.66, 0.50, 0.95), 0.40, 0.0);
    return Liquid(mix(mix(seaInk1, seaInk2, 0.35), vec3(0.24, 0.66, 0.84), 0.40), seaBleedB, seaLight, 0.0, 0.0); // water. A tank is a lamp for its own colour, by night too
}

// Where the paint of a tank is looked up: every place in the room has its place on the dome, so strokes run on round
// every edge and corner, top, sides and the far side seen through the glass, and never lie squashed on one of them
vec4 tankHills(vec3 world, float time) {
    world += 0.42 * sin(world.zxy * 1.45 + vec3(0.0, 2.0, 4.0)); // bent, or a wide tank shows its strokes mirrored
    vec3 at = world * 1.7 + vec3(sin(world.y * 2.1 + time * 0.9) * 0.10, time * 0.24, sin(world.x * 1.8 - time * 0.8) * 0.10);
    return domeAt(vec3(cos(at.x), cos(at.y + 1.0), 1.55 + cos(at.z + 2.0)));
}

// hills: a look at a stroke map. soft: how soft the edges are
vec4 liquidPaint(Liquid l, vec4 hills, float soft, float time) {
    Strokes big = strokesOf(hills, strokeLevel(time * 1.2, vec4(0.0, 2.0, 4.0, 1.0)), soft), small = strokesOf(hills.wzxy, vec4(0.74, 0.70, 0.78, 0.80), soft);
    float thick = thickness(big, small, 1.1 * float(WATER_WASH) * 0.01, 0.9), lift = smoothstep(0.88 - soft, 0.88 + soft, hills.z);
    vec3 color = mix(glazeFast(mix(l.ink, l.accent, big.wet.y * 0.45), thick), l.light, lift * 0.55);
    return vec4(color, clamp(mix(0.66 + 0.20 * thick, 1.0, l.cover), 0.0, 0.98));
}

// The pale line where a liquid meets a wall, and the pooled colour behind it. d: blocks from the wall. ragged: 0 to 1
void liquidRim(inout vec4 c, Liquid l, float d, float wide, float ragged, float soft) {
    wide *= 0.75 + 0.5 * ragged;
    float pale = 1.0 - smoothstep(wide - soft, wide + soft, d), pool = (1.0 - pale) * (1.0 - smoothstep(wide, wide * 1.8, d));
    c.rgb = mix(mix(c.rgb, l.ink * 0.72, pool * 0.5), mix(l.light, vec3(1.0), 0.45), pale * 0.85);
    c.a = max(c.a, max(pale * 0.92, pool * 0.6));
}
// How far a place is from the nearest wall of its tank. p: where in the block. wall: 1 where there is one, west, east,
// north, south. Tanks hold their liquid a sixteenth in from the block's edge (Create's a hair more)
float tankEdge(vec2 p, vec4 wall) {
    vec4 d = vec4(p.x, 1.0 - p.x, p.y, 1.0 - p.y) - 0.066 + (1.0 - step(0.5, wall)) * 9.0;
    return max(min(min(d.x, d.y), min(d.z, d.w)), 0.0);
}
#endif
