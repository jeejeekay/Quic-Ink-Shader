// Watercolour: a few shades that run into each other along soft, wandering edges. No dots.

// v 0 to 1 in so many shades. wander moves the edges about (in shades), edge is 1 where the pigment gathers
float wash(float v, float count, float wander, out float edge) {
    float x = clamp(clamp(v, 0.0, 1.0) * (count - 1.0) + wander, 0.0, count - 1.0);
    float i = min(floor(x), count - 2.0), f = x - i;
    edge = smoothstep(0.45, 0.72, f) * (1.0 - smoothstep(0.72, 0.95, f));
    return (i + mix(f, smoothstep(0.12, 0.88, f), 0.8)) / (count - 1.0);
}

// far too faint to see, but it keeps dark fades from showing steps
float grain(vec2 pixel) { return (fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715)))) - 0.5) / 255.0; }
