// How many pixels the dither pattern has to move so that it stays on the world while you look round.
vec2 ditherTurn(mat4 viewInverse, float lens, float height) {
    vec3 ahead = -viewInverse[2].xyz;
    vec2 angle = vec2(atan(ahead.x, -ahead.z), asin(clamp(ahead.y, -1.0, 1.0)));
    return floor(angle * lens * height * 0.5 / float(DITHER_SIZE)) * float(DITHER_SIZE);
}
