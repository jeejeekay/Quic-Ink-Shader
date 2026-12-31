// Clouds: wide sheets of white paint, laid with a big brush in several washes, gathered so that large parts of
// the sky stay open. They have a map of their own (clouds.png, made by tools/make_textures.py, wrapped round a
// ball like the dome). One look. They circle slowly.
// Jake: "more white", at sunrise and sunset "a bit more color", "large open areas of sky", "expansive". Tried
// and dropped: loose puffy clouds ("too cartoonish"), and twice clouds with real depth (far too many frames).
uniform sampler2D cloudMap;

vec3 toClouds(vec3 dir) {
    float a = frameTimeCounter * 0.0022, c = cos(a), s = sin(a);
    return vec3(dir.x * c - dir.z * s, dir.y, dir.x * s + dir.z * c);
}

// d: from toClouds. up: how high over the horizon. x the thin wash at the rim, y the cloud, z where it is thick
vec3 cloudShape(vec3 d, float up, out vec3 map, out float h) {
    map = vec3(0.0);
    h = -1.0;
    float low = smoothstep(0.0, 0.10, up); // they run out into the haze
    if (low <= 0.0) return vec3(0.0);
    map = texture(cloudMap, onBall(d)).rgb;
    h = map.r - 1.0 + mix(0.32 * float(CLOUD_AMOUNT) * 0.01, 0.92, rainStrength);
    return smoothstep(-0.012, 0.012, vec3(h + 0.075 * map.b, h, h - 0.13)) * low;
}
// how much of what is behind them is gone
float cloudCover(vec3 shape) { return 1.0 - (1.0 - 0.34 * shape.x) * (1.0 - 0.72 * shape.y) * (1.0 - 0.60 * shape.z); }

vec3 cloudOver(vec3 sky, vec3 d, float up, vec3 light, vec3 warm, vec3 cool, out float cover) {
    cover = 0.0;
    vec3 map;
    float h;
    vec3 shape = cloudShape(d, up, map, h);
    if (shape.x <= 0.0) return sky; // most of the sky
    // two washes cross the white, each with a darker edge where the pigment dried
    vec2 cut = map.gb - vec2(0.76, 0.80), wash = smoothstep(-0.012, 0.012, cut), rim = wash * exp(-max(cut, 0.0) / 0.03);
    vec3 c = mix(light, warm, wash.x * (0.62 + 0.20 * rim.x));
    c = mix(c, cool, wash.y * (0.55 + 0.25 * rim.y));
    c *= 1.0 - 0.07 * shape.y * exp(-max(h, 0.0) / 0.022) - 0.04 * shape.z * exp(-max(h - 0.13, 0.0) / 0.022);
    cover = cloudCover(shape);
    return mix(sky, c, cover);
}
