// Where a liquid touches land. This comes from the world, not from the screen: whatever stands in front, it holds.
// Needs the game's smooth lighting. Liquids that give light (lava, acid) are drawn without it and have no such line.
#ifdef WATER_EDGE
#ifdef VSH
out vec3 land; // x 1 at corners that touch land, y 1 where it lies all round, z 1 where water runs in from above
// Is there land at this corner? The game darkens the corners of a liquid next to solid blocks: each of the three
// neighbours on its own level takes a fifth of the gap above the liquid, each of the four one level higher (a cliff, a
// pier) a fifth of the rest. So both can be told apart. height: of the corner in the world. dark: how much it is
vec3 landAt(float height, float dark) {
    float h = fract(height), gap = 1.0 - h;
    if (gap < 0.04 || gap > 0.98) return vec3(1.0, 0.0, 1.0); // drawn up to the full height: more runs in from above, and foams
    if (gap < 0.3) return vec3(step(vec2(0.1, 0.5) * gap, vec2(dark - floor(dark / (0.2 * h) + 0.02) * 0.2 * h)), 0.0);
    return vec3(step(vec2(0.04, 0.5 * gap), vec2(dark)), 0.0); // a stream, sloping: the two can't be told apart there
}
#endif
#ifdef FSH
in vec3 land;
// How far to the land, in blocks; 1 for "too far to matter". land.x is a slope within each half of a block,
// and the way it falls tells how the land lies there
float shoreAt() {
    vec2 at = seenPos.xz + cameraPosition.xz, ax = dFdx(seenPos.xz), ay = dFdy(seenPos.xz);
    float fx = dFdx(land.x), fy = dFdy(land.x), area = ax.x * ay.y - ay.x * ax.y;
    if (land.x < 0.3) return 1.0;
    vec2 p = fract(at), slope = abs(area) < 1.0e-12 ? vec2(0.0) : floor(vec2(fx * ay.y - fy * ax.y, fy * ax.x - fx * ay.x) / area + 0.5);
    if (slope == vec2(0.0)) { // all of it touches land: the inside of a corner, or a trench, which stays plain
        vec2 rim = min(p, 1.0 - p);
        if (land.z > 0.001) return 0.62 - 0.75 * texture(paint, at / 6.0).z; // water runs in from several sides: it churns
        return land.y > 0.001 ? min(rim.x, rim.y) : 1.0;
    }
    if (slope.x * slope.y == 0.0) return 1.0 - land.x; // a straight shore
    vec2 corner = step(0.0, slope), off = abs(p - corner);
    return land.x + dot(slope, corner - p) > 1.5 ? min(off.x, off.y) : length(off); // land on two sides, or only its tip
}
#endif
#endif
