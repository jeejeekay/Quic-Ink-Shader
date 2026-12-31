#ifndef WEATHER_GLSL
#define WEATHER_GLSL 1
// Rain and snow as paint: on the water, on the ground and in the sky. Every part has a switch of its own.
// How it develops is worked out once per frame (shaders.properties): the ground dries slowly, snow settles slowly
uniform float snowy;      // 0 it rains here, 1 it snows here
uniform float dampGround; // 0 to 1, long after the rain has stopped

vec3 hash3(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yxz + 33.33);
    return fract((q.xxy + q.yzz) * q.zyx);
}

// Rings where drops land. at: where, in blocks. amount: how hard it rains. pixel: blocks per pixel. Few of them, thin and
// faint, but far out: in a cell of two blocks one drop, and not in every one
float dropRings(vec2 at, float time, float amount, float pixel) {
    vec2 q = at * 0.5, id = floor(mod(q, 4096.0)), f = fract(q) - 0.5;
    vec3 h = hash3(id);
    float beat = time * (0.45 + 0.30 * h.x) + h.y * 9.0, age = fract(beat);
    h = hash3(id + mod(floor(beat), 512.0) * 13.0); // another place for every drop
    if (h.z > amount * 0.36) return 0.0;
    float r = length(f - (h.xy - 0.5) * 0.44) * 2.0, big = 0.04 + sqrt(age) * 0.46, wide = 0.010, w = max(wide, pixel * 0.7);
    float line = smoothstep(w + pixel * 0.6, w - pixel * 0.6, abs(r - big)) + 0.5 * smoothstep(w + pixel * 0.6, w - pixel * 0.6, abs(r - big * 0.6)) * step(0.3, age);
    return line * sqrt(wide / w) * (1.0 - age) * smoothstep(0.0, 0.08, age);
}
#endif
