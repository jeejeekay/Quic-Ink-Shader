// The world bends away like a ball: land sinks behind the horizon instead of ending where the game stops
// drawing. It is flat for the first 64 blocks, so everything you build, hit or fight stays exactly where it
// is. Blocks, water, Create, mobs, items and particles all bend alike.
// Not more than about 48 without a reason: the game leaves out what it thinks is off the screen, and it
// doesn't know about the bend.
#if CURVE > 0
#if defined WORLD_OVERWORLD || defined WORLD_MOON || defined WORLD_MARS || defined WORLD_VENUS || defined WORLD_MERCURY || defined WORLD_GLACIO
#define CURVED
#endif
#endif
#define CURVE_FLAT 64.0
#ifdef WORLD_OVERWORLD
#define GROUND 63.0 // about where the land lies: the sea
#else
#define GROUND 70.0
#endif

#ifdef VSH
// pos: seen from the camera, not turned. view and clip: the same place, further on
void bendWorld(inout vec3 pos, inout vec4 view, inout vec4 clip) {
#ifdef CURVED
    float d = max(length(pos.xz) - CURVE_FLAT, 0.0) / max(far - CURVE_FLAT, 64.0);
    if (d <= 0.0) return; // to the last digit where the game would put it
    d *= d * float(CURVE);
    vec3 down = gbufferModelView[1].xyz * d;
    pos.y -= d;
    view.xyz -= down;
    clip -= gbufferProjection * vec4(down, 0.0);
#endif
}
#endif

uniform float steadyHeight; // see shaders.properties
#define STEADY (steadyHeight == 0.0 ? cameraPosition.y : steadyHeight) // (should a loader not know it)
// How far below level the horizon lies, as the sine of the angle: more the higher you are
float horizonDip() {
#if defined WORLD_OVERWORLD || defined WORLD_MOON || defined WORLD_MARS || defined WORLD_VENUS || defined WORLD_MERCURY || defined WORLD_GLACIO
    float h = max(STEADY - GROUND, 0.0), wide = max(far - CURVE_FLAT, 64.0), q = max(float(CURVE), 0.5) / (wide * wide);
    float d = clamp(sqrt(h / q + CURVE_FLAT * CURVE_FLAT), CURVE_FLAT, max(far, CURVE_FLAT + 1.0)), slope = (h + q * (d - CURVE_FLAT) * (d - CURVE_FLAT)) / d;
    return slope / sqrt(1.0 + slope * slope);
#else
    return 0.0;
#endif
}
// The sky is painted for someone on the ground. From high up it is stretched down to where the horizon is
vec3 lifted(vec3 dir, float dip) {
    float up = (dir.y + dip) / (1.0 + dip);
    return vec3(dir.xz * sqrt(max(1.0 - up * up, 0.0) / max(1.0 - dir.y * dir.y, 0.0001)), up).xzy;
}
