#include "/lib/settings.glsl"

// ---- Buffers -------------------------------------------------------------------------------
// colortex0  the picture. (4 and 5 because programs that draw the world can't read 0 to 3)
// colortex4  what is there: r glow, g kind (KIND_...), b how bright it is. Blocks and Create write it; mobs,
//            items and hands wipe it out, so that the water knows them from blocks (creatures get no turquoise)
// colortex5  the water's surface and other see-through blocks: r distance, g kind. Only for the test view
// colortex6  the light of what glows, in its own colours. Water in front of it takes away as much as it covers
// colortex7  the same at a quarter of the size
// colortex8  the halo, at an eighth of the size
/*
const int colortex0Format = RGBA8;
const int colortex4Format = RGBA8;
const int colortex5Format = RGBA16F;
const int colortex6Format = R11F_G11F_B10F; // a laser is many times brighter than a lamp
const int colortex7Format = R11F_G11F_B10F;
const int colortex8Format = R11F_G11F_B10F;
*/
const vec4 colortex4ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const vec4 colortex5ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const vec4 colortex6ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const bool colortex7Clear = false; // written in full every frame
const bool colortex8Clear = false;

#define KIND_NONE 0.0
#define KIND_BLOCK 0.5
#define KIND_THIN 0.6 // blocks with holes: leaves, plants, bars. No ink on them
#define KIND_CREATE 1.0
#define KIND_WATER 1.0
// The block that the surface of the overworld's sea lies in (Quicreate: water from the bottom up to here). Foam and the sea's deep
// colour are only at this height; still water above it has the pale look of a stream. No other world has foam (Jake: "the foam
// is for oceans"): the planets have only ponds
#ifdef WORLD_OVERWORLD
#define SEA_Y 62
#ifdef WATER_EDGE
#define SEA_FOAM
#endif
#endif
#define KIND_GLASS 2.0

// ids in block.properties
#define ID_WATER 10001 // sources. + 1 to 7: streams, ever weaker. + 8: what falls
#define isWater(id) (id >= ID_WATER && id <= ID_WATER + 8)
#define ID_GLOW 10010
#define ID_LAVA 10011
#define ID_GRASS 10012
#define ID_LIQUIDS 10020 // and up: + LIQUID_...
#define ID_TANK_PIPE 10040 // the glass pipes of Ore Fish Farm
#define ID_TANK 10100 // and up: its fish tanks. + 16 lava, + 32 void; + 1 2 4 8 joined to a tank in the north, east, south, west

#define LIQUID_WATER 0
#define LIQUID_OIL 1
#define LIQUID_FUEL 2
#define LIQUID_CRYO 3
#define LIQUID_ACID 4
#define LIQUID_SODA 5
#define LIQUID_GAS 6
#define LIQUID_VOID 7
#define LIQUID_LAVA 8
#define ACID_GLOW 0.30

bool near(float a, float b) { return abs(a - b) < 0.2; }

// a note's distance fits the depth picture (half floats are good to about 0.1 %)
bool sameSpot(float note, float real) { return note > 0.0 && abs(note - real) < 0.02 + 0.005 * real; }

// What many files want to know from the game, in one place
uniform vec3 fogColor;
uniform float fogStart;
uniform float fogEnd;
uniform int fogShape;
uniform float far;
uniform vec3 cameraPosition;
uniform float frameTimeCounter;
uniform float sunAngle;
uniform float rainStrength;
uniform float thunderStrength;
uniform mat4 gbufferModelView;
uniform mat4 gbufferProjection;
uniform float blindness;
uniform float darknessFactor;
uniform int isEyeInWater;
uniform ivec2 eyeBrightnessSmooth;

#include "/lib/curve.glsl"
