// Every setting of the pack lives here, so that the settings screen finds it in one place.

// ---- Water
#define WATER // The ink water. Off: the water of the game
#define VEIL_START 16 // [2 4 6 8 10 12 16 20 24 32]
#define VEIL_END 32 // [12 16 20 24 28 32 40 48 64 96]
#define DIVE_SIGHT 80 // [24 32 40 50 64 80 96 128]
#define WATER_COVER 100 // [0 25 50 75 100 125 150 175 200]
#define SURFACE_BELOW 60 // [0 10 20 30 40 50 60 70 80 90 100]
#define WATER_EDGE // A pale, soft line where water meets blocks or ends in the air, and round the top of it in tanks
#define WATER_WASH 75 // [0 25 50 75 100 125 150 200]
#define WATER_SHINE 125 // [0 25 50 75 100 125 150]
#define SUN_SHINE 150 // [0 25 50 75 100 125 150 175 200]
#define WHITE_SHINE 50 // [0 25 50 75 100 125 150]
#define WATER_BIOME 100 // [0 10 20 25 30 40 50 60 70 80 90 100]

// ---- Sky
#define SKY // Painted skies: the overworld, the Moon, the orbits
#define SKY_WASH 100 // [0 25 50 75 100 125 150 200]
#define CLOUDS // Coloured brush strokes for clouds. Need the painted sky
#define CLOUD_AMOUNT 100 // [40 60 80 100 120 140 160]
#define CURVE 32 // [0 16 24 32 40 48 64 96 128]
#define MIST 100 // [0 25 50 75 100 125 150 200]
#define SUN_SIZE 100 // [50 75 100 125 150 175]

// ---- Weather
#define PAINTED_RAIN // Rain as thin strokes of paint that lean with the wind
#define PAINTED_SNOW // Snow as dabs of white that sway as they fall
#define RAIN_RINGS // Rings on the water where drops land
#define WET_GROUND // Blocks under the open sky get darker and glossy in the rain, and dry slowly
#define SNOW_LIGHT // A pale, cool sky and whiter mist when it snows
#define FROST // White settles on grass and leaves the longer it snows, and melts again
#define LIGHTNING // Lightning lights up the clouds round it, and the bolt has a halo
#define STORM_SKY // Darker, violet clouds in a thunderstorm
#define RAINBOW // A rainbow for a minute or two after the rain

// ---- Blocks
#define BLOCK_LIGHT // Soft light: shaded sides are lighter, sun and shade differ by colour
#define INK_EDGES 25 // [0 25 50 75 100 125]

// ---- Glow
#define GLOW // A soft halo round everything that glows
#define GLOW_BLOCK_ENTITIES // Water in tanks, painted, and lava in them that glows
#define GLOW_BEAMS // Beams, warnings, flames and other things the game draws at full brightness
#define BEAM_STRENGTH 100 // [0 25 50 75 100 150 200 300]
#define GLOW_STRENGTH 100 // [25 50 75 100 125 150 200 250 300]
#define GLOW_WIDTH 100 // [0 25 50 75 100 125 150 200]
#define GLOW_LIFE 100 // [0 25 50 75 100 125 150 200]
#define HELD_LIGHT // A torch in the hand lights the way
//#define LAVA // Lava that flows and breathes
#define LIVING_LIQUIDS // Oil, fuels, acid and the like as moving paint

// ---- For checking the pack
#define TEST_VIEW 0 // [0 1 2]
