// See-through blocks. Water gets the ink look: turquoise over a bright floor, deeper and darker,
// and a veil that hides whatever sinks. All of it happens here, where the water is drawn, by reading
// the depth picture: no pass over the whole screen, so it costs only where there is water.
#include "/lib/common.glsl"

#ifdef VSH
#include "/lib/held.glsl"
#include "/lib/shore.glsl"
#include "/lib/paper.glsl"
in vec3 mc_Entity;
uniform mat4 gbufferModelViewInverse;

out vec2 texcoord;
out vec2 lmcoord;
out vec4 tint;
out vec3 seenPos;
flat out float upward;
out vec2 place;
flat out int blockId;
flat out ivec3 cell; // this block in the world
flat out vec2 fall; // how steeply a stream slopes, and where to
out float open_; // 1 on a side with open air above it, 0 where more water stands on it
out vec4 brink; // on a side, for the height of its edge right above each spot (see stream()): that height where a corner knows it,
// else the mean; how much the edge climbs from the mean to its ends; which end, for a foot; and the share of the edge, 0 at the foot
out float meet; // 1 where still and flowing water meet: each goes over into the other toward there
flat out float turned; // how much light this side or slope gets
out float level_; // on top: how high the water stands in its block
out vec4 biome; // its colour, and how much of it shows
uniform sampler2D gtexture;
in vec4 mc_midTexCoord;
in vec4 at_midBlock; // from here to the middle of the block, in 64ths

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    blockId = int(mc_Entity.x + 0.5);
    vec4 at = gl_Vertex;
    vec3 middle = (gbufferModelViewInverse * (gl_ModelViewMatrix * at)).xyz + at_midBlock.xyz / 64.0;
    cell = ivec3(floor(middle + cameraPosition));
    // Every sea has two faces nobody sees: the back of its surface and, at the bottom of the world, its underside.
    // The graphics card throws them away, but only after their corners are worked out: so that ends here. All four corners
    // must come to the same answer, or half a surface is left with nonsense for colours: so it goes by the block, not the corner
    if (blockId == ID_WATER && abs(gl_Normal.y) > 0.98) {
        float y = (gbufferModelViewInverse * (gl_ModelViewMatrix * at)).y + cameraPosition.y, above = float(cell.y) - cameraPosition.y; // the bottom of its block over your eye
        if (gl_Normal.y > 0.0 ? above > 0.3 : above < -1.3) {
            gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
            return;
        }
    }
    // The far walls of a body of water, seen from inside through its near ones or its surface, lie in it like panes of glass. The
    // eye is on the inner side of such a wall when the middle of its block is; all four corners have the same answer
    if (isWater(blockId) && abs(gl_Normal.y) < 0.02 && isEyeInWater == 0) {
        vec3 to = (gbufferModelViewInverse * (gl_ModelViewMatrix * at)).xyz, inward = abs(gl_Normal) * at_midBlock.xyz;
        if (dot(to, inward) < 0.0) {
            gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
            return;
        }
    }
    open_ = 0.0;
    brink = vec4(0.0);
    meet = 0.0;
    level_ = 0.5 - at_midBlock.y / 64.0;
    // (not from gl_Color.a: that differs from corner to corner, and each of a side's two triangles took it from another one)
    turned = abs(gl_Normal.y) < 0.5 ? (abs(gl_Normal.z) > 0.5 ? 0.84 : 0.68) : clamp(1.0 + dot(gl_Normal.xz, vec2(0.45, 0.70)), 0.80, 1.16); // (not more, or a steep block looks like a dark pane) slopes to the south and east are lighter
    fall = gl_Normal.y > 0.5 ? gl_Normal.xz / gl_Normal.y : vec2(0.0);
    if (isWater(blockId) && abs(gl_Normal.y) < 0.5) {
        // the picture runs down a side as far as the side is high
        vec2 half_ = abs(texcoord - mc_midTexCoord.xy) * vec2(textureSize(gtexture, 0));
        // (by its height, not by the picture: where the edge drops steeply its low end lies below the middle of the picture, too. The
        // lowest water there is stands 0.037 high)
        bool foot = level_ < 0.03;
        float half_v = 0.5 * half_.y / max(half_.x, 0.001), own = level_;
        if (!foot) { // (exactly, at_midBlock is too coarse)
            float y = (gbufferModelViewInverse * (gl_ModelViewMatrix * at)).y + cameraPosition.y;
            own = y - floor(y - level_ + 0.5);
        }
        // The middle of the picture is the mean of all four corners, so each corner can tell the height of the edge on average.
        // An upper one also knows by how much the edge climbs along the side; a lower one leaves that at 0, and over() makes up for it
        float mean = foot ? 2.0 * half_v : 2.0 * (own - half_v), end = abs(gl_Normal.x) > 0.5 ? -sign(at_midBlock.z) : -sign(at_midBlock.x);
        open_ = blockId > ID_WATER && blockId < ID_WATER + 8 ? 1.0 : 1.0 - step(0.96, mean);
        // (the mean is off by up to a hundredth of a block, as the mesh rounds the picture: a whole line of the ripples. So the
        // edge itself must come from the upper corners alone: there it is exact)
        brink = foot ? vec4(mean, 0.0, end, 0.0) : vec4(own, (own - mean) * end, 0.0, 1.0);
        // The game sets a side back by 0.001, and its mesh rounds that down to 2048ths: where two blocks of water meet in a corner
        // the ground showed through a crack. Closed, but never quite up to the next block, or it would flicker with glass that
        // stands there; so only close by, where the depth is fine enough
        vec3 out_ = max(gl_Normal, 0.0) * 0.0014 + min(gl_Normal, 0.0) * 0.0009;
        // (and a hair wider and higher than it is, so that no bright dots show along its edges)
        out_ += vec3(abs(gl_Normal.z) * end, foot ? 0.0 : 0.4, abs(gl_Normal.x) * end) * 0.0007;
        at.xyz += out_ * (1.0 - smoothstep(4.0, 10.0, length((gl_ModelViewMatrix * at).xyz)));
        if (foot) at.y -= 0.004; // and it leaves a gap below it, a row of dark dots
    }
    // The height of a corner comes from all the water round it, a source counting ten times as much as a stream. So where both
    // meet it is lower than still water (8/9) and higher than any stream alone (7/9), or what a spring by itself has beside its stream
    if (isWater(blockId) && blockId < ID_WATER + 8 && (gl_Normal.y > 0.5 || brink.w > 0.5)) {
        float y = (gbufferModelViewInverse * (gl_ModelViewMatrix * gl_Vertex)).y + cameraPosition.y, high = y - floor(y - level_ + 0.5) + 0.00125;
        meet = blockId == ID_WATER ? 1.0 - step(0.8873, high) * step(high, 0.9) : max(step(0.785, high) * step(high, 0.95), step(abs(high - 0.7436), 0.001));
    }
    vec4 view = gl_ModelViewMatrix * at;
    gl_Position = gl_ProjectionMatrix * view;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    tint = vec4(gl_Color.rgb * gl_Color.a, 1.0); // alpha: the shade in the corners (separateAo)
