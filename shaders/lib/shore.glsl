// Where water touches land. This comes from the world, not from the screen: whatever stands in front, it holds.
// Needs the game's smooth lighting: it darkens the corners of water next to solid blocks, by an equal bit for each of the
// three neighbours that share the corner (one that lies between two solid ones counts as solid). So a corner tells how
// many of its neighbours are land: 3 means both sides that meet there, 2 means one side and the block across. From all
// corners together it follows which sides are land.
// Only full blocks of water have a line, and only toward land (Jake). Streams have none: what they end in can't be told from
// their corners without guessing, and every wrong guess shows
#ifdef WATER_EDGE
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
void shoreCorner(vec3 toMiddle, float height, float dark) {
    vec2 s = step(toMiddle.xz, vec2(0.0)); // 1: on the side of +x, +z
    nook = vec4((1.0 - s.x) * (1.0 - s.y), s.x * (1.0 - s.y), (1.0 - s.x) * s.y, s.x * s.y);
    nookIs = nook * (landAt(height, dark) + 2.0);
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
// Is there land just inside the next block? Only asked when the corners leave it open: a post in the water and a narrow way
// between two blocks look the same to them. 0.5 if something stands in front, 0.6 if it
// is off the screen. at: where to look, next: where that block begins
float landBehind(vec2 at, vec2 next) {
    vec4 p = gbufferProjection * (gbufferModelView * vec4(at.x, seenPos.y, at.y, 1.0));
    vec2 uv = p.xy / p.w * 0.5 + 0.5;
    if (p.w < 0.1 || uv != clamp(uv, 0.0, 1.0)) return 0.6;
    float seen = gbufferProjection[3][2] / (textureLod(depthtex1, uv, 0.0).r * 2.0 - 1.0 + gbufferProjection[2][2]);
    if (p.w - seen < 0.02) return 0.0;
    if (seen < 0.95) return 0.6; // your own hand
    // Something nearer is in the way. It only says something if it is that block itself: the raised edge of another one in front
    // of it hides the water there just as well
    vec3 eye = gbufferModelViewInverse[3].xyz, hit = eye + (vec3(at.x, seenPos.y, at.y) - eye) * seen / p.w; // (a little way into it, so that an edge belongs to the right block)
    vec2 inside = hit.xz - next;
    return inside == clamp(inside, -0.02, 1.02) && hit.y < seenPos.y + 1.2 ? 1.0 : 0.5;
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
    vec2 p = nook.yz + nook.w, base = seenPos.xz - p, q = base + clamp(p, 0.15, 0.85), r_ = base + clamp(1.0 - p, 0.15, 0.85); // (not fract(): at the rim of a block it jumps)
    vec4 d = vec4(p.x, 1.0 - p.x, p.y, 1.0 - p.y);
    // ask on one side after the other, at three places if need be; each answer may settle the rest
    vec4 off = vec4(0.0);
    for (int k = 0; k < 16 && any(equal(side, vec4(0.5))); k++) {
        int i = k & 3;
        if (side[i] != 0.5) continue;
        vec2 at = k < 4 ? q : k < 8 ? r_ : k < 12 ? base + 0.5 : base + p; // (the last one is the nearest there is, for the rim of the screen)
        vec2 way = i == 0 ? vec2(-1.0, 0.0) : i == 1 ? vec2(1.0, 0.0) : i == 2 ? vec2(0.0, -1.0) : vec2(0.0, 1.0);
        float there = landBehind(mix(at, base + 0.5 + way * (k < 12 ? 0.62 : 0.54), abs(way)), base + way);
        if (there == 0.6) off[i] = 1.0;
        else if (there != 0.5) { side[i] = there; settleAll(n, side); }
    }
    // a corner that touches one block only: where that isn't the one across, it is the side we still don't know
    for (int i = 0; i < 4 && any(equal(side, vec4(0.5))); i++) {
        float a = side[i & 1], b = side[2 + (i >> 1)];
        if (n[i] != 1.0 || a == 1.0 || b == 1.0 || a + b == 0.0) continue;
        vec2 way = vec2(i & 1, i >> 1) * 2.0 - 1.0;
        // (1.02: at the very corner the edge of the block beside it must not count)
        float there = landBehind(base + 0.5 + way * 0.53, base + way * 1.02);
        if (there > 0.4 && there < 0.7) there = landBehind(base + 0.5 + way * 0.66, base + way);
        if (there == 1.0) side[i & 1] = side[2 + (i >> 1)] = 0.0;
        else if (there == 0.0 && a == 0.0) side[2 + (i >> 1)] = 1.0;
        else if (there == 0.0 && b == 0.0) side[i & 1] = 1.0;
        settleAll(n, side);
    }
    // still open, as something hides it: land at both ends of a side is nearly always land all along it. Where this triangle
    // knows only one end, that one must touch more than the tip of a block; but what is off the screen is at
    // your feet, and there you mostly stand on it
    vec4 e = mix(vec4(9.0), abs(n), have), ends = min(e.xyxz, e.zwyw), both = have.xyxz * have.zwyw;
    for (int i = 0; i < 4; i++) if (side[i] == 0.5) {
        side[i] = step(both[i] + off[i] > 0.5 ? 0.5 : 0.5, ends[i]);
        settleAll(n, side);
    }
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
