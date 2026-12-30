#include "/lib/settings.glsl"

// ---- Buffers -------------------------------------------------------------------------------
// colortex0  the picture. (4 and 5 because programs that draw the world can't read 0 to 3)
// colortex4  what is there, written by blocks, Create and glowing layers:
//              r glow, g kind, b distance along the view, a how bright the block is
//            Everything else (mobs, items, bosses) is drawn by Oculus' own stand-ins, which look
//            like the game and don't write here. A note counts only if its distance fits what
//            the depth picture says, so whatever stands in front of a block never takes its note.
// colortex5  the water's surface and other see-through blocks: r distance, g kind. Only for the test view
/*
const int colortex0Format = RGBA8;
const int colortex4Format = RGBA16F;
const int colortex5Format = RGBA16F;
*/
const vec4 colortex4ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const vec4 colortex5ClearColor = vec4(0.0, 0.0, 0.0, 0.0);

#define KIND_NONE 0.0
#define KIND_BLOCK 1.0
#define KIND_CREATE 2.0
#define KIND_WATER 1.0
#define KIND_GLASS 2.0

// ids in block.properties
#define ID_WATER 10001
#define ID_GLOW 10010

bool near(float a, float b) { return abs(a - b) < 0.5; }

// a note's distance fits the depth picture (half floats are good to about 0.1 %)
bool sameSpot(float note, float real) { return note > 0.0 && abs(note - real) < 0.02 + 0.005 * real; }
