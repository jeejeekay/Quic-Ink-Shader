#ifndef WEATHER_GLSL
#define WEATHER_GLSL 1
// Rain and snow as paint: on the water, on the ground and in the sky. Every part has a switch of its own.
// How it develops is worked out once per frame (shaders.properties): the ground dries slowly, snow settles slowly
uniform float snowy;      // 0 it rains here, 1 it snows here
uniform float dampGround; // 0 to 1, long after the rain has stopped
uniform float frosted;    // 0 to 1, the longer it snows

vec3 hash3(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yxz + 33.33);
    return fract((q.xxy + q.yzz) * q.zyx);
}

// Rings where drops land. at: where, in blocks. amount: how hard it rains. pixel: blocks per pixel
float dropRings(vec2 at, float time, float amount, float pixel) {
    float sum = 0.0;
    for (int i = 0; i < 2; i++) {
        vec2 q = at * 0.95 + float(i) * vec2(17.31, 9.57), id = floor(mod(q, 4096.0)), f = fract(q) - 0.5;
        vec3 h = hash3(id + float(i) * 71.0);
        float beat = time * (0.8 + 0.5 * h.x) + h.y * 9.0, age = fract(beat);
        h = hash3(id + mod(floor(beat), 512.0) * 13.0); // another place for every drop
        if (h.z > amount) continue;
        float r = length(f - (h.xy - 0.5) * 0.30), fade = (1.0 - age) * smoothstep(0.0, 0.15, age), w = 0.009 + pixel * 0.6, big = 0.05 + age * 0.30;
        sum += (smoothstep(w * 2.0, w, abs(r - big)) + 0.45 * smoothstep(w * 2.0, w, abs(r - big * 0.55)) * step(0.35, age)) * fade;
    }
    return min(sum, 1.0) * (1.0 - smoothstep(0.015, 0.045, pixel));
}
#endif
