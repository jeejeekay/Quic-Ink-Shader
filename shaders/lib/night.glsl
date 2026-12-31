// The clear night of the overworld: the Milky Way, and the other planets of the pack on their ways round the sun.

#ifdef PLANETS
// The game's sky has the sun on a circle; the planets run near that same circle. Seen from here a planet stands where the
// sun is plus its own place round the sun: so Mercury and Venus never go far from it (they are evening and morning stars),
// Mars and Glacio wander through the whole night, small when they are far away and larger when they come close
#ifdef VSH
uniform int worldDay;
uniform int worldTime;
// round: how many days until the planet stands there again. wide: its way round the sun, ours is 1. off: beside the circle
void wander(float round_, float wide, float first, float off, float size, out vec4 place, out vec3 light) {
    float day = mod(float(worldDay), round_ * 64.0) + float(worldTime) / 24000.0;
    float a = sunAngle * 6.2831853, b = a + 6.2831853 * (fract(day / round_) + first);
    vec3 round = vec3(cos(b), sin(b), 0.0), p = vec3(cos(a), sin(a), 0.0) + round * wide;
    float far_ = length(p);
    p.z = off * far_;
    place = vec4(normalize(p), size * float(PLANET_SIZE) * 0.01 * clamp(1.15 / sqrt(far_), 0.65, 1.5));
    light = -round;
}
flat out vec4 atMercury; // where, and how large
flat out vec4 atVenus;
flat out vec4 atMars;
flat out vec4 atGlacio;
flat out vec3 onMercury; // where its light comes from
flat out vec3 onVenus;
flat out vec3 onMars;
flat out vec3 onGlacio;
void planetsNow() {
    wander(12.0, 0.39, 0.30, 0.07, 0.022, atMercury, onMercury);
    wander(26.0, 0.72, 0.36, -0.12, 0.032, atVenus, onVenus);
    wander(36.0, 1.52, 0.42, 0.27, 0.028, atMars, onMars);
    wander(48.0, 2.60, 0.62, -0.33, 0.044, atGlacio, onGlacio);
}
#endif
#ifdef FSH
flat in vec4 atMercury;
flat in vec4 atVenus;
flat in vec4 atMars;
flat in vec4 atGlacio;
flat in vec3 onMercury;
flat in vec3 onVenus;
flat in vec3 onMars;
flat in vec3 onGlacio;
#include "/lib/planets.glsl"
void drawPlanet(inout vec3 sky, vec3 bare, vec3 dir, int who, vec4 place, vec3 sun_, float much, float pixel) {
    float c = dot(dir, place.xyz), wide = place.w * 3.2;
    if (c < 1.0 - 0.5 * wide * wide) return; // not near it: nearly every pixel ends here
    vec3 right = normalize(cross(place.xyz, vec3(0.0, 0.0, 1.0))), up = cross(right, place.xyz);
    vec2 p = vec2(dot(dir, right), dot(dir, up)) / place.w;
    float r = length(p), px = pixel / place.w;
    vec4 air = airOf(who), run = texture(paint, p * 0.13 + float(who) * 0.31) - 0.5;
    // thin paint that bled out round it, brighter toward the sun
    float side = 0.5 + 0.5 * dot(right * p.x + up * p.y, sun_) / max(r, 1.0), rough = r + run.x * 0.30;
    float glow = (smoothstep(2.9, 1.0, rough) * 0.16 + smoothstep(px + 0.02, -px, rough - 1.75) * 0.10 + smoothstep(px + 0.02, -px, rough - 1.30) * 0.14) * (0.35 + 0.65 * side);
    sky = mix(sky, mix(air.rgb, vec3(1.0), 0.15), glow * much);
    if (r < 1.0 + px) {
        vec3 n = vec3(p, sqrt(max(1.0 - r * r, 0.0))), out_ = normalize(right * n.x + up * n.y - place.xyz * n.z);
        float day = dot(out_, sun_);
        vec3 face = planet(who, n, day, px);
        // its dark side can't be told from the sky
        sky = mix(sky, mix(bare, max(face, bare), smoothstep(-0.30, 0.25, day)), smoothstep(px, -px, r - 1.0 + px) * much);
    }
}
// bare: the sky without the Milky Way, which no planet lets through
vec3 planetsOver(vec3 sky, vec3 bare, vec3 dir, float much) {
    if (much < 0.01) return sky;
    float pixel = length(fwidth(dir)) * 0.7;
    drawPlanet(sky, bare, dir, GLACIO, atGlacio, onGlacio, much, pixel);
    drawPlanet(sky, bare, dir, MARS, atMars, onMars, much, pixel);
    drawPlanet(sky, bare, dir, VENUS, atVenus, onVenus, much, pixel);
    drawPlanet(sky, bare, dir, MERCURY, atMercury, onMercury, much, pixel);
    return sky;
}
// for the stars, which the game draws later: none in front of a planet
float notBehindPlanet(vec3 dir) {
    vec4 c = vec4(dot(dir, atMercury.xyz), dot(dir, atVenus.xyz), dot(dir, atMars.xyz), dot(dir, atGlacio.xyz)), w = vec4(atMercury.w, atVenus.w, atMars.w, atGlacio.w) * 1.05;
    return all(lessThan(c, 1.0 - 0.5 * w * w)) ? 1.0 : 0.0;
}
#endif
#endif

