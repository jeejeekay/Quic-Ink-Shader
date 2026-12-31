#include "/lib/common.glsl"

#include "/lib/palette.glsl"

#ifdef VSH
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
#include "/lib/dome.glsl"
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
    shaft = smoothstep(0.55, 0.85, shaft) * smoothstep(-22.0, 38.0, up) * (1.0 - smoothstep(0.85, 0.99, abs(dir.y)));
    float time = frameTimeCounter, edge;
    // strokes on the inside of a ball: they had a point straight below where all of them ran together
    Strokes big = strokesOf(domeAt(drifting(dir, time * 0.010)), strokeLevel(time, vec4(0.0, 2.0, 4.0, 1.0)), 0.014);
    Strokes small = strokesOf(big.hills.wzxy, vec4(0.76, 0.70, 0.78, 0.80), 0.014);
    const float wet = float(WATER_WASH) * 0.01;
    float t = washes(0.58 - up / 66.0 - shaft * 0.2 + (big.hills.z - 0.5) * 0.35 * wet, 6.0, edge);
    vec3 ink = glazeFast(ramp4(water0, water1, water2, water3, t), thickness(big, small, 0.75 * wet, 1.0) + edge * 0.35 * wet) + grain(gl_FragCoord.xy);
    float open = max(smoothstep(0.0, 200.0, float(eyeBrightnessSmooth.y)), nightVision * 0.7);
    ink *= (0.10 + 0.90 * open) * (1.0 - blindness) * (1.0 - 0.8 * darknessFactor);
    return mix(color, ink, smoothstep(float(DIVE_SIGHT) * 0.32, float(DIVE_SIGHT), dist));
}

#ifdef GLOW
uniform sampler2D colortex8;
#endif

uniform sampler2D depthtex1; // without see-through blocks
// The game draws nothing that is nearer than 5 cm. With your eye right above the water that cuts away the part of the
// surface at your nose, and below a straight line across the screen you would see down into bare depths. There
// the surface goes on as it is just beyond that line.
#define LEVEL 0.8879 // of still water in its block
vec3 skim(vec3 color) {
    vec3 eye = gbufferModelViewInverse[3].xyz; // the bobbing of a walk
    float over_ = fract(cameraPosition.y + eye.y) - LEVEL;
    if (over_ <= 0.0 || over_ > 0.06) return color;
    vec4 v = gbufferProjectionInverse * vec4(uv * 2.0 - 1.0, -1.0, 1.0);
    vec3 dir = mat3(gbufferModelViewInverse) * (v.xyz / -v.z), ahead = -mat3(gbufferModelViewInverse)[2]; // dir: as far as one block ahead
    if (dir.y > -0.0001 || over_ / -dir.y > 0.0505) return color; // drawn already
    float level_ = dot(dir.xz, ahead.xz);
    if (level_ < 0.05) return color; // straight down
    const float edge = 0.053;
    vec3 spot = vec3(dir.xz * ((edge + over_ * ahead.y) / level_), -over_).xzy;
    vec4 p = gbufferProjection * vec4(transpose(mat3(gbufferModelViewInverse)) * spot, 1.0);
    vec2 at = p.xy / p.w * 0.5 + 0.5;
    if (at.y != clamp(at.y, 0.001, 0.999)) return color;
    at.x = clamp(at.x, 0.002, 0.998);
    float d = texture(depthtex0, at).r;
    // is it water that lies there?
    if (d >= texture(depthtex1, at).r || abs(gbufferProjection[3][2] / (d * 2.0 - 1.0 + gbufferProjection[2][2]) - edge) > 0.012) return color;
    vec2 beside = vec2(0.004, 0.0); // a bit of both sides, or it would be all streaks
    return mix(color, (texture(colortex0, at).rgb * 2.0 + texture(colortex0, at - beside).rgb + texture(colortex0, at + beside).rgb) * 0.25, 0.88);
}