#ifdef WATER_EDGE
    nook = nookIs = vec4(0.0);
#ifdef SEA_Y
    if (isWater(blockId) && cell.y == SEA_Y) {
#else
    if (isWater(blockId)) {
#endif
        bool still = gl_Normal.y > 0.5 && blockId == ID_WATER, near_ = true;
        if (still) {
            float y = (gbufferModelViewInverse * view).y + cameraPosition.y;
            near_ = shoreCorner(at_midBlock.xyz, y - floor(y + at_midBlock.y / 64.0), 1.0 - gl_Color.a);
        }
        // Only what touches land is ever asked for: the open sea writes nothing
        if (near_ && gl_Normal.y > -0.5) writeWater(middle);
    }
#endif
    seenPos = (gbufferModelViewInverse * view).xyz; // whole matrix: the bobbing of a walk is a shift, too
    upward = gl_Normal.y;
    place = paperAt(seenPos + cameraPosition);
    lmcoord.x = withHeld(lmcoord.x, seenPos);
    bendWorld(seenPos, view, gl_Position);
    // the biome's own colour, as light as the ink it replaces. An odd one (a toxic cave) always shows
    vec3 own = tint.rgb / max(max(tint.r, tint.g), max(tint.b, 0.01));
    biome = vec4(own / dot(own, vec3(0.33)), max(float(WATER_BIOME) * 0.01, smoothstep(0.45, 0.8, distance(own, vec3(0.28, 0.52, 1.0)))));
}
#endif

