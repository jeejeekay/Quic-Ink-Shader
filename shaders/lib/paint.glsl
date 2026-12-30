#ifndef PAINT_GLSL
#define PAINT_GLSL 1
// Watercolour. Several see-through strokes lie over each other; each has a crisp edge where the pigment
// has gathered and dried darker, and pale paint within. They drift, spread and shrink.
//
// paint.png holds four maps of hills. Cut one at a height and what stands out is the shape of a stroke.
// One look at the picture gives four strokes, which is why this costs so little.
#include "/lib/paper.glsl"
uniform sampler2D paint;

struct Strokes {
    vec4 hills;   // the maps as they are, for pushing other things about
    vec4 wet;     // 1 inside a stroke
    vec4 rim;     // 1 at its edge, on the inside
};

// hills: a look at a map. w: how soft the edges are
Strokes strokesOf(vec4 hills, vec4 level, float w) {
    Strokes s;
    s.hills = hills;
    vec4 h = hills - level;
    s.wet = smoothstep(-w, w, h);
    s.rim = s.wet * exp(-max(h, 0.0) / (0.022 + w)) * (0.022 / (0.022 + w * 0.6));
    return s;
}

// at: where, in blocks. size: how many blocks the maps span, always the same, or strokes would change as
// you walk. pixel: how many blocks one pixel covers there, for soft edges far off
Strokes strokesCut(vec2 at, float size, float pixel, vec4 level) {
    return strokesOf(texture(paint, at / size), level, clamp(pixel * 9.0 / size, 0.002, 0.30));
}

Strokes strokesAt(vec2 at, float size, float pixel, float time, vec4 phase) { return strokesCut(at, size, pixel, strokeLevel(time, phase)); }

Strokes blend(Strokes a, Strokes b, float t) {
    return Strokes(mix(a.hills, b.hills, t), mix(a.wet, b.wet, t), mix(a.rim, b.rim, t));
}

// How thickly the paint lies: 1 is the colour as given, less is paler, more is deeper. fine: how much the
// small strokes count
float thickness(Strokes big, Strokes small, float amount, float fine) {
    float t = dot(big.wet, vec4(0.26, 0.22, 0.20, -0.30)) + dot(big.rim, vec4(0.34, 0.28, 0.26, 0.42));
    t += (dot(small.wet, vec4(0.12, -0.13, 0.09, 0.0)) + dot(small.rim, vec4(0.15, 0.18, 0.10, 0.0))) * fine;
    return max(1.0 + (t - 0.28) * amount, 0.15);
}

// Light goes through the paint, off the paper and back: thick paint is deeper and richer, never grey
vec3 glaze(vec3 color, float thick) { return pow(clamp(color, 0.004, 1.0), vec3(thick)); }

// Nearly the same without the powers, for the big surfaces
vec3 glazeFast(vec3 color, float thick) {
    float k = thick - 1.0;
    k = k < 0.0 ? k * 1.5 : min(k, 0.95);
    return color * (1.0 - k * (1.0 - color));
}

// A few shades with crisp, wandering borders instead of an even fade
float washesSoft(float v, float count, float w, out float edge) { // w: how soft the borders are
    float x = clamp(v, 0.0, 1.0) * (count - 1.0), i = min(floor(x), count - 2.0), f = x - i;
    edge = smoothstep(0.5 - w, 0.5 + w, f) * exp(-max(f - 0.5, 0.0) * 9.0);
    return (i + mix(f, smoothstep(0.5 - w, 0.5 + w, f), 0.72)) / (count - 1.0);
}

float washes(float v, float count, out float edge) { return washesSoft(v, count, clamp(fwidth(v) * (count - 1.0) * 0.8, 0.02, 0.5), edge); }

// far too faint to see, but it keeps dark fades from showing steps
float grain(vec2 pixel) { return (fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715)))) - 0.5) / 255.0; }

// a wash with a dark rim, from the middle out to radius: x how much paint, y how much of it is rim
vec2 blot(float r, float radius, float soft) {
    float inside = smoothstep(soft, -soft, r - radius);
    return vec2(inside, inside * exp(-max(radius - r, 0.0) / 0.022));
}
void over(inout vec4 c, vec3 color, float a) { c = vec4(mix(c.rgb, color, a / max(a + c.a * (1.0 - a), 0.001)), a + c.a * (1.0 - a)); }
#endif
