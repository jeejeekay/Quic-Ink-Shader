// The sky without air: over the Moon and in the orbits. Near black, with nebulas of thin paint.
// Ad Astra draws the game's sky disc, then its stars, a sunrise fan, and squares for sun and planets
// (bodies.glsl). Oculus calls all of it "custom sky", so what is what is told by the shape.
#include "/lib/common.glsl"
#include "/lib/palette.glsl"

#ifdef VSH
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjectionInverse;
out vec3 ray;
out vec4 tint;
out vec3 star;
flat out int kind; // 1 the disc, 2 a star, 3 the fan
void main() {
    tint = gl_Color;
    ray = vec3(0.0);
    star = floor(gl_Vertex.xyz * 0.5);
    float wide = length(gl_Vertex.xz);
    if (abs(gl_Vertex.y - 16.0) < 0.001 && (wide < 0.01 || abs(wide - 512.0) < 1.0)) {
        kind = 1;
        vec2 at = gl_Vertex.xz / 512.0 * 3.0;
        gl_Position = vec4(at, 0.99999, 1.0);
        ray = mat3(gbufferModelViewInverse) * vec3(at.x * gbufferProjectionInverse[0][0], at.y * gbufferProjectionInverse[1][1], -1.0);
    } else {
        kind = length(gl_Vertex.xyz) < 110.0 ? 2 : 3;
        gl_Position = ftransform();
    }
}
#endif

#ifdef FSH
#include "/lib/paint.glsl"
uniform vec3 fogColor;
uniform float blindness;
uniform float darknessFactor;
uniform float frameTimeCounter;
in vec3 ray;
in vec4 tint;
in vec3 star;
flat in int kind;

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;

vec3 nebula(vec3 dir) {
    const float wet = float(SKY_WASH) * 0.01;
    float time = frameTimeCounter;
    vec2 at = dir.xz / (abs(dir.y) + 0.55) * 11.0 + step(dir.y, 0.0) * 0.0;
    Strokes big = strokesAt(at + dir.y * 6.0 + time * 0.006, 30.0, 0.02, time * 0.12, vec4(0.0, 2.0, 4.0, 1.0));
    Strokes small = strokesAt(at.yx - dir.y * 4.0 - time * 0.005, 14.0, 0.02, time * 0.15, vec4(3.0, 0.5, 5.0, 2.0));
    // a river of light across the sky
    float river = exp(-pow(dot(dir, normalize(vec3(0.45, 0.35, 0.82))) / 0.34, 2.0)), edge;
    float glow = washes(river * (0.45 + 0.75 * big.hills.z) + (big.hills.x - 0.5) * 0.30, 5.0, edge);
    vec3 ink = ramp4(HEX(0x05070f), HEX(0x0d1430), HEX(0x26285e), HEX(0x5d5a9a), glow * wet);
    ink = mix(ink, HEX(0x123f52), big.wet.y * (0.30 + 0.45 * river) * wet);
    ink = mix(ink, HEX(0x4a2264), big.wet.w * (0.10 + 0.42 * river) * wet);
    ink = mix(ink, HEX(0x8a4a6a), small.wet.x * river * glow * 0.45 * wet);
    return glaze(ink, 1.0 + (thickness(big, small, 0.5, 0.5) - 1.0 + edge * 0.3) * wet);
}

void main() {
    if (kind == 3) discard; // no air, no red sky
    if (kind == 2) {
        float own = fract(sin(dot(star, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
        outColor = tint * vec4(vec3(1.25), 1.0) * (0.55 + 0.9 * own * own); // no twinkle without air
        return;
    }
    vec3 dir = normalize(ray), color = nebula(dir);
#ifdef WORLD_MOON
    color = mix(fogColor, color, smoothstep(-0.02, 0.16, dir.y)); // where the ground fades out
#endif
    outColor = vec4(color * (1.0 - blindness) * (1.0 - 0.8 * darknessFactor) + grain(gl_FragCoord.xy), 1.0);
}
#endif
