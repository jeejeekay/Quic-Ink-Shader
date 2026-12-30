// The stipple: blue noise dots, soft at the edge, and no lone dots at the thin end of a fade.
uniform sampler2D noisetex; // 128 x 128 blue noise

// The pattern turns with the camera instead of sticking to the screen. turn comes from ditherTurn().
float dots(vec2 pixel, vec2 turn) {
    ivec2 cell = ivec2(floor((pixel + turn) / float(DITHER_SIZE)));
    return texelFetch(noisetex, cell & 127, 0).r;
}

// One dither step: p is how far the fade is (0 to 1), speck the pattern
float stipple(float p, float speck, float clean) {
    const float soft = float(DITHER_SOFT) * 0.01;
    p = clamp((p - clean) / (1.0 - 2.0 * clean), 0.0, 1.0);
    return clamp((p - (soft * 0.5 + (1.0 - soft) * (1.0 - speck))) / soft + 0.5, 0.0, 1.0);
}
#define CLEAN (float(DITHER_CLEAN) * 0.01)
#define CLEAN_SOFT (float(DITHER_CLEAN) * 0.006)

// Cuts a smooth value into so many shades, with stipple between them
float shades(float v, float count, float speck) {
    float x = clamp(v, 0.0, 1.0) * (count - 1.0);
    float i = min(floor(x), count - 2.0);
    return (i + stipple(x - i, speck, CLEAN_SOFT)) / (count - 1.0);
}
