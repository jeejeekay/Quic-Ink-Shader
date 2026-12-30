// Sun and planets over the Moon and in the orbits, painted into the squares that Ad Astra draws for them:
// first the body, then a square three times as big for its halo. Every orbit uses this one program; what a
// planet looks like is in lib/planets.glsl.
#include "/lib/common.glsl"
#include "/lib/palette.glsl"

#ifdef VSH
uniform mat4 gbufferModelViewInverse;
out vec3 ray;
out vec2 texcoord;
out vec4 tint;
void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    gl_Position = ftransform();
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    ray = mat3(gbufferModelViewInverse) * view.xyz;
    tint = gl_Color;
}
#endif

#ifdef FSH
#include "/lib/paint.glsl"
uniform sampler2D gtexture;
uniform float sunAngle;
uniform float frameTimeCounter;
in vec3 ray;
in vec2 texcoord;
in vec4 tint;
#include "/lib/planets.glsl"

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;

void main() {
    // the square's own axes in the world, from how place and picture change across the screen
    vec2 ux = dFdx(texcoord), uy = dFdy(texcoord);
    vec3 rx = dFdx(ray), ry = dFdy(ray);
    float area = ux.x * uy.y - uy.x * ux.y;
    area = abs(area) < 1.0e-12 ? 1.0e-12 : area;
    vec3 U = (rx * uy.y - ry * ux.y) / area, V = (ry * ux.x - rx * uy.x) / area;
    vec3 middle = ray - U * (texcoord.x - 0.5) - V * (texcoord.y - 0.5);
    float size = length(U) * 0.5, pixel = length(fwidth(texcoord)) * 2.0;
    vec2 p = texcoord * 2.0 - 1.0;
    vec3 sun = sunAt(sunAngle), to = normalize(middle);
    U = normalize(U); V = normalize(V);

    bool halo = min(tint.r, min(tint.g, tint.b)) < 0.999; // only halos are tinted
    if (halo) { p *= 3.0; pixel *= 3.0; size /= 3.0; }
    float r = length(p), time = frameTimeCounter;
    vec4 run = texture(paint, p * 0.13 + vec2(0.31, 0.62) + time * 0.0008) - 0.5;
    vec4 c = vec4(0.0);

    if (isSun(size, dot(to, sun))) { // the sun: white at heart
        if (halo) {
            float fade = smoothstep(3.0, 2.3, r);
            vec2 ring = blot(r + run.w * 0.7, 2.25, pixel + 0.03);
            over(c, mix(HEX(0xffd98a), SUN_SKIN, 0.7), (ring.x * 0.10 + ring.y * 0.10) * fade);
            ring = blot(r + run.z * 0.5, 1.65, pixel + 0.03);
            over(c, mix(HEX(0xffe9b0), SUN_SKIN, 0.5), (ring.x * 0.18 + ring.y * 0.14) * fade);
            ring = blot(r + run.y * 0.3, 1.20, pixel + 0.02);
            over(c, HEX(0xfff4d0), (ring.x * 0.38 + ring.y * 0.14) * fade);
            c.a *= smoothstep(0.80, 0.92, r);
        } else {
            vec2 disc = blot(r + run.x * 0.08, 0.90, pixel + 0.01);
            over(c, glaze(mix(HEX(0xffffff), SUN_SKIN, smoothstep(0.45, 1.0, r) * 0.9), 1.0 + disc.y * 0.8), disc.x);
        }
    } else {
        int who = whoIs(size);
        if (halo) {
            // air: rings of thin paint, bright where the sun is
            float fade = smoothstep(3.0, 1.9, r), lit = 0.18 + 0.82 * smoothstep(-0.55, 0.65, dot(normalize(U * p.x + V * p.y + to * 0.25), sun));
            vec4 air = airOf(who);
            vec2 ring = blot(r + run.w * 0.30, 1.55, pixel + 0.02);
            over(c, air.rgb, (ring.x * 0.14 + ring.y * 0.12) * fade);
            ring = blot(r + run.z * 0.14, 1.24, pixel + 0.015);
            over(c, air.rgb, (ring.x * 0.24 + ring.y * 0.14) * fade);
            ring = blot(r + run.y * 0.05, 1.07, pixel + 0.01);
            over(c, mix(air.rgb, vec3(1.0), 0.35), ring.x * 0.55);
            c.a *= smoothstep(0.985 - pixel, 0.985 + pixel, r) * lit * air.a;
        } else {
            float rough = 1.0 - 0.006 - pixel + run.x * 0.010; // a disc drawn by hand
            vec3 n = vec3(p, sqrt(max(1.0 - r * r, 0.0)));
            vec3 world = normalize(U * n.x + V * n.y - to * n.z);
            over(c, planet(who, n, dot(world, sun), pixel), smoothstep(pixel, -pixel, r - rough));
#ifdef AIR
            c.a *= mix(0.22, 1.0, smoothstep(-0.25, 0.45, dot(world, sun))); // the sky lies over its dark side
#endif
        }
    }
    outColor = vec4(c.rgb, c.a * (halo ? tint.a : 1.0));
}
#endif