#ifdef FSH
#include "/lib/fog.glsl"
#include "/lib/palette.glsl"
#include "/lib/liquid.glsl"
#include "/lib/lava.glsl"
uniform sampler2D gtexture;
uniform sampler2D lightmap;
uniform sampler2D ripples; // r, g slope, b height of the ripples; a the grain of the paper
uniform sampler2D depthtex1; // everything solid
uniform sampler2D colortex4;
uniform mat4 gbufferModelViewInverse;
uniform vec3 skyColor;
uniform float viewWidth;
uniform float viewHeight;

in vec2 texcoord;
in vec2 lmcoord;
in vec4 tint;
in vec3 seenPos;
flat in float upward;
#define viewDist (1.0 / gl_FragCoord.w)
in vec2 place;
flat in int blockId;
flat in ivec3 cell;
flat in vec2 fall;
flat in float turned;
in float open_;
in vec4 brink;
in float meet;
in float level_;
in vec4 biome;
#include "/lib/shore.glsl"

// More of what is worked out once per frame (see lib/liquid.glsl)
uniform vec3 seaSky0; // from the horizon up
uniform vec3 seaSky1;
uniform vec3 seaSky2;
uniform vec3 seaSky3;
uniform vec4 seaLevelBig;
uniform vec4 seaLevelSmall;

// Blended as "ONE ONE_MINUS_SRC_ALPHA": colours go out already multiplied by how much they cover
#if TEST_VIEW > 0
/* RENDERTARGETS: 0,6,5 */
layout(location = 2) out vec4 outNote;
#else
/* RENDERTARGETS: 0,6 */
#endif
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outGlow;


// the biome's colour, as light as the ink was
vec3 local(vec3 c) { return biome.a > 0.0 ? mix(c, biome.rgb * dot(c, vec3(0.33)), biome.a) : c; }