#if INK_EDGES > 0
#define NOTES
uniform sampler2D colortex4;
uniform float viewWidth;
uniform float viewHeight;
// Soft ink along the edges of things. One over the distance changes evenly across any flat side, so a
// pixel is just the average of three around it, unless there is an edge: of a thing against what lies behind it, or
// between two sides. Only the nearer pixel gets ink. Broken up by the paint map, which lies still in the world
float edgeAt(float r, float w, float scale, float shift, vec2 px, vec2 rim) { // r: how wide, in pixels
    // whole pixels whose middle is exactly here, or slanting ground would get lines
    float a = floor(r * 0.5);
    vec2 one = vec2(0.0, r), two = vec2(-r, -a), three = vec2(r, a - r);
    // at the rim of the screen there is nothing on one side: there only those above and below, or left and right
    if (rim.x < r) { two = vec2(0.0, -r); three = vec2(0.0); if (rim.y < r) return 0.0; }
    else if (rim.y < r) { one = vec2(r, 0.0); two = vec2(-r, 0.0); three = vec2(0.0); }
    float sum = texture(depthtex1, uv + one * px).r + texture(depthtex1, uv + two * px).r + texture(depthtex1, uv + three * px).r;
    // how much an edge stands out goes by the angle that a pixel covers, not by the distance or the width of the line
    float pixel = 2.0 / (gbufferProjection[1][1] * viewHeight);
    return smoothstep(0.45 * pixel, 1.3 * pixel, 3.0 - (sum * 2.0 + 3.0 * (shift - 1.0)) / (scale * w));
}
vec3 ink(vec3 color) {
    float d = texture(depthtex1, uv).r;
    if (d >= 1.0) return color;
    float scale = gbufferProjection[3][2], shift = gbufferProjection[2][2], w = (d * 2.0 - 1.0 + shift) / scale; // one over the distance
    if (w > 1.1 || w < 0.0179) return color; // the hand; far off
    // how near it really is, not how far ahead: with a wide view that is half as much again at the sides
    vec2 aside = (uv * 2.0 - 1.0) / vec2(gbufferProjection[0][0], gbufferProjection[1][1]);
    float near_ = w / sqrt(1.0 + dot(aside, aside));
    // thick close by, thin and then gone with the distance: over four pixels at 3 blocks, two at 10 (at 1440 lines)
    float wide = (1.0 + 3.4 * min(near_ * 3.2, 1.0)) * max(viewHeight / 1440.0, 0.75), r = max(ceil(wide), 2.0);
    vec2 px = 1.0 / vec2(viewWidth, viewHeight), rim = min(uv, 1.0 - uv) / px;
    float line = edgeAt(r, w, scale, shift, px, rim);
    if (line <= 0.0) return color; // nearly all of the picture
    float kind = texture(colortex4, uv).g;
    if (abs(kind - KIND_THIN) < 0.05 || texture(depthtex0, uv).r < d) return color; // leaves; under water
    line = max(edgeAt(r - 1.0, w, scale, shift, px, rim), line * clamp(wide - r + 1.0, 0.0, 1.0)); // the outermost pixel only by half, or the width would jump
    vec4 p = gbufferProjectionInverse * vec4(vec3(uv, d) * 2.0 - 1.0, 1.0);
    vec3 world = (gbufferModelViewInverse * vec4(p.xyz / p.w, 1.0)).xyz + cameraPosition;
    float broken = 0.45 + 0.75 * smoothstep(0.25, 0.75, texture(paint, paperAt(world) / 19.0).x);
    line *= min(broken, 1.0) * float(INK_EDGES) * 0.01 * 1.15 * smoothstep(0.0179, 0.10, near_);
    return mix(color, color * color * vec3(0.55, 0.48, 0.66), min(line, 1.0));
}
#endif

