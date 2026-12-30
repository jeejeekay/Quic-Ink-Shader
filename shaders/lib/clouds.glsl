// Clouds: a few big brush strokes with colours of their own that lie over each other. White paper shows through
// the first, the others are washes of pigment. One look at the dome.
// (Jake: grey ones first, then "more colorful". They must stay clearly lighter than a purple sky.)
// Clouds with shapes and depth were tried twice and cost far too many frames.
vec3 toClouds(vec3 dir) { return drifting(dir * vec3(1.0, 2.1, 1.0), frameTimeCounter * 0.0042); }

// d: from toClouds. up: how high over the horizon. Gives the three strokes, and their dark edges
void cloudStrokes(vec3 d, float up, out vec3 wet, out vec3 rim) {
    wet = rim = vec3(0.0);
    float low = smoothstep(0.03, 0.15, up); // they run out into the haze
    if (low <= 0.0) return;
    vec3 h = domeAt(d).xyz - (vec3(0.65, 0.73, 0.77) - (float(CLOUD_AMOUNT) - 100.0) * 0.003 - rainStrength * 0.36);
    wet = smoothstep(-0.016, 0.016, h);
    rim = wet * exp(-max(h, 0.0) / 0.026);
    wet *= low;
}
// how much of what is behind them is gone
float cloudCover(vec3 wet) { return 1.0 - (1.0 - 0.88 * wet.x) * (1.0 - 0.82 * wet.y) * (1.0 - 0.78 * wet.z); }

vec3 cloudOver(vec3 sky, vec3 d, float up, vec3 light, vec3 warm, vec3 cool) {
    vec3 wet, rim;
    cloudStrokes(d, up, wet, rim);
    sky = mix(sky, light * (1.0 - 0.13 * rim.x), wet.x * 0.88);
    sky = mix(sky, warm * (1.0 - 0.15 * rim.y), wet.y * 0.82);
    return mix(sky, cool * (1.0 - 0.15 * rim.z), wet.z * 0.78);
}
