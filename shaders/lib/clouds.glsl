// Clouds: brush strokes like those of the sky, but as if the colour had gone out of them there. One look at
// the paint map gives four strokes that lie over each other; the more of them, the darker the grey (Jake:
// "still water colors splotches, just in a greyer color, or maybe a desaturating effect").
// Clouds with shapes and depth were tried twice and cost far too many frames.
// Needs paint.glsl, frameTimeCounter, rainStrength.

// how much cloud: x cover, y how many strokes lie there, z their dark edges
vec3 cloudAt(vec3 dir) {
    float low = smoothstep(0.04, 0.16, dir.y); // they run out into the haze
    if (low <= 0.0) return vec3(0.0);
    vec2 at = dir.xz / (dir.y + 0.26) * 9.0 + frameTimeCounter * vec2(0.034, 0.013);
    vec4 h = texture(paint, at / 31.0) - (vec4(0.68, 0.74, 0.80, 0.71) - (float(CLOUD_AMOUNT) - 100.0) * 0.003 - rainStrength * 0.40);
    vec4 wet = smoothstep(-0.014, 0.014, h), rim = wet * exp(-max(h, 0.0) / 0.024);
    float strokes = dot(wet, vec4(1.0));
    return vec3((1.0 - (1.0 - 0.80 * wet.x) * (1.0 - 0.74 * wet.y) * (1.0 - 0.70 * wet.z) * (1.0 - 0.74 * wet.w)) * low, strokes, max(max(rim.x, rim.y), max(rim.z, rim.w)) * low);
}

// t: how much day, sunset, sunrise and night it is
vec3 cloudOver(vec3 sky, vec3 dir, vec4 t) {
    vec3 cloud = cloudAt(dir);
    float grey = dot(sky, vec3(0.30, 0.50, 0.20)), pale = dot(t, vec4(1.00, 0.90, 0.92, 0.46)) * (1.0 - 0.25 * rainStrength);
    // lifted toward white, a breath of the sky left in it, and darker where strokes cross
    vec3 color = mix(vec3(mix(grey, pale, 0.80)), sky, 0.12) * (1.0 - 0.10 * max(cloud.y - 1.0, 0.0));
    color *= 1.0 - 0.14 * cloud.z;
    return mix(sky, color, cloud.x);
}
