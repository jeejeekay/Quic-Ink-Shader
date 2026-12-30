#ifndef DOME_GLSL
#define DOME_GLSL 1
// dome.png: four maps of hills like those of paint.png, but wrapped round a ball (an eight-sided one, folded
// flat into a square). Does what a cube map does, in one look and without seams, and has no point where
// everything runs together. The direction may have any length.
uniform sampler2D dome;
vec2 onBall(vec3 d) {
    d /= abs(d.x) + abs(d.y) + abs(d.z);
    vec2 p = d.y >= 0.0 ? d.xz : (1.0 - abs(d.zx)) * vec2(d.x >= 0.0 ? 1.0 : -1.0, d.z >= 0.0 ? 1.0 : -1.0);
    return p * (0.5 - 1.0 / 1024.0) + 0.5;
}
vec4 domeAt(vec3 d) { return texture(dome, onBall(d)); }
// Turns slowly round a slanting axis: how the paint drifts over the sky
vec3 drifting(vec3 d, float turn) {
    const vec3 axis = vec3(0.3511, 0.8025, 0.4825);
    float c = cos(turn), s = sin(turn);
    return d * c + cross(axis, d) * s + axis * dot(axis, d) * (1.0 - c);
}
#endif