#if defined MILKY_WAY && defined FSH
// A river of light, painted: thin washes with crisp borders, brightest at its heart, dark dust down the middle, and a spray of
// stars too fine to be seen one by one. It turns with the stars. dir: in their frame
vec3 milkyWay(vec3 sky, vec3 dir, float much) {
    const vec3 N = vec3(0.2873, 0.7086, 0.6444), U = vec3(-0.9578, 0.2125, 0.1933), V = vec3(0.0, -0.6728, 0.7398); // U: its heart
    float d = dot(dir, N);
    if (much < 0.01 || abs(d) > 0.50) return sky;
    float along = atan(dot(dir, V), dot(dir, U));
    // (0.9549 and 2.8648: so that the picture fits round the whole circle three and nine times, and no seam shows)
    vec4 big = textureLod(paint, vec2(along * 0.4775, d * 0.95 + 0.17), 0.0), fine = textureLod(paint, vec2(along * 1.4324, d * 2.9 + 0.61), 0.0);
    float heart = 0.5 + 0.5 * cos(along);
    heart *= heart;
    float wide = 0.13 + 0.12 * heart + 0.10 * (big.x - 0.5), y = d + (big.z - 0.5) * 0.16;
    float body = exp(-y * y / (wide * wide)) * (0.55 + 0.45 * heart) + (fine.x - 0.5) * 0.34 * exp(-d * d * 14.0) - 0.05;
    float edge, step_ = washes(clamp(body, 0.0, 1.0), 6.0, edge);
    vec3 ink = ramp4(HEX(0x2b2f78), HEX(0x4a55b4), HEX(0x8f86d8), HEX(0xf4dcc8), step_ * 0.62 + step_ * step_ * 0.38);
    // two more pigments that ran into it
    ink = mix(ink, HEX(0x2f9fb4), smoothstep(0.50, 0.62, big.w) * 0.55 * (1.0 - step_ * 0.7));
    ink = mix(ink, HEX(0xc45aa8), smoothstep(0.58, 0.68, fine.y) * smoothstep(0.35, 0.6, body) * 0.50);
    vec3 c = mix(sky, ink, clamp(step_ * 0.70 + edge * 0.16 * smoothstep(0.02, 0.2, body), 0.0, 0.80) * much);
    // the dust: dark strokes that fork, in front of the light
    float lane = abs(y + (fine.z - 0.5) * 0.15 + 0.02) - 0.020 - 0.045 * big.y * (0.5 + heart);
    float dust = smoothstep(0.010, -0.006, lane) * smoothstep(0.30, 0.52, fine.w + 0.25 * heart);
    c = mix(c, sky * 0.55 + HEX(0x1a1440) * 0.35, dust * 0.72 * smoothstep(0.10, 0.35, body) * much);
    // the spray
    vec2 cell = vec2(along, d) * vec2(150.0, 170.0), id = floor(cell), at = fract(cell) - 0.5;
    vec3 q = fract(vec3(id.xyx) * vec3(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yzx + 33.33);
    vec3 h = fract((q.xxy + q.yzz) * q.zyx);
    float has = step(h.z, 0.012 + 0.10 * exp(-d * d * 22.0) + 0.52 * clamp(body, 0.0, 1.0) * (1.0 - 0.6 * dust)), px = fwidth(d) * 170.0, r = max(0.10 + 0.16 * h.x * h.x, px * 0.55);
    float star = smoothstep(r + px * 0.5, r - px * 0.5, length((at - (h.xy - 0.5) * 0.5) * vec2(1.0 - abs(d) * 0.5, 1.0))) * has * min(0.35 + 1.2 * h.x * h.x, 1.0) * min(0.26 / r, 1.0);
    vec3 tone = h.y < 0.4 ? vec3(0.80, 0.90, 1.0) : h.y < 0.75 ? vec3(1.0, 0.90, 0.78) : vec3(0.95, 0.80, 1.0);
    return c + tone * star * 0.62 * much * smoothstep(0.50, 0.32, abs(d));
}
#endif
