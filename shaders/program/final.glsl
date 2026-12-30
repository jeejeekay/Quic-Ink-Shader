#include "/lib/common.glsl"

#include "/lib/palette.glsl"

#ifdef VSH
uniform float sunAngle;
out vec2 uv;
flat out vec3 water0;
flat out vec3 water1;
flat out vec3 water2;
flat out vec3 water3;
void main() {
    gl_Position = ftransform();
    uv = gl_MultiTexCoord0.xy;
    waterColors(timeOfDay(sunAngle), water0, water1, water2, water3);
}
#endif

#ifdef FSH
uniform sampler2D colortex0;
#include "/lib/paint.glsl"
in vec2 uv;
flat in vec3 water0;
flat in vec3 water1;
flat in vec3 water2;
flat in vec3 water3;
layout(location = 0) out vec4 outColor;

uniform sampler2D depthtex0; // with see-through blocks
uniform sampler2D ripples;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelViewInverse;
uniform int isEyeInWater;
uniform float frameTimeCounter;
uniform ivec2 eyeBrightnessSmooth;
uniform float blindness;
uniform float darknessFactor;
uniform float nightVision;

// The sea from inside: what is far off is gone. This pass runs anyway, so it costs nothing on land.
vec3 dive(vec3 color) {
    float depth = texture(depthtex0, uv).r;
    vec4 p = gbufferProjectionInverse * vec4(vec3(uv, depth) * 2.0 - 1.0, 1.0);
    vec3 pos = p.xyz / p.w;
    float dist = depth < 1.0 ? length(pos) : 1000.0;
    if (dist < 1.0) return color; // the hand
    vec3 dir = mat3(gbufferModelViewInverse) * normalize(pos);
    float up = degrees(asin(clamp(dir.y, -1.0, 1.0)));
    // brighter upward, dark below, with shafts of light
    vec2 side = dir.xz / max(length(dir.xz), 0.001); // on a circle, so that it closes without a seam
    float shaft = texture(ripples, side * 0.8 + vec2(0.0, up * 0.0012)).b * 0.6 + texture(ripples, side * 1.4 + vec2(0.61, up * -0.001)).b * 0.5;
    shaft = smoothstep(0.55, 0.85, shaft) * smoothstep(-22.0, 38.0, up);
    float time = frameTimeCounter, edge;
    Strokes big = strokesAt(side * 15.0 + vec2(time * 0.10, up * 0.34 - time * 0.14), 38.0, 0.02, time, vec4(0.0, 2.0, 4.0, 1.0));
    Strokes small = strokesAt(side.yx * 11.0 + vec2(up * 0.22 + time * 0.12, 0.0), 15.0, 0.02, time, vec4(3.0, 0.5, 5.0, 2.0));
    const float wet = float(WATER_WASH) * 0.01;
    float t = washes(0.58 - up / 66.0 - shaft * 0.2 + (big.hills.z - 0.5) * 0.35 * wet, 6.0, edge);
    vec3 ink = glaze(ramp4(water0, water1, water2, water3, t), thickness(big, small, 0.75 * wet, 1.0) + edge * 0.35 * wet) + grain(gl_FragCoord.xy);
    float open = max(smoothstep(0.0, 200.0, float(eyeBrightnessSmooth.y)), nightVision * 0.7);
    ink *= (0.10 + 0.90 * open) * (1.0 - blindness) * (1.0 - 0.8 * darknessFactor);
    return mix(color, ink, smoothstep(float(DIVE_SIGHT) * 0.32, float(DIVE_SIGHT), dist));
}

#ifdef SKY
#ifdef CLOUDS
#ifdef WORLD_OVERWORLD
#define CLOUDS_BELOW
uniform float sunAngle;
uniform vec3 cameraPosition;
uniform float rainStrength;
#include "/lib/clouds.glsl"
// Flying above the clouds: they have to cover the sea, so they can't be part of the sky. Free down below
vec3 cloudsBelow(vec3 color) {
    float depth = texture(depthtex0, uv).r;
    vec4 p = gbufferProjectionInverse * vec4(vec3(uv, depth) * 2.0 - 1.0, 1.0);
    vec3 pos = p.xyz / p.w;
    float dist = length(pos);
    if (depth < 1.0 && dist < 1.0) return color; // the hand
    vec4 cloud = cloudsAlong(mat3(gbufferModelViewInverse) * (pos / dist), depth < 1.0 ? dist : 1.0e6);
    return color * (1.0 - cloud.a) + cloud.rgb;
}
#endif
#endif
#endif

#ifdef GLOW
uniform sampler2D colortex8;
#endif

#if TEST_VIEW > 0
uniform sampler2D colortex4;
uniform sampler2D colortex5;
uniform sampler2D depthtex1; // without see-through blocks

float distanceAt(float depth) {
    vec4 p = gbufferProjectionInverse * vec4(vec3(uv, depth) * 2.0 - 1.0, 1.0);
    return -p.z / p.w;
}
#endif

void main() {
    vec3 color = texture(colortex0, uv).rgb;
#ifdef WATER
    if (isEyeInWater == 1) color = dive(color);
#endif
#ifdef CLOUDS_BELOW
    if (cameraPosition.y >= CLOUD_FLOOR && isEyeInWater == 0 && blindness + darknessFactor < 0.01) color = cloudsBelow(color);
#endif
#ifdef GLOW
    // the halo. Never brighter than white, and quiet where the picture is bright already
    vec3 halo = texture(colortex8, uv).rgb * float(GLOW_STRENGTH) * 0.01 * (1.0 - blindness);
    color += (1.0 - color) * (1.0 - exp(-halo)) + grain(gl_FragCoord.xy) * step(0.001, halo.r + halo.g + halo.b);
#endif
#if TEST_VIEW == 1
    // What the pack knows. Grey: blocks, green: Create, pink: everything the game draws by itself
    // (mobs, bosses, items), yellow: glows, blue tint: water, white tint: glass, dark: sky
    float grey = dot(color, vec3(0.3, 0.5, 0.2)) * 0.8 + 0.2;
    float depth = texture(depthtex1, uv).r;
    vec4 note = texture(colortex4, uv);
    vec4 front = texture(colortex5, uv);
    vec3 view = vec3(0.04, 0.05, 0.10);
    if (depth < 1.0) {
        view = vec3(1.0, 0.25, 0.75) * grey;
        if (sameSpot(note.b, distanceAt(depth))) {
            if (near(note.g, KIND_BLOCK)) view = vec3(grey);
            if (near(note.g, KIND_CREATE)) view = vec3(0.3, 1.0, 0.4) * grey;
            view = mix(view, vec3(1.0, 0.85, 0.1), clamp(note.r, 0.0, 1.0));
        }
    }
    if (sameSpot(front.r, distanceAt(texture(depthtex0, uv).r)))
        view = mix(view, near(front.g, KIND_WATER) ? vec3(0.1, 0.4, 1.0) : vec3(1.0), 0.5);
    color = view;
#elif TEST_VIEW == 2
    // Distance: light near, dark far, red where nothing is
    float depth = texture(depthtex0, uv).r;
    color = depth < 1.0 ? vec3(exp(-distanceAt(depth) * 0.02)) : vec3(0.4, 0.0, 0.0);
#endif
    outColor = vec4(color, 1.0);
}
#endif
