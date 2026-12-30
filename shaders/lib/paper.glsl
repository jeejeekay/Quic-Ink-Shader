// Where something is on the paper. The paper is laid slantwise through the world, so a stroke runs on
// over every edge, from the top of a tank down its side. Never leave out the walk's bobbing in world:
// strokes belong to the world, not to whoever looks at it
#define PAPER vec2(0.75, 0.60)
vec2 paperAt(vec3 world) { return world.xz + world.y * PAPER; }
// Moves the paint downhill: tops drift, sides run down, and both still fit together
vec2 downhill(float time, float speed) { return PAPER * time * speed; }
