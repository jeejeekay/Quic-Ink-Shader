// Which blocks are water: a small map that every block of water beside land writes itself into while it is drawn, and that stays from frame
// to frame. So a pixel can ask what stands beside its block, whatever hides that from view: ice, a hand, a hill, the rim of the
// screen. Only corners that touch land write: with the whole sea writing it was a burden in the game (Jake, 2027-01-01).
// Water that the map doesn't know lies out in the open, and nobody asks for that.
// 256 x 32 x 256 blocks that repeat over the world, and one more layer for the sections of 16 blocks that were drawn.
// Each number: 16 bits for the frame, 15 for which repeat it is, and 1 that says something was written at all.
#ifdef IRIS_FEATURE_CUSTOM_IMAGES
uniform int frameCounter;
uint stampOf(ivec3 b) { return 1u << 31 | uint(b.x >> 8 & 31) << 26 | uint(b.z >> 8 & 31) << 21 | uint(b.y >> 5 & 31) << 16; }
ivec3 blockPlace(ivec3 b) { return ivec3(b.x & 255, b.y & 31, b.z & 255); }
ivec3 sectionPlace(ivec3 b) { return ivec3(b.x >> 4 & 15 | (b.y >> 4 & 15) << 4, 32, b.z >> 4 & 15); }
#ifdef VSH
layout(r32ui) writeonly uniform uimage3D waterMap;
// middle: of the block, seen from the eye
void writeWater(vec3 middle) {
    if (max(abs(middle.x), abs(middle.z)) > 112.0) return;
    ivec3 b = ivec3(floor(middle + cameraPosition));
    uvec4 v = uvec4(stampOf(b) | uint(frameCounter & 65535));
    imageStore(waterMap, blockPlace(b), v);
    imageStore(waterMap, sectionPlace(b), v);
}
#endif
#ifdef FSH
uniform usampler3D waterMapRead;
// (the corners of this frame may not have arrived yet: one or two frames old is as good)
bool since(uint v, uint stamp, uint frames) { return v >> 16 == stamp >> 16 && (uint(frameCounter) - v & 65535u) < frames; }
// 1 water, 0 something else, 0.5 not known. What was written a while ago still holds if nothing of that section is drawn now,
// because it lies out of sight; if the section is drawn and the block isn't, something took the water's place. (Only for half a
// minute or so: a section that lost its last water is never drawn here again)
float waterAt(ivec3 b) {
    uint v = texelFetch(waterMapRead, blockPlace(b), 0).r, stamp = stampOf(b);
    if (since(v, stamp, 4u)) return 1.0;
    if (since(texelFetch(waterMapRead, sectionPlace(b), 0).r, stamp, 4u)) return 0.0;
    return since(v, stamp, 4000u) ? 1.0 : 0.5;
}
#endif
#else
#ifdef VSH
void writeWater(vec3 middle) {}
#endif
#ifdef FSH
float waterAt(ivec3 b) { return 0.5; }
#endif
#endif
