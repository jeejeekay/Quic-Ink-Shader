// Watercolour. Several see-through strokes lie over each other; each has a crisp edge where the pigment
// has gathered and dried darker, and pale paint within. They drift, spread and shrink.
//
// paint.png holds four maps of hills. Cut one at a height and what stands out is the shape of a stroke.
// One look at the picture gives four strokes, which is why this costs so little.
uniform sampler2D paint;

struct Strokes {
    vec4 hills;   // the maps as they are, for pushing other things about
    vec4 wet;     // 1 inside a stroke
    vec4 rim;     // 1 at its edge, on the inside
};

// at: where, in blocks. push: how far the swell shoves the paint there. size: how many blocks the maps span. Farther off they span more, so that strokes
// never get too fine to draw: nothing flickers at the horizon
Strokes strokesAt(vec2 at, vec2 push, float size, float time, vec4 phase) {
    float step_ = length(max(abs(dFdx(at)), abs(dFdy(at)))); // (without the push, which jumps about)
    float lod = max(log2(step_ * 1000.0 / size + 0.0001), -1.0), near_ = exp2(-floor(lod));
    at += push * exp2(-max(lod, 0.0)); // far strokes are bigger, so they need a calmer sea
    Strokes s;
    // the second look is the next level's first one, or a line would show where the levels meet
    s.hills = mix(texture(paint, at / size * near_), texture(paint, at / size * near_ * 0.5), fract(lod));
    vec4 h = s.hills - (0.53 + 0.09 * sin(time * vec4(0.41, 0.33, 0.37, 0.29) + phase));
    vec4 w = clamp(fwidth(s.hills), 0.003, 0.2) * 1.1;
    s.wet = smoothstep(-w, w, h);
    s.rim = s.wet * exp(-max(h, 0.0) / (0.022 + w));
    return s;
}

// How thickly the paint lies: 1 is the colour as given, less is paler, more is deeper
float thickness(Strokes big, Strokes small, float amount) {
    float t = dot(big.wet, vec4(0.26, 0.22, 0.20, -0.30)) + dot(big.rim, vec4(0.34, 0.28, 0.26, 0.42));
    t += dot(small.wet, vec4(0.12, -0.13, 0.09, 0.0)) + dot(small.rim, vec4(0.15, 0.18, 0.10, 0.0));
    return max(1.0 + (t - 0.28) * amount, 0.15);
}

// Light goes through the paint, off the paper and back: thick paint is deeper and richer, never grey
vec3 glaze(vec3 color, float thick) { return pow(clamp(color, 0.004, 1.0), vec3(thick)); }

// A few shades with crisp, wandering borders instead of an even fade
float washes(float v, float count, out float edge) {
    float x = clamp(v, 0.0, 1.0) * (count - 1.0), i = min(floor(x), count - 2.0), f = x - i;
    float w = clamp(fwidth(x) * 0.8, 0.02, 0.5);
    edge = smoothstep(0.5 - w, 0.5 + w, f) * exp(-max(f - 0.5, 0.0) * 9.0);
    return (i + mix(f, smoothstep(0.5 - w, 0.5 + w, f), 0.72)) / (count - 1.0);
}

// far too faint to see, but it keeps dark fades from showing steps
float grain(vec2 pixel) { return (fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715)))) - 0.5) / 255.0; }
