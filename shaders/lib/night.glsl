// The clear night of the overworld: now and then another planet stands among the stars.

#if PLANET_SIZE > 0
// One night in three has one, never two in a row by rule, and they take turns. It keeps its place among the stars, so it
// wanders over the sky with them; always well beside the moon. By day there is none.
#ifdef VSH
uniform int worldDay;
flat out vec4 planetAt; // where, and how large (0: none tonight)
flat out int planetWho;
void planetsNow() {
    int three = worldDay / 3, night = worldDay - three * 3, turn = three % 3;
    ivec3 dice = (three % 8989) * ivec3(37, 53, 71) + ivec3(11, 29, 5);
    vec3 luck = vec3(dice % ivec3(101, 97, 89)) / vec3(101.0, 97.0, 89.0);
    planetWho = 3 + turn; // MARS, VENUS, MERCURY
    float size = (turn == 0 ? 0.030 : turn == 1 ? 0.034 : 0.023) * (0.85 + 0.4 * luck.x) * float(PLANET_SIZE) * 0.01;
    float a = (sunAngle + 0.5) * 6.2831853 + (luck.y - 0.5) * 1.7; // (the moon is at half a turn)
    planetAt = vec4(normalize(vec3(cos(a), sin(a), (luck.z < 0.5 ? -1.0 : 1.0) * (0.32 + 0.35 * fract(luck.z * 2.0)))), size);
    if (night != int(luck.x * 2.999) || sin(sunAngle * 6.2831853) > -0.03) planetAt.w = 0.0;
}
#endif
#ifdef FSH
flat in vec4 planetAt;
flat in int planetWho;
#include "/lib/planets.glsl"
vec3 planetsOver(vec3 sky, vec3 dir, float much) {
    float c = dot(dir, planetAt.xyz), wide = planetAt.w * 3.2;
    if (c <= 1.0 - 0.5 * wide * wide) return sky; // not near it: nearly every pixel ends here
    much *= smoothstep(-0.03, -0.22, sun.y);
    vec3 right = normalize(cross(planetAt.xyz, vec3(0.0, 0.0, 1.0))), up = cross(right, planetAt.xyz);
    vec2 p = vec2(dot(dir, right), dot(dir, up)) / planetAt.w;
    return farPlanet(sky, planetWho, p, length(fwidth(dir)) * 0.7 / planetAt.w, much);
}
// for the stars, which the game draws later: none in front of a planet
float notBehindPlanet(vec3 dir) {
    float w = planetAt.w * 1.05;
    return dot(dir, planetAt.xyz) <= 1.0 - 0.5 * w * w || w == 0.0 ? 1.0 : 0.0;
}
#endif
#endif