// long strokes that run with the water. along, across: where, in blocks. x: how pale, y: how dark
vec2 combed(float along, float across, float time, float blur) {
    vec4 h = texture(paint, vec2(across / 2.6, (along - time) / 6.0));
    return smoothstep(vec2(0.70, 0.64) - blur, vec2(0.70, 0.64) + blur, h.xz);
}
void stream(inout vec3 thin, inout float cover, vec2 at, float time, float far, float runs) {
    float there = runs * (1.0 - smoothstep(40.0, 64.0, far)), y = seenPos.y + cameraPosition.y, pale = 0.0, dark = 0.0, steep = length(fall);
    vec2 world = seenPos.xz + cameraPosition.xz;
    float blur = 0.02 + far * 0.004;
    // ripples: fine, bent lines, two sets that run at different speeds. They lie across the slope, at even heights, and the
    // height goes on from block to block: so they run downstream everywhere without a break
    float ripple = smoothstep(0.03, 0.08, steep), h = y * 9.0, drop = 0.0, climb = 0.0;
    if (upward < 0.5) {
        // over the edge they go on, from the very place where they reach it
        float share = open_ * brink.w, base = floor(y - level_ + 0.5), slant = brink.y / max(brink.w, 0.02);
        h = base + brink.x + slant * brink.z;
        drop = max(h - y, 0.0);
        h = h * 9.0 - drop * 0.8;
        climb = min(abs(slant) * 2.0, 1.0);
        ripple = blockId > ID_WATER && blockId < ID_WATER + 8 ? smoothstep(0.08, 0.35, share) : 0.0;
        vec2 c = combed(-y * 0.8, (world.x + world.y) * 1.2, time * 2.4, blur) * (1.0 - smoothstep(0.0, 0.6, share));
        pale = c.x * 0.45; dark = c.y * 0.35;
    }
    // they begin softly where the stream leaves still water
    ripple *= 1.0 - smoothstep(0.55, 1.0, upward < 0.5 ? meet / max(brink.w, 0.02) : meet);
    if (ripple > 0.0) {
        // (on a side: bent more and more the further down, or they would be drawn out into straight stripes)
        vec4 bend = texture(paint, world / 10.0 + drop * vec2(0.17, 0.11));
        // Each hangs over the edge as a drip that gets thinner and ends, one sooner, one later. Where the edge is steep many
        // of them come over it close together: there they are short
        vec2 thick = vec2(0.055, 0.03);
        if (drop > 0.0) {
            float long_ = (0.10 + 0.55 * texture(paint, world / 1.7).y) * mix(1.0, 0.55, smoothstep(0.1, 0.6, climb)), left = clamp(1.0 - drop / long_, 0.0, 1.0);
            thick *= left; ripple *= smoothstep(0.0, 0.45, left);
        }
        vec2 two = vec2(h + time * 0.8 + bend.x * 1.6, h + time * 1.15 + bend.z * 1.6 + 0.4), w2 = fwidth(two), d = abs(fract(two) - 0.5);
        vec2 lines = 1.0 - smoothstep(thick - w2 * 0.5, thick + w2, d);
        pale = max(pale, max(lines.x * 0.85, lines.y * 0.45) * ripple * (1.0 - smoothstep(0.25, 0.7, max(w2.x, w2.y))));
    }
    pale *= there; dark *= there;
    thin = mix(thin, thin * vec3(0.62, 0.74, 0.86), dark);
    thin = mix(thin, mix(seaInk0, vec3(1.0), 0.75), pale * 0.75);
    cover = mix(cover, 0.92, max(pale, dark) * 0.6);
}

