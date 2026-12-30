// Lava, painted: plates of dark crust drift apart and close again over the heat, the cracks between them
// burn, bubbles swell and burst, and now and then a wave of heat runs through it all.
// Needs lib/paint.glsl, frameTimeCounter.

float chance(vec2 cell) { return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453); }

// at: where on the surface, in blocks, moving with a fall
vec3 liveLava(vec3 color, vec2 at, float far, out vec3 shine) {
    const float life = float(GLOW_LIFE) * 0.01;
    float time = frameTimeCounter * life;
    // the current underneath, always turning
    vec2 swirl = vec2(sin(at.y * 0.55 + time * 0.50) + sin(at.x * 0.31 - time * 0.37), cos(at.x * 0.48 - time * 0.43) + sin(at.y * 0.27 + time * 0.31)) * 0.55;
    float pixel = length(fwidth(at));
    Strokes plate = strokesAt(at + swirl + downhill(time, 0.38), 9.0, pixel, time * 1.6, vec4(0.0, 2.0, 4.0, 1.0));
    Strokes flake = strokesAt((at + swirl * 1.3 + downhill(time, 0.62)).yx * vec2(1.0, -1.0), 5.0, pixel, time * 2.3, vec4(3.0, 0.5, 5.0, 2.0));

    float crust = clamp(dot(plate.wet, vec4(0.52, 0.40, 0.34, 0.0)) + dot(flake.wet, vec4(0.22, 0.18, 0.0, 0.0)), 0.0, 1.0);
    float crack = clamp(max(max(plate.rim.x, plate.rim.y), plate.rim.z) + 0.55 * max(flake.rim.x, flake.rim.y), 0.0, 1.0);
    float wave = 0.5 + 0.5 * sin(dot(at, vec2(0.42, 0.31)) - time * 1.35 + plate.hills.w * 5.0);
    float heat = 0.90 - crust * 0.84 + wave * 0.24 + (plate.hills.w - 0.5) * 0.25;

    // bubbles: one now and then in every patch of surface, a bright dome and then a ring running outward
    vec2 cell = floor(at / 1.7), spot = fract(at / 1.7) - 0.5;
    float seed = chance(cell), beat = time * (0.22 + 0.16 * seed) + seed * 9.0, age = fract(beat);
    spot -= (vec2(chance(cell + floor(beat) + 3.1), chance(cell - floor(beat) + 7.7)) - 0.5) * 0.5;
    float r = length(spot), on = step(0.35, chance(cell + floor(beat) * 1.7)) / (1.0 + far * far * 0.002);
    float dome = smoothstep(0.17 * smoothstep(0.0, 0.45, age), 0.0, r) * step(age, 0.5);
    float ring = smoothstep(0.045, 0.0, abs(r - (age - 0.5) * 0.62)) * step(0.5, age) * (1.0 - smoothstep(0.55, 0.95, age));
    heat += (dome * 0.9 + ring * 0.7) * on;

    vec3 deep = vec3(0.36, 0.05, 0.09), red = vec3(0.80, 0.16, 0.07), orange = vec3(0.98, 0.47, 0.10), gold = vec3(1.0, 0.82, 0.36);
    float h = clamp(heat, 0.0, 1.0) * 3.0;
    vec3 painted = h < 1.0 ? mix(deep, red, h) : h < 2.0 ? mix(red, orange, h - 1.0) : mix(orange, gold, h - 2.0);
    // the cracks burn brightest round cool plates
    painted = mix(painted, vec3(1.0, 0.72, 0.24), crack * (0.35 + 0.5 * wave) * (0.4 + 0.6 * crust));
    float pixels = dot(color, vec3(0.4, 0.45, 0.15)); // a little of the block's own pixels stays
    color = painted * (0.80 + 0.40 * pixels);
    shine = color * vec3(1.0, 0.80, 0.55) * (0.35 + 0.65 * clamp(heat + crack * 0.4, 0.0, 1.0));
    return color;
}
