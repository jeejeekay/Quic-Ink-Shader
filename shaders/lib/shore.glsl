// Where water touches land. This comes from the world, not from the screen: whatever stands in front, it holds.
// Needs the game's smooth lighting: it darkens the corners of water next to solid blocks, by an equal bit for each of the
// three neighbours that share the corner (one that lies between two solid ones counts as solid). So a corner tells how
// many of its neighbours are land: 3 means both sides that meet there, 2 means one side and the block across. From all
// corners together it follows which sides are land. Where it doesn't (a triangle knows three corners only, and a post in the
// water looks like a narrow way between two blocks), the map of the water tells what stands there (lib/watermap.glsl).
// Don't look for land in the depth picture: it has no ice, and everything in front hides it
// Only full blocks of water have a line, and only toward land (Jake). Streams have none: what they end in can't be told from
// their corners without guessing, and every wrong guess shows
#ifdef WATER_EDGE
#include "/lib/watermap.glsl"
#ifdef VSH
out vec4 nook; // which corner this is (-x-z, +x-z, -x+z, +x+z), so that a pixel knows how near each one is ...
out vec4 nookIs; // ... and how much land it touches, + 2
// height: of the corner in its block. dark: how much darker the corner is
float landAt(float height, float dark) {
    float gap = 1.0 - height;
    if (gap < 0.04) return -1.0; // drawn up to the full height, more water runs in from above: can't tell
    // each solid block at the water's own level takes a fifth of the gap above it, each of the four one higher a fifth
    // of the height. Which numbers of both fit best?
    float best = 0.0, off = 1.0;
    for (float above = 0.0; above < 4.5; above += 1.0) {
        float left = dark * 5.0 - above * height, n = clamp(floor(left / gap + 0.5), 0.0, 3.0), miss = abs(left - n * gap) + 0.004 * above;
        // the water there stands at the average of those of the four blocks that aren't land, each so many ninths high
        float ninths = height * 9.0 * (4.0 - n); if (abs(ninths - floor(ninths + 0.5)) > 0.05) miss += 0.03;
        if (miss < off) { off = miss; best = n; }
    }
    return best;
}
// true if this corner touches land, or can't tell
bool shoreCorner(vec3 toMiddle, float height, float dark) {
    vec2 s = step(toMiddle.xz, vec2(0.0)); // 1: on the side of +x, +z
    nook = vec4((1.0 - s.x) * (1.0 - s.y), s.x * (1.0 - s.y), (1.0 - s.x) * s.y, s.x * s.y);
    float land = landAt(height, dark);
    nookIs = nook * (land + 2.0);
    return land != 0.0;
}
#endif
#ifdef FSH
in vec4 nook;
in vec4 nookIs;
// Two sides (1 land, 0 water, 0.5 not known yet) that meet at a corner that touches this much land
void settle(float land, inout float a, inout float b) {
    if (land > 2.5) a = b = 1.0;
    else if (land > 1.5) { if (a != 0.5) b = 1.0 - a; else if (b != 0.5) a = 1.0 - b; }
    else if (land > 0.5) { if (a == 1.0) b = 0.0; else if (b == 1.0) a = 0.0; }
    else if (land > -0.5) a = b = 0.0;
}
void settleAll(vec4 n, inout vec4 side) {
    for (int k = 0; k < 2; k++) {
        settle(n.x, side.x, side.z); settle(n.y, side.y, side.z);
        settle(n.z, side.x, side.w); settle(n.w, side.y, side.w);
    }
}
// How far to the land, in blocks; 1 for "too far to matter"
float shoreAt() {
    if (blockId != ID_WATER) return 1.0;
    vec4 have = step(0.0002, nook), n = mix(vec4(-1.0), floor(nookIs / max(nook, 0.0001) + 0.5) - 2.0, have);
    if (!any(greaterThan(n, vec4(0.5)))) return 1.0; // open sea: no corner touches land
    vec4 side = vec4(0.5); // -x, +x, -z, +z
    settleAll(n, side);
    vec2 p = nook.yz + nook.w;
    vec4 d = vec4(p.x, 1.0 - p.x, p.y, 1.0 - p.y);
    for (int i = 0; i < 4; i++) if (side[i] == 0.5) {
        ivec2 way = i < 2 ? ivec2(i * 2 - 1, 0) : ivec2(0, i * 2 - 5);
        float there = waterAt(cell + ivec3(way.x, 0, way.y));
        if (there != 0.5) { side[i] = 1.0 - there; settleAll(n, side); }
    }
    // not in the map (seen for the first time, at the rim of the screen; or no map at all): land at both ends of a side is nearly
    // always land all along it, and so is what one end knows
    vec4 e = mix(vec4(9.0), abs(n), have), ends = min(e.xyxz, e.zwyw);
    for (int i = 0; i < 4; i++) if (side[i] == 0.5) { side[i] = step(0.5, ends[i]); settleAll(n, side); }
    side = step(0.75, side);
    vec4 tip = step(0.5, n);
    vec4 s = mix(vec4(1.0), d, side);
    // corners that only touch the tip of a block: there the line goes round
    tip *= 1.0 - max(side.xyxy, side.zzww);
    vec4 r = mix(vec4(1.0), vec4(length(d.xz), length(d.yz), length(d.xw), length(d.yw)), tip);
    return min(min(min(s.x, s.y), min(s.z, s.w)), min(min(r.x, r.y), min(r.z, r.w)));
}
#endif
#endif
