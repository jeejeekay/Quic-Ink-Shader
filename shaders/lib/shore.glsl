// Where water touches land. This comes from the world, not from the screen: whatever stands in front, it holds.
// Needs the game's smooth lighting: it darkens the corners of water next to solid blocks, by an equal bit for each of the
// three neighbours that share the corner (one that lies between two solid ones counts as solid). So a corner tells how
// many of its neighbours are land: 3 means both sides that meet there, 2 means one side and the block across. From all
// corners together it follows which sides are land.
#ifdef WATER_EDGE
#ifdef VSH
out vec4 nook; // which corner this is (-x-z, +x-z, -x+z, +x+z), so that a pixel knows how near each one is ...
flat out vec2 runsTo; // which way a stream runs
out vec4 nookIs; // ... how much land it touches, + 2 ...
out vec4 nookHigh; // ... and how high the water stands there in its block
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
    nookHigh = nook * height;
}
#endif
#ifdef FSH
in vec4 nook;
in vec4 nookIs;
in vec4 nookHigh;
flat in vec2 runsTo;
uniform sampler2D edges; // what speaks for air beside water (tools/make_edges.py)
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
// Which open sides of this block end in the air? All sixteen cases are tried, and the one that fits best is taken: it must fit
// the heights of the corners (to a 2000th of a block: beside a stream that ends there, a spring stands only 3 thousandths higher
// than beside air), and the way the water runs. side: 1 land. high: the corners' heights, have: which ones this triangle knows
vec4 airSides(int strength, vec4 side, vec4 n, vec4 high, vec4 have, vec2 run) {
    vec3 l[4];
    vec4 shut = side.xyxy + side.zzww;
    for (int c = 0; c < 4; c++) {
        l[c] = vec3(0.0);
        if (shut[c] > 1.5) continue;
        ivec2 at;
        if (have[c] > 0.5) at = ivec2(clamp(int(high[c] * 2048.0 + 0.5), 0, 2047), (strength - 1) * 4 + (shut[c] < 0.5 ? int(clamp(n[c], 0.0, 1.0)) : n[c] > 1.5 ? 3 : 2));
        else {
            // the one corner that isn't in this triangle, roughly, from the other three and the tilt of the surface
            float a = high[c ^ 1], b = high[c ^ 2], o = high[c ^ 3], sx = (c & 1) != 0 ? 1.0 : -1.0, sz = (c & 2) != 0 ? 1.0 : -1.0;
            float guess = 0.5 * ((-2.0 * fall.x - (b - o) * sx) * sx + a + (-2.0 * fall.y - (a - o) * sz) * sz + b);
            at = ivec2(int(clamp(guess, 0.0, 1.0) * 63.0 + 0.5) + (shut[c] > 0.5 ? 64 : 0), 39 + strength);
        }
        l[c] = texelFetch(edges, at, 0).rgb * 15.94 - 15.94;
    }
    vec4 toward = vec4(-run.x, run.x, -run.y, run.y), says;
    for (int k = 0; k < 4; k++) says[k] = texelFetch(edges, ivec2(run == vec2(0.0) ? 146 : 128 + clamp(int((toward[k] + 1.0) * 8.5 + 0.5), 0, 17), 39 + strength), 0).r * 15.94 - 8.0;
    // a spring always has water where it runs to
    vec4 never = max(side, strength == 8 ? step(0.2, toward) : vec4(0.0)), best = vec4(0.0);
    float most = -1.0e9;
    for (int k = 0; k < 16; k++) {
        vec4 air = vec4(k & 1, (k >> 1) & 1, (k >> 2) & 1, (k >> 3) & 1);
        if (dot(air, never) > 0.5) continue;
        ivec4 m = ivec4(air.xyxy + air.zzww + 0.5);
        float fits = l[0][m.x] + l[1][m.y] + l[2][m.z] + l[3][m.w] + dot(air, says);
        if (fits > most) { most = fits; best = air; }
    }
    // and where a stream runs straight over an edge it goes on, down: no line across it. (Only one a block wide: in a wider
    // one it may as well be the rim of a pool, and that line must not have gaps)
    vec4 shutIn = max(best, side);
    if (strength > 1 && strength < 8) best *= 1.0 - step(0.9, toward) * vec4(vec2(shutIn.z * shutIn.w), vec2(shutIn.x * shutIn.y));
    return best;
}
// How far to the land, in blocks, or for a stream to where it ends in the air; 1 for "too far to matter"
float shoreAt() {
    bool stream = blockId > ID_WATER && blockId < ID_WATER + 8;
    vec4 have = step(0.0002, nook), high = nookHigh / max(nook, 0.0001), n = mix(vec4(-1.0), floor(nookIs / max(nook, 0.0001) + 0.5) - 2.0, have);
    // a full block of water stands lower at a corner that has air or a stream beside it: a spring on its own, or the rim of a pool
    if (blockId == ID_WATER) stream = any(lessThan(abs(high - 0.81) + 1.0 - have, vec4(0.075)));
    if (!stream && !any(greaterThan(n, vec4(0.5)))) return 1.0; // open sea: no corner touches land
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
        int strength = blockId == ID_WATER ? 8 : 8 - (blockId - ID_WATER);
        float l = length(runsTo);
        side = max(side, airSides(strength, side, n, high, have, l > 0.5 ? runsTo / l : vec2(0.0)));
        for (int k = 0; k < 4; k++) if (tip[k] < 0.5 && have[k] > 0.5) tip[k] = step(0.5, texelFetch(edges, ivec2(clamp(int(high[k] * 2048.0 + 0.5), 0, 2047), 31 + strength), 0).r);
    }
    vec4 s = mix(vec4(1.0), d, side);
    // corners that only touch the tip of a block, or of the air: there the line goes round
    tip *= 1.0 - max(side.xyxy, side.zzww);
    vec4 r = mix(vec4(1.0), vec4(length(d.xz), length(d.yz), length(d.xw), length(d.yw)), tip);
    return min(min(min(s.x, s.y), min(s.z, s.w)), min(min(r.x, r.y), min(r.z, r.w)));
}
#endif
#endif
