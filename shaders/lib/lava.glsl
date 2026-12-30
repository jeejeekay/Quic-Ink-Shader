// Lava, painted: plates of dark crust drift apart and close again over the heat, the cracks between them
// burn, bubbles swell and burst, and now and then a wave of heat runs through it all.
// Needs lib/paint.glsl, frameTimeCounter.

float chance(vec2 cell) { return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453); }

// One look at the map: Mercury is full of lava, and with two looks and bubbles as far as the eye can see it
// cost three times as much as a block. at: from lavaFlow
vec3 liveLava(vec3 color, vec2 at, float far_, out vec3 shine) {
    float time = frameTimeCounter * float(GLOW_LIFE) * 0.01;
    vec4 hills = texture(paint, at / 9.0), h = hills - strokeLevel(time * 1.6, vec4(0.0, 2.0, 4.0, 1.0));
    float w = min(0.012 + far_ * 0.0016, 0.25);
    vec3 wet = smoothstep(-w, w, h.xyz), rim = wet * max(1.0 - h.xyz / (0.055 + w), 0.0);
    // small flakes, cut from the same map at another height
    float flake = smoothstep(-w, w, hills.w - 0.64) * 0.20;

    float crust = min(dot(wet, vec3(0.54, 0.42, 0.36)) + flake, 1.0), crack = max(max(rim.x, rim.y), rim.z);
    float wave = 0.5 + 0.5 * sin(dot(at, vec2(0.42, 0.31)) - time * 1.05 + hills.w * 5.0);
    float heat = 0.90 - crust * 0.84 + wave * 0.24 + (hills.w - 0.5) * 0.25;

    if (far_ < 24.0) { // bubbles: one now and then in every patch, a bright dome and then a ring running outward
        vec2 cell = floor(at / 1.7), spot = fract(at / 1.7) - 0.5;
        float seed = chance(cell), beat = time * (0.22 + 0.16 * seed) + seed * 9.0, turn = floor(beat), age = beat - turn, own = chance(cell + turn * 1.7);
        if (own > 0.35) {
            float r = length(spot - (vec2(own, fract(own * 57.3)) - 0.6) * 0.5);
            heat += (age < 0.5 ? smoothstep(0.17 * smoothstep(0.0, 0.45, age), 0.0, r) * 0.9
                : smoothstep(0.045, 0.0, abs(r - (age - 0.5) * 0.62)) * (1.0 - smoothstep(0.55, 0.95, age)) * 0.7) * (1.0 - smoothstep(12.0, 24.0, far_));
        }
    }
    vec3 painted = ramp4(vec3(0.36, 0.05, 0.09), vec3(0.80, 0.16, 0.07), vec3(0.98, 0.47, 0.10), vec3(1.0, 0.82, 0.36), heat);
    // the cracks burn brightest round cool plates
    painted = mix(painted, vec3(1.0, 0.72, 0.24), crack * (0.35 + 0.5 * wave) * (0.4 + 0.6 * crust));
    color = painted * (0.80 + 0.40 * dot(color, vec3(0.4, 0.45, 0.15))); // a little of the block's own pixels stays
    shine = color * vec3(1.0, 0.80, 0.55) * (0.35 + 0.65 * clamp(heat + crack * 0.4, 0.0, 1.0));
    return color;
}
