// The clear night of the overworld: the other planets round our sun, on their ways.

#ifdef PLANETS
// The game's sky has the sun on a circle; the planets run near that same circle. Seen from here a planet stands where the
// sun is plus its own place round the sun: so Mercury and Venus never go far from it (they are evening and morning stars),
// Mars wanders through the whole night, small when it is far away and larger when it comes close. (No Glacio: it belongs to Alpha Centauri)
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
flat out vec3 onMercury; // where its light comes from
flat out vec3 onVenus;
flat out vec3 onMars;
void planetsNow() {
    wander(12.0, 0.39, 0.30, 0.07, 0.022, atMercury, onMercury);
    wander(26.0, 0.72, 0.36, -0.12, 0.032, atVenus, onVenus);
    wander(36.0, 1.52, 0.42, 0.27, 0.028, atMars, onMars);
}
#endif
#ifdef FSH
flat in vec4 atMercury;
flat in vec4 atVenus;
flat in vec4 atMars;
flat in vec3 onMercury;
flat in vec3 onVenus;
flat in vec3 onMars;
#include "/lib/planets.glsl"
void drawPlanet(inout vec3 sky, vec3 dir, int who, vec4 place, vec3 sun_, float much, float pixel) {
    float c = dot(dir, place.xyz), wide = place.w * 3.2;
    if (c < 1.0 - 0.5 * wide * wide) return; // not near it: nearly every pixel ends here
    vec3 bare = sky; // without the glow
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
vec3 planetsOver(vec3 sky, vec3 dir, float much) {
    if (much < 0.01) return sky;
    float pixel = length(fwidth(dir)) * 0.7;
    drawPlanet(sky, dir, MARS, atMars, onMars, much, pixel);
    drawPlanet(sky, dir, VENUS, atVenus, onVenus, much, pixel);
    drawPlanet(sky, dir, MERCURY, atMercury, onMercury, much, pixel);
    return sky;
}
// for the stars, which the game draws later: none in front of a planet
float notBehindPlanet(vec3 dir) {
    vec3 c = vec3(dot(dir, atMercury.xyz), dot(dir, atVenus.xyz), dot(dir, atMars.xyz)), w = vec3(atMercury.w, atVenus.w, atMars.w) * 1.05;
    return all(lessThan(c, 1.0 - 0.5 * w * w)) ? 1.0 : 0.0;
}
#endif
#endif
