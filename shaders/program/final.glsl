#include "/lib/common.glsl"

#include "/lib/palette.glsl"

#ifdef VSH
#include "/lib/turn.glsl"
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjection;
uniform float sunAngle;
uniform float viewHeight;
out vec2 uv;
flat out vec2 turn;
flat out vec3 water0;
flat out vec3 water1;
flat out vec3 water2;
flat out vec3 water3;
void main() {
    gl_Position = ftransform();
    uv = gl_MultiTexCoord0.xy;
    turn = ditherTurn(gbufferModelViewInverse, gbufferProjection[1][1], viewHeight);
    waterColors(timeOfDay(sin(sunAngle * 6.2831853)), water0, water1, water2, water3);
}
#endif

#ifdef FSH
uniform sampler2D colortex0;
#include "/lib/dither.glsl"
in vec2 uv;
flat in vec2 turn;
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
    float up = degrees(asin(clamp(dir.y, -1.0, 1.0))), dot_ = dots(gl_FragCoord.xy, turn);
    // brighter upward, dark below, with shafts of light
    float side = atan(dir.x, dir.z);
    float shaft = texture(ripples, vec2(side * 0.8 + up * 0.0012, 0.37)).b * 0.6 + texture(ripples, vec2(side * 1.4 - up * 0.001, 0.61)).b * 0.5;
    shaft = smoothstep(0.55, 0.85, shaft) * smoothstep(-22.0, 38.0, up);
    vec3 ink = ramp4(water0, water1, water2, water3, shades(0.60 - up / 62.0 - shaft * 0.2, 7.0, dot_));
    float open = max(smoothstep(0.0, 200.0, float(eyeBrightnessSmooth.y)), nightVision * 0.7);
    ink *= (0.10 + 0.90 * open) * (1.0 - blindness) * (1.0 - 0.8 * darknessFactor);
    return mix(color, ink, smoothstep(float(DIVE_SIGHT) * 0.32, float(DIVE_SIGHT), dist));
}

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