vec4 inkWater() {
    float far = length(seenPos);
    vec3 dir = seenPos / far;
    vec3 light = texture(lightmap, lmcoord).rgb;
    // out in the open the ink colours are what they are; in a cave they are as dark as the cave
    vec3 lit = mix(light, vec3(1.0), smoothstep(0.35, 0.9, lmcoord.y));

    // the swell: two layers that drift apart, gone where they would only flicker
    vec2 at = place;
    float calm = 1.0 / (1.0 + far * far * 0.00025), time = frameTimeCounter;
    vec4 r1 = texture(ripples, at / 42.0 + time * vec2(0.010, 0.005));
    vec4 r2 = texture(ripples, (at.yx * vec2(1.0, -1.0)) / 25.0 + time * vec2(-0.008, 0.012));
    vec2 slope = (r1.rg * 2.0 - 1.0) + (r2.gr * 2.0 - 1.0) * vec2(-0.6, 0.6);
    float height = (r1.b * 0.62 + r2.b * 0.38) * 2.0 - 1.0;

    // the paint: broad strokes and small ones that cross them, all pushed about by the swell
    const float wet = float(WATER_WASH) * 0.01;
    // one size close by and one far off, where the small one would only flicker. Both lie still in the world.
    // Only a narrow ring needs both: they are the dearest part of the water
    float pixel = far * 2.0 / (gbufferProjection[1][1] * viewHeight) / max(sqrt(abs(dir.y)), 0.12);
    float away = smoothstep(110.0, 160.0, length(seenPos.xz));
    // One look gives everything: the broad strokes, and small ones cut from the same maps at other heights
    vec2 a = at + slope * 1.5 + downhill(time, 0.42);
    Strokes big;
    if (away < 1.0) big = strokesCut(a, 125.0, pixel, seaLevelBig);
    if (away > 0.0) {
        Strokes big2 = strokesCut(a, 340.0, pixel, seaLevelBig);
        big = away < 1.0 ? blend(big, big2, away) : big2;
    }
    Strokes small = strokesOf(big.hills.wzyx, seaLevelSmall, clamp(pixel * 0.09, 0.004, 0.30));
    float thick = 0.94 + (thickness(big, small, 0.80 * wet, 0.35) - 1.0);

    if (isEyeInWater == 1) { // from below: a bright window upward, thin paint across it
        float up = smoothstep(0.12, 0.62, dir.y);
        float glint = smoothstep(0.24, 0.29, height + (small.hills.z - 0.5) * 0.35);
        vec3 paint_ = glazeFast(mix(mix(seaInk1, seaInk0, up * 0.7), seaBleedB, big.wet.y * 0.22), thick);
        float rims = max(max(big.rim.x, big.rim.y), max(small.rim.x, big.rim.z));
        float over = mix(0.92, float(SURFACE_BELOW) * 0.01 * (0.45 + 0.45 * thick), up) + rims * 0.22;
        // Seen from the dark side: the paint lets through only a part of the day, less and less the flatter you look and the deeper you are.
        // (Before, the game's own water fog did that)
        vec3 dim = vec3(0.70, 0.94, 1.22) * mix(0.46, 0.55, up) * (0.45 + 0.55 * exp2(-max(seenPos.y, 0.0) * 0.045));
        vec3 day = mix(light, vec3(1.0), 0.30 * smoothstep(0.35, 0.9, lmcoord.y));
        return vec4(mix(local(paint_) * dim, seaLight * 0.62, glint * 0.50) * day, clamp(max(max(over, 0.72), glint * 0.55), 0.0, 0.96));
    }

    // what is behind the water: how far through it, and how deep below the surface
    vec2 uv = gl_FragCoord.xy / vec2(viewWidth, viewHeight);
    float depth = texture(depthtex1, uv).r;
    float path = 1000.0, down = 1000.0, floorLight = 0.0;
    bool creature = false;
    if (depth < 1.0) {
        float backDist = gbufferProjection[3][2] / (depth * 2.0 - 1.0 + gbufferProjection[2][2]);
        path = max(backDist - viewDist, 0.0) * far / viewDist;
        down = path * -dir.y;
        vec4 note = texture(colortex4, uv);
        creature = note.g < 0.25;
        // as bright as the block would be by day, or the turquoise would go out at night
        floorLight = creature ? 0.0 : note.b / max(dot(light, vec3(0.33)), 0.2);
    }
    // Water that runs, and every side, is a sheet: a second wash over whatever is behind it, be it land, the sea or
    // the void. Taken for deep it would be painted like the sea behind it, and be gone. (The sea itself is tilted, too,
    // where more runs in, but there it stands higher than any stream.) Shallow water looks the same, so they fit together
#ifdef SEA_Y
    bool aloft = cell.y > SEA_Y; // poured out above the sea: as pale as a stream, or it would be lost before it
#else
    const bool aloft = false;
#endif
    float runs = upward < 0.5 || blockId > ID_WATER || aloft ? 1.0 : step(0.004, dot(fall, fall) * 250.0) * (1.0 - smoothstep(0.84, 0.875, level_));
    path = mix(path, min(path, 3.0), runs);
    down = mix(down, min(down, 1.5), runs);
    float sheet = max(runs, 1.0 - smoothstep(1.2, 4.0, down));

    // colour by depth. Turquoise is light that comes back from the floor, so a creature gets none
    float d = (creature ? 1000.0 : max(down, path * 0.30)) * (24.0 / float(VEIL_END));
    float t = d < 4.0 ? d * 0.04 : d < 14.0 ? 0.16 + (d - 4.0) * 0.029 : d < 30.0 ? 0.45 + (d - 14.0) * 0.0219 : min(0.8 + (d - 30.0) * 0.0067, 1.0);
    float edge;
    // what runs over the rest is paler than the sea, the thinner the paler: so it shows before other water, and through it. A side starts in the
    // colour of the top and gets its own shade toward its foot
    float body = runs * (1.0 - smoothstep(48.0, 96.0, far)) * (blockId > ID_WATER ? 1.0 - smoothstep(0.0, 1.0, meet) : 1.0), rim = upward < 0.5 ? smoothstep(0.0, 1.0, brink.w * open_) : 0.0;
    t = mix(mix(t, 0.27, sheet), 0.14 + 0.14 * clamp(upward < 0.5 ? brink.x : level_, 0.0, 1.0), body);
    t = washes(t + (big.hills.z - 0.5) * 0.30 * wet * max(sheet, smoothstep(0.5, 9.0, d)) - height * 0.03 * calm, 6.0, edge);
    // other pigments bleed in, wet in wet
    vec3 ink = ramp4(seaInk0, seaInk1, seaInk2, seaInk3, t);
    ink = mix(ink, seaBleedA * (1.15 - 0.55 * t), big.wet.x * smoothstep(0.35, 0.95, big.hills.x) * 0.20 * wet);
    ink = mix(ink, seaBleedB * (1.20 - 0.35 * t), big.wet.y * smoothstep(0.35, 0.95, big.hills.y) * (0.08 + 0.24 * t) * wet);
    thick += edge * 0.28 * wet;
    ink = glazeFast(ink, thick);

    // the veil. It ends at exactly 1: what is below is gone, not just faint. Its edge runs like wet paint
    float veil = max(smoothstep(float(VEIL_START), float(VEIL_END), down), smoothstep(float(VEIL_START) * 1.5, float(VEIL_END) * 1.42, path));
    float run = creature ? 0.0 : (big.hills.w - 0.5) * wet * 0.45;
    veil = clamp(veil + run * veil * (1.0 - veil) * 4.0, 0.0, 1.0);
    // thin water: strokes over what lies below, stronger where the paint is thick
    // denser from above than from below (Jake): you look at the paint, not through it
    float cover = clamp((0.80 + 0.18 * smoothstep(0.0, 7.0, path)) * (0.82 + 0.18 * thick) * float(WATER_COVER) * 0.01, 0.0, 0.97);
    vec3 thin = creature ? seaInk3 * 0.8 : mix(seaInk3 * 0.9, ink, 0.6 + 0.4 * smoothstep(0.08, 0.45, floorLight));
    // the blocks below show their picture and their shaded sides through the paint, or they would be one flat patch
    if (!creature && depth < 1.0) thin *= 0.84 + 0.44 * min(floorLight, 0.9);
    if (sheet > 0.0 && !creature) {
        cover *= mix(1.0, upward < 0.5 ? 0.84 : 0.76, sheet);
        if (runs > 0.0 && far < 64.0) stream(thin, cover, at, time, far, runs);
        thin *= mix(turned, 1.0, upward < 0.5 ? 0.25 + 0.65 * rim : 0.0);
        cover = mix(cover, upward < 0.5 ? mix(0.68, 0.72, rim) : 0.72, body);
    }
    float alpha = mix(cover, 1.0, veil);
    vec3 color = mix(thin * cover, ink, veil) / max(alpha, 0.001);
    color = local(color) * lit;

#if WATER_SHINE > 0 || SUN_SHINE > 0 || WHITE_SHINE > 0
    if (upward > 0.5 && dir.y < 0.0) { // (seen from below it has no shine)
        const float shine = float(WATER_SHINE) * 0.01;
        vec3 normal = normalize(vec3(-slope.x, 11.0 / max(calm, 0.12), -slope.y));
        vec3 mirror = reflect(dir, normal);
        mirror.y = abs(mirror.y);
        float open = smoothstep(0.55, 0.95, lmcoord.y);
        // the sky in the water, more of it the flatter you look
        float facing = 1.0 - clamp(-dir.y, 0.0, 1.0);
        float glass = (0.02 + 0.55 * facing * facing * facing * facing * facing) * shine * open;
#ifdef PAINTED_SKY
        vec3 mirrored = ramp4(seaSky0, seaSky1, seaSky2, seaSky3, sqrt(mirror.y) * 0.95);
#else
        vec3 mirrored = mix(fogColor, skyColor, smoothstep(0.0, 0.7, mirror.y));
#endif
        // painted as well, or the far sea would be plain grey
        color = mix(color, glazeFast(mirrored, 0.55 + 0.75 * thick), glass);
        // light on the crests: strokes where the paper was left white
        float lift = height * 0.8 + (small.hills.z - 0.5) * 0.62;
        float crest = smoothstep(0.33, 0.33 + 0.06 + min(pixel * 0.1, 0.3), lift) * smoothstep(0.25, 0.75, calm) * 0.40 * open * float(WHITE_SHINE) * 0.01;
        // and the path of the sun or the moon: left white, like paper
        vec3 toLight = sunAt(sunAngle) * (sunAngle < 0.5 ? 1.0 : -1.0);
        float g = 0.0, toward = dot(mirror, toLight), lampUp = smoothstep(-0.02, 0.10, toLight.y) * (1.0 - rainStrength);
        if (lampUp > 0.0 && toward > 0.80) {
            vec3 flat_ = normalize(mirror * vec3(1.0, 0.25, 1.0)), lamp = normalize(toLight * vec3(1.0, 0.25, 1.0));
            g = min((exp2((toward - 1.0) * 130.0) * 0.32 + exp2((dot(flat_, lamp) - 1.0) * 606.0) * 0.5) * 1.5, 1.0) * lampUp * open * float(SUN_SHINE) * 0.01;
            // the shapes belong to the water, the light only decides which of them shine
            float shape = small.hills.x * 0.55 + (height * 0.5 + 0.5) * 0.45;
            g = smoothstep(-0.03 - pixel * 0.02, 0.03 + pixel * 0.02, shape - (1.02 - g * 0.85)) * 0.75;
        }
        color = mix(mix(color, mix(seaInk0, vec3(1.0), 0.35) * lit, crest), seaLight, g);
        alpha = max(alpha, max(max(glass, g), crest));
    }
#endif
#ifdef WATER_EDGE
    // where it meets the land: thin, pale paint that laps to and fro and runs out softly into the water
#ifdef SEA_Y
    float shore = upward > 0.5 && far < 110.0 && cell.y == SEA_Y ? shoreAt() : 1.0;
#else
    float shore = upward > 0.5 && far < 110.0 ? shoreAt() : 1.0;
#endif
    if (shore < 0.5) {
        float lap = 0.5 + 0.5 * sin(time * 0.9 + big.hills.w * 14.0), ragged = texture(paint, at / 9.0).x;
        float wide = 0.17 + 0.08 * lap + 0.18 * ragged, soft = 0.02 + pixel * 0.5;
        float there = 1.0 - smoothstep(60.0, 110.0, far);
        // toward flowing water it gets narrower and ends in a point
        float taper = 1.0 - meet;
        taper = sqrt(taper) * (0.4 + 0.6 * taper);
        wide *= taper; there *= smoothstep(0.0, 0.2, taper);
        float pale = 1.0 - smoothstep(wide * 0.55 - soft, wide * 0.55 + soft, shore);
        // paint that dries leaves its colour in a line at its edge, and fades outward from there
        float pool = (1.0 - pale) * (1.0 - smoothstep(wide * 0.55, wide + 0.06 * taper + 0.001, shore));
        vec3 foam = mix(seaInk0, vec3(1.0), 0.72) * lit * (0.75 + 0.35 * light);
        color = mix(color, local(seaInk2) * lit, pool * 0.55 * there);
        color = mix(color, foam, pale * 0.80 * there);
        float a = max(pale * 0.80, pool * 0.60) * there;
        alpha = max(alpha, a);
    }
#endif
    return vec4(color + grain(gl_FragCoord.xy), alpha);
}