#ifdef WATER_EDGE
#if INK_EDGES == 0
uniform float viewWidth;
uniform float viewHeight;
#endif
// A thin, pale line where water stands before something else: a stream before the sea, a spring before the sky. It comes from the
// depth picture, so it is closed and lies where the edge is. (Glass and ice have it, too: here they can't be told from water)
vec3 waterline(vec3 color) {
    float d = texture(depthtex0, uv).r;
    if (d >= texture(depthtex1, uv).r) return color;
    float scale = gbufferProjection[3][2], shift = gbufferProjection[2][2], w = (d * 2.0 - 1.0 + shift) / scale; // one over the distance
    if (w > 1.1 || w < 0.02) return color;
    float r = ceil((1.0 + 5.0 * min(w * 3.2, 1.0)) * viewHeight / 1440.0);
    vec2 px = r / vec2(viewWidth, viewHeight);
    if (min(min(uv.x, 1.0 - uv.x) / px.x, min(uv.y, 1.0 - uv.y) / px.y) < 1.0) return color;
    vec4 n = vec4(texture(depthtex0, uv + vec2(0.0, px.y)).r, texture(depthtex0, uv - vec2(0.0, px.y)).r, texture(depthtex0, uv + vec2(px.x, 0.0)).r, texture(depthtex0, uv - vec2(px.x, 0.0)).r);
    n = (w - (n * 2.0 - 1.0 + shift) / scale) / (w * r * 2.0 / (gbufferProjection[1][1] * viewHeight)); // how much further, in widths of a pixel
    float line = smoothstep(2.0, 5.0, max(n.x + n.y, n.z + n.w));
    // particles always face you squarely, water hardly ever does
    vec4 flat_ = abs(n);
    if (line <= 0.0 || max(min(flat_.x, flat_.y), min(flat_.z, flat_.w)) < 0.02) return color;
    // between two faces of the game's water there are holes a pixel wide: a real edge is still there a bit further on
    float most = max(max(n.x, n.y), max(n.z, n.w));
    vec2 on = n.x == most ? vec2(0.0, 1.0) : n.y == most ? vec2(0.0, -1.0) : n.z == most ? vec2(1.0, 0.0) : vec2(-1.0, 0.0);
    float past = texture(depthtex0, uv + on * (px + 2.0 / vec2(viewWidth, viewHeight))).r;
    if ((w - (past * 2.0 - 1.0 + shift) / scale) / (w * r * 2.0 / (gbufferProjection[1][1] * viewHeight)) < most * 0.5) return color;
    return mix(color, vec3(1.0), 0.55 * line * smoothstep(0.02, 0.06, w) * (0.60 + 0.40 * sqrt(max(color.r, max(color.g, color.b)))));
}
#endif

#if TEST_VIEW > 0
#ifndef NOTES
uniform sampler2D colortex4;
#endif
uniform sampler2D colortex5;

float distanceAt(float depth) {
    vec4 p = gbufferProjectionInverse * vec4(vec3(uv, depth) * 2.0 - 1.0, 1.0);
    return -p.z / p.w;
}
#endif

void main() {
    vec3 color = texture(colortex0, uv).rgb;
#if INK_EDGES > 0
    color = ink(color);
#endif
#ifdef WATER
#ifdef WATER_EDGE
    if (isEyeInWater == 0) color = waterline(color);
#endif
    color = isEyeInWater == 1 ? dive(color) : skim(color);
#endif
#ifdef GLOW
    // the halo. Never brighter than white, and quiet where the picture is bright already
    vec3 halo = texture(colortex8, uv).rgb * float(GLOW_STRENGTH) * 0.01 * (1.0 - blindness);
    // Next to a laser even a bright wall takes on its colour, and the glow stays in that colour however strong it is
    float most = max(halo.r, max(halo.g, halo.b));
    vec3 add = 1.0 - exp(-halo);
    if (most > 1.2) {
        float strong = smoothstep(1.2, 5.0, most);
        vec3 hue = halo / most;
        add = mix(add, hue * (1.0 - exp(-most)), strong);
        color *= mix(vec3(1.0), 0.25 + 0.75 * hue, strong * 0.85);
    }
    color += (1.0 - color) * add + grain(gl_FragCoord.xy) * step(0.001, halo.r + halo.g + halo.b);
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
        if (note.g > 0.25) {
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
