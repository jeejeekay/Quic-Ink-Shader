#ifndef PAPER_GLSL
#define PAPER_GLSL 1
// Where something is on the paper. The paper is laid slantwise through the world, so a stroke runs on
// over every edge, from the top of a tank down its side. Never leave out the walk's bobbing in world:
// strokes belong to the world, not to whoever looks at it
#define PAPER vec2(0.75, 0.60)
vec2 paperAt(vec3 world) { return world.xz + world.y * PAPER; }
// Moves the paint downhill: tops drift, sides run down, and both still fit together
vec2 downhill(float time, float speed) { return PAPER * time * speed; }
// At which height the maps are cut: it rises and falls slowly, so strokes spread and shrink. The same for
// the whole picture: big surfaces work it out per corner
vec4 strokeLevel(float time, vec4 phase) { return 0.53 + 0.09 * sin(time * vec4(0.41, 0.33, 0.37, 0.29) + phase); }
// The current in lava. Worked out per corner
vec2 lavaFlow(vec2 at, float time) {
    time *= float(GLOW_LIFE) * 0.01;
    return at + vec2(sin(at.y * 0.55 + time * 0.50) + sin(at.x * 0.31 - time * 0.37), cos(at.x * 0.48 - time * 0.43) + sin(at.y * 0.27 + time * 0.31)) * 0.55 + downhill(time, 0.38);
}
#endif
