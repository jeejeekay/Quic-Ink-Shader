// Where water touches land. This comes from the world, not from the screen: whatever stands in front, it holds.
// Needs the game's smooth lighting: it darkens the corners of water next to solid blocks, by an equal bit for each of the
// three neighbours that share the corner (one that lies between two solid ones counts as solid). So a corner tells how
// many of its neighbours are land: 3 means both sides that meet there, 2 means one side and the block across. From all
// corners together it follows which sides are land.
#ifdef WATER_EDGE
#ifdef VSH
out vec4 nook; // which corner this is (-x-z, +x-z, -x+z, +x+z), so that a pixel knows how near each one is ...
flat out vec2 runsTo; // which way a stream runs
out vec4 nookIs; // ... and what it is like: 64 * (land it touches + 1) + the water's height there in 36ths of a block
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
    nookIs = nook * (64.0 * (landAt(height, dark) + 1.0) + height * 36.0);
}
#endif
#ifdef FSH
in vec4 nook;
in vec4 nookIs;
flat in vec2 runsTo;
uniform sampler2D edges; // which sides of a stream end in the air (tools/make_edges.py)
// Two sides (1 land, 0 water, 0.5 not known yet) that meet at a corner that touches this much land
void settle(float land, inout float a, inout float b) {
    if (land > 2.5) a = b = 1.0;
    else if (land > 1.5) { if (a != 0.5) b = 1.0 - a; else if (b != 0.5) a = 1.0 - b; }
    else if (land > 0.5) { if (a == 1.0) b = 0.0; else if (b == 1.0) a = 0.0; }
    else if (land > -0.5) a = b = 0.0;
}
// Is there land just inside the next block? Only asked when the corners leave it open: a post in the water and a narrow way
// between two blocks look the same to them. 0.5 if something stands in front
float landBehind(vec2 at) {
    vec4 p = gbufferProjection * (gbufferModelView * vec4(at.x, seenPos.y, at.y, 1.0));
    vec2 uv = p.xy / p.w * 0.5 + 0.5;
    if (p.w < 0.1 || uv != clamp(uv, 0.0, 1.0)) return 0.5;
    float seen = gbufferProjection[3][2] / (textureLod(depthtex1, uv, 0.0).r * 2.0 - 1.0 + gbufferProjection[2][2]), d = p.w - seen;
    return d < 0.02 ? 0.0 : d < 1.6 && seen > 0.95 ? 1.0 : 0.5; // (nearer than that is your own hand)
}
void settleAll(vec4 n, inout vec4 side) {
    for (int k = 0; k < 2; k++) {
        settle(n.x, side.x, side.z); settle(n.y, side.y, side.z);
        settle(n.z, side.x, side.w); settle(n.w, side.y, side.w);
    }
}
// Does a stream end in the air at this side? one, two: the water's height at its corners, others: at the other two,
// to: how much the stream runs across this side, and along it
float airAt(int strength, float one, float two, vec2 others, vec2 to) {
    ivec2 h = clamp(ivec2(vec2(min(one, two), max(one, two)) * 3.0 + 0.5), 0, 97);
    float inner = others.x + others.y;
    if (h.y == 97 && h.x < 97 && max(others.x, others.y) > 35.5 && inner < 71.0) return texelFetch(edges, ivec2(h.x, 7 * 98 + int((inner - max(others.x, others.y)) * 3.0 + 0.5)), 0).r * 255.0; // it runs toward a drop
    vec3 says = floor(texelFetch(edges, ivec2(h.x, strength * 98 + h.y), 0).rgb * 255.0 + 0.5);
    if (inner > 71.0) {
        // water falls down right behind it
        if (h.y < 97 || h.x == 97) return says.b;
        // ... and on a second side. The height of the last corner tells how many of the two sides that meet there have air
        // (all: 28, one: 39 or 42, none: 72 and more). Which one, only the direction of the stream knows: water that goes on
        // pulls it once as hard as each drop pushes, air not at all, or five times if there is water below
        if (h.x > 56 || h.x < 36) return step(float(h.x), 36.0);
        to = abs(to);
        return to.x < to.y * 0.75 || to.x > to.y * 2.9 ? 1.0 : 0.0;
    }
    float v = says.r;
    return v < 1.5 ? v : v < 127.5 ? step(inner, v - 1.5) : step(v - 128.5, inner);
}
// How far to the land, in blocks, or for a stream to where it ends in the air; 1 for "too far to matter"
float shoreAt() {
    bool stream = blockId > ID_WATER && blockId < ID_WATER + 8;
    vec4 have = step(0.0002, nook), is = nookIs / max(nook, 0.0001);
    // a full block of water stands lower at a corner that has air or a stream beside it: a spring on its own, or the rim of a pool
    if (blockId == ID_WATER) stream = any(lessThan(abs(mod(is, 64.0) - 29.0) + 9.0 * (1.0 - have), vec4(2.8)));
    if (!stream && !any(greaterThan(nookIs, nook * 120.0 + 0.01))) return 1.0; // open sea: no corner touches land
    vec4 n = mix(vec4(-1.0), floor(is / 64.0) - 1.0, have), high = is - 64.0 * (n + 1.0);
    vec4 side = vec4(0.5); // -x, +x, -z, +z
    settleAll(n, side);
    vec2 p = nook.yz + nook.w, base = seenPos.xz - p, q = base + clamp(p, 0.15, 0.85), r_ = base + clamp(1.0 - p, 0.15, 0.85); // (not fract(): at the rim of a block it jumps)
    vec4 d = vec4(p.x, 1.0 - p.x, p.y, 1.0 - p.y);
    // a channel with walls on both sides, along which it runs. Only if every corner fits that: water that runs away from a
    // wall slopes just the same
    vec4 along = abs(fall.x) > abs(fall.y) ? vec4(0.0, 0.0, 1.0, 1.0) : vec4(1.0, 1.0, 0.0, 0.0);
    bool slopes = dot(fall, fall) > 0.0005;
    if (side == vec4(0.5) && slopes && dot(have, step(1.5, n)) > 2.5) side = along;
    // ask on one side after the other, at three places if need be; each answer may settle the rest
    for (int k = 0; k < 12 && any(equal(side, vec4(0.5))); k++) {
        int i = k & 3;
        if (side[i] != 0.5) continue;
        vec2 at = k < 4 ? q : k < 8 ? r_ : base + 0.5;
        side[i] = landBehind(i == 0 ? vec2(base.x - 0.12, at.y) : i == 1 ? vec2(base.x + 1.12, at.y) : i == 2 ? vec2(at.x, base.y - 0.12) : vec2(at.x, base.y + 1.12));
        if (side[i] != 0.5) settleAll(n, side);
    }
    if (side == vec4(0.5) && slopes) side = along;
    // still open, as something hides it: land at both ends of a side is nearly always land all along it
    vec4 ends = min(abs(n.xyxz), abs(n.zwyw)); // (a corner that nothing is known of counts as land)
    for (int i = 0; i < 4; i++) if (side[i] == 0.5) {
        side[i] = step(0.5, ends[i]);
        settleAll(n, side);
    }
    side = step(0.75, side);
    vec4 tip = step(0.5, n);
    if (stream) {
        // the one corner that isn't in this triangle, from the other three and the slope
        vec2 s = fall * 36.0;
        if (have.x < 0.5) high.x = floor(high.w + s.x + s.y + 0.5);
        if (have.y < 0.5) high.y = floor(high.z - s.x + s.y + 0.5);
        if (have.z < 0.5) high.z = floor(high.y + s.x - s.y + 0.5);
        if (have.w < 0.5) high.w = floor(high.x - s.x - s.y + 0.5);
        int strength = blockId == ID_WATER ? 8 : 7 - (blockId - ID_WATER); // which block of rows
        
        if (side.x < 0.5) side.x = airAt(strength, high.x, high.z, high.yw, runsTo);
        if (side.y < 0.5) side.y = airAt(strength, high.y, high.w, high.xz, runsTo);
        if (side.z < 0.5) side.z = airAt(strength, high.x, high.y, high.zw, runsTo.yx);
        if (side.w < 0.5) side.w = airAt(strength, high.z, high.w, high.xy, runsTo.yx);
        for (int k = 0; k < 4; k++) if (tip[k] < 0.5 && have[k] > 0.5) tip[k] = step(0.002, texelFetch(edges, ivec2(clamp(int(high[k] * 3.0 + 0.5), 0, 97), strength * 98), 0).g);
    }
    vec4 s = mix(vec4(1.0), d, side);
    // corners that only touch the tip of a block, or of the air: there the line goes round
    tip *= 1.0 - max(side.xyxy, side.zzww);
    vec4 r = mix(vec4(1.0), vec4(length(d.xz), length(d.yz), length(d.xw), length(d.yw)), tip);
    return min(min(min(s.x, s.y), min(s.z, s.w)), min(min(r.x, r.y), min(r.z, r.w)));
}
#endif
#endif
