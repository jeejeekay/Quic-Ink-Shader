// Where water touches land. This comes from the world, not from the screen: whatever stands in front, it holds.
// Needs the game's smooth lighting: it darkens the corners of water next to solid blocks, by an equal bit for each of the
// three neighbours that share the corner (one that lies between two solid ones counts as solid). So a corner tells how
// many of its neighbours are land: 3 means both sides that meet there, 2 means one side and the block across. From all
// corners together it follows which sides are land.
#ifdef WATER_EDGE
#ifdef VSH
out vec4 nook; // which corner this is (-x-z, +x-z, -x+z, +x+z), so that a pixel knows how near each one is ...
out vec4 nookLand; // ... and how much land it touches
// height: of the corner in its block. dark: how much darker the corner is
float landAt(float height, float dark) {
    float gap = 1.0 - height;
    if (gap < 0.04) return -1.0; // drawn up to the full height, more water runs in from above: can't tell
    // each solid block at the water's own level takes a fifth of the gap above it, each of the four one higher a fifth
    // of the height. Which numbers of both fit best?
    float best = 0.0, off = 1.0;
    for (float above = 0.0; above < 4.5; above += 1.0) {
        float left = dark * 5.0 - above * height, n = clamp(floor(left / gap + 0.5), 0.0, 3.0), miss = abs(left - n * gap) + 0.004 * above;
        if (miss < off) { off = miss; best = n; }
    }
    return best;
}
void shoreCorner(vec3 toMiddle, float height, float dark) {
    vec2 s = step(toMiddle.xz, vec2(0.0)); // 1: on the side of +x, +z
    nook = vec4((1.0 - s.x) * (1.0 - s.y), s.x * (1.0 - s.y), (1.0 - s.x) * s.y, s.x * s.y);
    nookLand = nook * landAt(height, dark);
}
#endif
#ifdef FSH
in vec4 nook;
in vec4 nookLand;
// Two sides (1 land, 0 water, 0.5 not known yet) that meet at a corner that touches this much land
void settle(float land, inout float a, inout float b) {
    if (land > 2.5) a = b = 1.0;
    else if (land > 1.5) { if (a != 0.5) b = 1.0 - a; else if (b != 0.5) a = 1.0 - b; }
    else if (land > 0.5) { if (a == 1.0) b = 0.0; else if (b == 1.0) a = 0.0; }
    else if (land > -0.5) a = b = 0.0;
}
// Is there land just inside the next block? Only asked when the corners leave it open: a post in the water and a
// narrow way between two blocks look the same to them
float landBehind(vec2 at) {
    vec4 p = gbufferProjection * (gbufferModelView * vec4(at.x, seenPos.y, at.y, 1.0));
    vec2 uv = p.xy / p.w * 0.5 + 0.5;
    if (p.w < 0.1 || uv != clamp(uv, 0.0, 1.0)) return 0.0;
    float d = p.w - gbufferProjection[3][2] / (textureLod(depthtex1, uv, 0.0).r * 2.0 - 1.0 + gbufferProjection[2][2]);
    return d > 0.02 && d < 1.6 ? 1.0 : 0.0; // more than that, and it is something else that stands in front
}
// For the sides of streams, whose feet stand out (see the corners in program/water.glsl): 0 where the next piece goes on
float seam() {
    float at = nookLand.x, out_ = nookLand.y; // along the side, 0 to 1 and a bit beyond; and away from it
    float past = nook.x > 0.0002 && at < 0.5 ? -at - out_ * nook.y / nook.x : nook.z > 0.0002 && at > 0.5 ? at - 1.0 - out_ * nook.w / nook.z : -1.0;
    return step(past, 0.015); // (a hair over, or tiny gaps would show)
}
// How far to the land, in blocks; 1 for "too far to matter"
float shoreAt() {
    vec4 n = mix(vec4(-1.0), floor(nookLand / max(nook, 0.0001) + 0.5), step(0.0002, nook)); // of the one corner that isn't in this triangle nothing is known
    if (max(max(n.x, n.y), max(n.z, n.w)) < 0.5) return 1.0;
    vec4 side = vec4(0.5); // -x, +x, -z, +z
    for (int k = 0; k < 2; k++) {
        settle(n.x, side.x, side.z); settle(n.y, side.y, side.z);
        settle(n.z, side.x, side.w); settle(n.w, side.y, side.w);
    }
    vec2 p = nook.yz + nook.w, base = seenPos.xz - p, q = base + clamp(p, 0.15, 0.85); // (not fract(): at the rim of a block it jumps)
    vec4 d = vec4(p.x, 1.0 - p.x, p.y, 1.0 - p.y);
    if (side.x == 0.5) { side.x = d.x < 0.5 ? landBehind(vec2(base.x - 0.12, q.y)) : 0.0; }
    if (side.y == 0.5) { side.y = d.y < 0.5 ? landBehind(vec2(base.x + 1.12, q.y)) : 0.0; }
    if (side.z == 0.5) { side.z = d.z < 0.5 ? landBehind(vec2(q.x, base.y - 0.12)) : 0.0; }
    if (side.w == 0.5) { side.w = d.w < 0.5 ? landBehind(vec2(q.x, base.y + 1.12)) : 0.0; }
    vec4 s = mix(vec4(1.0), d, side);
    float near_ = min(min(s.x, s.y), min(s.z, s.w));
    // corners that only touch the tip of a block
    vec4 tip = step(0.5, n) * (1.0 - max(side.xyxy, side.zzww));
    vec4 r = mix(vec4(1.0), vec4(length(d.xz), length(d.yz), length(d.xw), length(d.yw)), tip);
    return min(near_, min(min(r.x, r.y), min(r.z, r.w)));
}
#endif
#endif
