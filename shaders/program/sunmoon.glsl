// The sun and the moon, painted into the squares the game draws for them, so they go where the game's go.
#include "/lib/common.glsl"
#include "/lib/palette.glsl"

#ifdef VSH
uniform mat4 gbufferModelViewInverse;
out vec3 ray;
out vec2 texcoord;
out vec4 tint;
void main() {
    gl_Position = ftransform();
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    tint = gl_Color;
    ray = mat3(gbufferModelViewInverse) * (gl_ModelViewMatrix * gl_Vertex).xyz;
}
#endif

#ifdef FSH
#include "/lib/paint.glsl"
uniform sampler2D gtexture;
uniform int renderStage;
uniform int moonPhase;
uniform float sunAngle;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform vec3 cameraPosition;
#ifdef CLOUDS
#include "/lib/clouds.glsl"
#endif
in vec3 ray;
in vec2 texcoord;
in vec4 tint;

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;

// a wash with a dark rim, from the middle out to radius: x how much paint, y how much of it is rim
vec2 blot(float r, float radius, float soft) {
    float inside = smoothstep(soft, -soft, r - radius);
    return vec2(inside, inside * exp(-max(radius - r, 0.0) / 0.022));
}
void over(inout vec4 c, vec3 color, float a) { c = vec4(mix(c.rgb, color, a / max(a + c.a * (1.0 - a), 0.001)), a + c.a * (1.0 - a)); }

void main() {
    bool moon = renderStage == MC_RENDER_STAGE_MOON;
    if (!moon && renderStage != MC_RENDER_STAGE_SUN) { outColor = texture(gtexture, texcoord) * tint; return; } // other mods

    vec2 p = (moon ? fract(texcoord * vec2(4.0, 2.0)) : texcoord) * 2.0 - 1.0;
    vec4 t = timeOfDay(sunAngle);
    float time = frameTimeCounter, low = t.y + t.z, soft = 0.012;
    vec4 run = texture(paint, p * 0.21 + vec2(0.31, 0.62) + time * 0.0012) - 0.5; // how the paint ran
    vec4 fine = texture(paint, p * 0.55 + 0.17) - 0.5;
    float fade = smoothstep(1.0, 0.80, length(p)), r = length(p) + run.x * 0.05 + fine.y * 0.022;
    float size = (moon ? 0.40 : 0.27) * float(SUN_SIZE) * 0.01;
    vec4 c = vec4(0.0);

    // rings of thin paint that bled outward while the paper was wet
    vec3 halo = moon ? HEX(0x9cd8d6) : TIMES(0xffeeb0, 0xffa64a, 0xff8fc4, 0xffeeb0);
    vec3 halo2 = moon ? HEX(0x8f86d8) : TIMES(0xffe08a, 0xf0604c, 0xc05cf0, 0xffe08a);
    float room = 1.0 - size;
    vec2 ring = blot(length(p) + run.w * 0.22, size + room * 0.58, soft * 2.0);
    over(c, halo2, (ring.x * 0.13 + ring.y * 0.13) * fade);
    ring = blot(length(p) + run.z * 0.17, size + room * 0.34, soft * 2.0);
    over(c, halo, (ring.x * 0.20 + ring.y * 0.17) * fade);
    ring = blot(length(p) + run.y * 0.10, size + room * 0.14, soft * 1.5);
    over(c, halo, (ring.x * 0.34 + ring.y * 0.20) * fade);

    vec2 disc = blot(r, size, soft);
    if (moon) {
        // the edge between light and dark, bent as on a ball
        float way = moonPhase < 4 ? 1.0 : -1.0, bend = cos(float(moonPhase) * 0.7853982);
        float lit = smoothstep(0.03, -0.03, way * p.x - bend * sqrt(max(size * size * 1.05 - p.y * p.y, 0.0)) + fine.z * 0.05);
        if (moonPhase == 0) lit = 1.0;
        float seas = smoothstep(0.02, 0.05, run.y + fine.x * 0.5), pits = smoothstep(0.16, 0.19, fine.w);
        vec3 face = mix(HEX(0xfaf5e0), HEX(0xb6cdd2), seas * 0.75);
        face = glaze(mix(face, HEX(0x8fa8c4), pits * 0.5), 1.0 + disc.y * 1.3);
        over(c, mix(HEX(0x2a3d74), face, lit), disc.x * mix(0.75, 1.0, lit));
    } else {
        vec3 heart = TIMES(0xfffdf0, 0xfff0b8, 0xfff2dc, 0xfffdf0), skin = TIMES(0xffd75e, 0xff8a34, 0xffa07a, 0xffd75e);
        float inner = smoothstep(0.35, 1.0, r / size + fine.x * 0.35);
        over(c, glaze(mix(heart, skin, inner * 0.85), 1.0 + disc.y * 1.1), disc.x);
    }
    outColor = vec4(c.rgb, c.a * tint.a);
#ifdef CLOUDS
    vec3 dir = normalize(ray);
    if (dir.y > 0.012 && cameraPosition.y < CLOUD_FLOOR && c.a > 0.01) outColor.a *= 1.0 - cloudsAlong(dir, 1.0e6).a;
#endif
}
#endif
