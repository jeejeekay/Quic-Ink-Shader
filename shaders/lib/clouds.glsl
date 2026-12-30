// Clouds: separate banks of white paint with wide open sky between them, from a map of their own (clouds.png,
// made by tools/make_textures.py, wrapped round a ball like the dome). One look. They circle slowly and stay
// upright, so their flat feet stay down.
// Jake: "more white", at sunrise and sunset "a bit more color", "large open areas of sky". Clouds with real
// shapes and depth were tried twice and cost far too many frames.
uniform sampler2D cloudMap;

vec3 toClouds(vec3 dir) {
    float a = frameTimeCounter * 0.0022, c = cos(a), s = sin(a);
    return vec3(dir.x * c - dir.z * s, dir.y, dir.x * s + dir.z * c);
}

// d: from toClouds. up: how high over the horizon. x the cloud, y the thin wash round it, z its dark edge
vec3 cloudShape(vec3 d, float up, out vec3 map) {
    map = vec3(0.0);
    float low = smoothstep(0.0, 0.06, up); // they run out into the haze
    if (low <= 0.0) return vec3(0.0);
    map = texture(cloudMap, onBall(d)).rgb;
    float h = map.r - 1.0 + mix(0.22 * float(CLOUD_AMOUNT) * 0.01, 0.90, rainStrength), wet = smoothstep(-0.010, 0.010, h);
    return vec3(wet * low, smoothstep(0.0, 0.012, h + 0.075 * (map.b - 0.35)) * low, wet * exp(-max(h, 0.0) / 0.020));
}
// how much of what is behind them is gone
float cloudCover(vec3 shape) { return max(shape.x * 0.95, shape.y * 0.26); }

vec3 cloudOver(vec3 sky, vec3 d, float up, vec3 light, vec3 warm, vec3 cool) {
    vec3 map, shape = cloudShape(d, up, map);
    if (shape.y <= 0.0) return sky; // most of the sky
    // the foot lies in the shade, a wash of colour runs through the middle, the top is left white
    float shade = map.g + (map.b - 0.5) * 0.24;
    vec3 c = mix(light, warm, smoothstep(0.56, 0.52, shade) * 0.80);
    c = mix(c, cool, smoothstep(0.36, 0.32, shade) * 0.80);
    c *= 1.0 - 0.08 * shape.z - 0.05 * smoothstep(0.62, 0.66, map.b); // dark edges, and a stroke across here and there
    return mix(sky, c, cloudCover(shape));
}