// What fish tanks and glass pipes hold, and pools of other liquids
vec4 otherLiquid(inout vec3 shine) {
    vec4 pic = texture(gtexture, texcoord);
    vec3 light = texture(lightmap, lmcoord).rgb, world = seenPos + cameraPosition;
    float far = length(seenPos), time = frameTimeCounter;
    bool tank = blockId >= ID_TANK_PIPE;
    if (tank && pic.a < 0.6) return vec4(pic.rgb * tint.rgb * light, pic.a); // the glass
    int look = blockId < ID_TANK ? 0 : (blockId - ID_TANK) / 16;
    if (tank && look == 1) { // lava. See-through, or it would hide the fish
        vec3 hot = pic.rgb;
#ifdef LAVA
        hot = liveLava(pic.rgb, lavaFlow(place * 3.0, time), far, shine);
#else
        shine = hot * vec3(1.0, 0.80, 0.55) * 0.8;
#endif
        shine *= 0.45;
        return vec4(hot * max(light, vec3(0.9)), 0.45);
    }
    bool water = tank && look == 0;
#ifndef WATER
    return pic * vec4(tint.rgb * light, 1.0);
#endif
#ifndef LIVING_LIQUIDS
    if (!water) return pic * vec4(tint.rgb * light, 1.0); // as the game has it
#endif
    Liquid l = liquidOf(!tank ? blockId - ID_LIQUIDS : look == 2 ? LIQUID_VOID : LIQUID_WATER);
    // the water of each habitat has a colour of its own
    if (water) l.ink = mix(l.ink, biome.rgb * dot(l.ink, vec3(0.33)), 0.65 * smoothstep(0.10, 0.45, distance(biome.rgb / max(max(biome.r, biome.g), biome.b), vec3(0.28, 0.52, 1.0))));
    vec4 hills = tank ? tankHills(world, time) : texture(paint, (place + downhill(time, 0.35)) / 22.0);
    vec4 color = liquidPaint(l, hills, clamp(far * (tank ? 0.0025 : 0.0030), 0.012, 0.25), time);
    if (tank) color.a = min(color.a * color.a * 0.76, 0.70); // clear enough to see the fish; there are two sides to look through
#ifdef WATER_EDGE
    if (water && upward > 0.5 && blockId >= ID_TANK && far < 110.0) {
        ivec4 on = (ivec4(blockId - ID_TANK) >> ivec4(3, 1, 0, 2)) & 1; // joined in the west, east, north, south
        liquidRim(color, l, tankEdge(fract(world.xz), vec4(1 - on)), 0.075, hills.w, 0.006 + far * 0.0012);
    }
#endif
    shine = color.rgb * l.glow * color.a;
    return vec4(color.rgb * max(light, vec3(l.glow * 1.4)), color.a);
}

void main() {
    vec4 color;
    vec3 shine = vec3(0.0);
#ifdef WATER
    if (isWater(blockId)) color = inkWater();
    else
#endif
    if (blockId > ID_LIQUIDS) color = otherLiquid(shine);
    else color = texture(gtexture, texcoord) * tint * vec4(texture(lightmap, lmcoord).rgb, 1.0);
    float dist = fogDistance(seenPos);
    outColor = vec4(gameFog(color.rgb, dist, seenPos) * color.a, color.a);
    outGlow = vec4(shine * gameFogFade(dist), color.a); // covers what glows behind it as much as it covers the rest
#if TEST_VIEW > 0
    outNote = vec4(viewDist, isWater(blockId) ? KIND_WATER : KIND_GLASS, 0.0, 1.0);
#endif
}
#endif
