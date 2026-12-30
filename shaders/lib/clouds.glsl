// Painted clouds. They are hills standing on a flat floor, cut out of the same maps as the brush strokes,
// so one look at the map tells how high a cloud is at that place. A view ray walks through their layer in
// a few steps until it hits one. They lie still in the world and drift with a wind of their own.
// Needs paint.glsl, palette.glsl, cameraPosition, frameTimeCounter, sunAngle, rainStrength.
#define CLOUD_FLOOR float(CLOUD_HEIGHT)
#define CLOUD_TALL 46.0
#define CLOUD_FAR 2600.0

// more than 0: a cloud, and how far in from its edge
float cloudAt(vec2 xz) {
    vec2 wind = frameTimeCounter * vec2(1.3, 0.5);
    vec4 broad = texture(paint, (xz + wind) / 1700.0), fine = texture(paint, (xz + wind * 1.35).yx / 460.0 + 0.3);
    float gap = mix(0.60 - (float(CLOUD_AMOUNT) - 100.0) * 0.0030, 0.24, rainStrength);
    return broad.x * 0.60 + fine.y * 0.27 + fine.z * 0.13 - gap;
}
float cloudTop(float c) { return CLOUD_FLOOR + CLOUD_TALL * sqrt(clamp(c / 0.30, 0.0, 1.0)); }
float cloudBottom(float c) { return CLOUD_FLOOR + 7.0 * (1.0 - clamp(c / 0.07, 0.0, 1.0)); }
bool inCloud(vec3 p, float c) { return c > 0.0 && p.y < cloudTop(c) && p.y > cloudBottom(c); }

// dir: which way. limit: how far one can see there. Gives colour, already multiplied, and cover
vec4 cloudsAlong(vec3 dir, float limit) {
    float slope = abs(dir.y) < 0.004 ? 0.004 : dir.y, a = (CLOUD_FLOOR - cameraPosition.y) / slope, b = (CLOUD_FLOOR + CLOUD_TALL - cameraPosition.y) / slope;
    float from = max(min(a, b), 0.0), to = min(max(a, b), min(limit, CLOUD_FAR));
    if (to <= from) return vec4(0.0);

    // short steps toward the horizon, where the way through the layer is long, or edges look combed
    float stride = min((to - from) / float(CLOUD_STEPS), 26.0 + from * 0.035), t = from, before = from, nearest = cloudAt(cameraPosition.xz + dir.xz * from), c = 0.0;
    bool hit = false;
    vec3 p;
    for (int i = 0; i <= CLOUD_STEPS * 3 && t <= to + 0.01; i++) {
        p = cameraPosition + dir * t;
        c = cloudAt(p.xz);
        if (inCloud(p, c)) { hit = true; break; }
        before = t;
        t += stride;
    }
    float fade = 1.0 - smoothstep(CLOUD_FAR * 0.45, CLOUD_FAR * 0.95, hit ? t : from);
    vec3 far = skyTone(dir, sunAngle, rainStrength);
    if (!hit) { // the paper is still wet round a cloud: a pale rim
        float wet = smoothstep(-0.045, 0.0, nearest) * 0.30 * fade;
        return vec4(mix(far, vec3(1.0), 0.25) * wet, wet);
    }
    for (int i = 0; i < 5; i++) { // back to where it begins
        float half_ = (before + t) * 0.5;
        vec3 q = cameraPosition + dir * half_;
        float cq = cloudAt(q.xz);
        if (inCloud(q, cq)) { t = half_; p = q; c = cq; } else before = half_;
    }

    vec4 time = timeOfDay(sunAngle);
    vec3 lamp = sunAt(sunAngle), c0, c1, c2, c3;
    if (lamp.y < -0.05) lamp = -lamp; // the moon
    cloudColors(time, c0, c1, c2, c3);
    // light: high up is bright, and so is the side where the cloud gets thinner toward the lamp
    float side = c - cloudAt(p.xz + normalize(lamp.xz + 0.001) * 60.0);
    vec4 stroke = texture(paint, (p.xz + p.y * 1.7) / 230.0 + 0.11);
    float light = 0.24 + 0.52 * (p.y - CLOUD_FLOOR) / CLOUD_TALL + clamp(side * 1.9, -0.28, 0.42) + (stroke.x - 0.5) * 0.22, edge;
    light = washesSoft(light, 5.0, 0.06 + min(t * 0.00012, 0.25), edge);
    vec3 color = ramp4(c0, c1, c2, c3, light);
    float brim = exp(-c / 0.020); // pigment gathers at the edge
    color = glaze(color, 0.92 + 0.35 * brim + 0.30 * edge + 0.20 * smoothstep(0.55, 0.57, stroke.y));
    // thin edges light up in front of the lamp
    color = mix(color, c3, pow(max(dot(dir, lamp), 0.0), 9.0) * exp(-c / 0.055) * 0.75);
    color = mix(color, dot(color, vec3(0.32, 0.42, 0.26)) * vec3(0.74, 0.80, 0.88), rainStrength * 0.8);
    color = mix(color, far, smoothstep(350.0, CLOUD_FAR * 0.85, t) * 0.80);
    // soft outlines: where the ray only grazes a cloud it comes out again right away, so little paint lies there
    float cover = 0.0;
    for (int i = 1; i <= 3; i++) {
        vec3 q = p + dir * (2.0 + t * 0.008) * float(i);
        float cq = cloudAt(q.xz);
        cover += smoothstep(-0.2, 1.2 + t * 0.002, min(cloudTop(cq) - q.y, q.y - cloudBottom(cq))) * step(0.0, cq);
    }
    cover = min(cover * 0.42, 1.0) * 0.97 * fade * smoothstep(3.0, 45.0, t); // no wall when you fly in
    return vec4(color * cover, cover);
}
