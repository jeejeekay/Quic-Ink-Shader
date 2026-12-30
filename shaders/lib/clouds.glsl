// Clouds as a painter's washes: soft grey and white splotches over the sky, no shapes of their own (Jake).
// Two looks at the paint map for each pixel of sky and nothing else, so they cost next to nothing.
// Needs paint.glsl, palette.glsl, frameTimeCounter, sunAngle, rainStrength.

// colour, already multiplied, and cover
vec4 cloudsAlong(vec3 dir) {
    float low = smoothstep(0.03, 0.22, dir.y); // they thin out into the haze
    if (low <= 0.0) return vec4(0.0);
    vec2 at = dir.xz / (dir.y + 0.24) * 9.0, wind = frameTimeCounter * vec2(0.030, 0.012);
    vec4 broad = texture(paint, (at + wind) / 46.0), fine = texture(paint, (at.yx + wind * 1.5) / 25.0 + 0.4);
    float gap = mix(0.55 - (float(CLOUD_AMOUNT) - 100.0) * 0.0035, 0.18, rainStrength);
    float wash = broad.x * 0.68 + fine.y * 0.32 - gap, second = broad.w * 0.60 + fine.z * 0.40 - gap - 0.02;
    float a = smoothstep(-0.05, 0.20, wash), b = smoothstep(-0.03, 0.24, second), core = smoothstep(0.10, 0.42, wash);

    vec4 time = timeOfDay(sunAngle);
    vec3 c0, c1, c2, c3, glow, sun = sunAt(sunAngle);
    cloudColors(time, c0, c1, c2, c3, glow);
    // white where the paint is thin, grey where it lies thick or twice
    vec3 color = mix(c3, c2, a);
    color = mix(color, c1, max(core * 0.75, a * b * 0.80));
    color = mix(color, c0, core * b * 0.45);
    color = mix(color, vec3(dot(color, vec3(0.33, 0.45, 0.22))) * (1.0 - 0.10 * core - 0.08 * a * b), 0.50); // grey, not the sky's colour
    color = mix(color, glow, pow(max(dot(dir, sun), 0.0), 6.0) * (1.0 - core) * 0.55 * (0.3 + 0.7 * (time.y + time.z)));
    color = mix(color, dot(color, vec3(0.32, 0.42, 0.26)) * vec3(0.78, 0.83, 0.90), rainStrength * 0.8);
    float cover = max(a * 0.86, b * 0.55) * low;
    return vec4(color * cover, cover);
}
