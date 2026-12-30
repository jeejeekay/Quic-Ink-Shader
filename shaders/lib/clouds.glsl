// Painted clouds with a body: low puffs and tall towers, each on a floor at its own height. Their shape is
// cut from the same maps as the brush strokes. A view ray walks through their layer, in long steps through
// clear air and short ones near a cloud, until it hits one. They stand still in the world and drift with a
// wind of their own.
// Needs paint.glsl, palette.glsl, cameraPosition, frameTimeCounter, sunAngle, rainStrength.
#define CLOUD_FLOOR float(CLOUD_HEIGHT)
#define CLOUD_TALL (float(CLOUD_TOWERS) + 45.0)
#define CLOUD_FAR 3000.0

// more than 0: inside a cloud, and how deep. h: how high up in it, 0 at its floor, 1 at its top
float cloudIn(vec3 p, out float h) {
    vec2 at = p.xz + frameTimeCounter * vec2(1.3, 0.5);
    vec4 broad = texture(paint, at / 1700.0);
    // the small map is read slantwise going up, so sides bulge and hang over
    vec4 fine = texture(paint, (at + p.y * vec2(0.85, -0.60)).yx / 430.0 + 0.3), puff = texture(paint, (at - p.y * vec2(0.70, 0.95)) / 150.0);
    float tall = mix(0.24, 1.0, smoothstep(0.30, 0.92, broad.y)) * float(CLOUD_TOWERS);
    h = (p.y - CLOUD_FLOOR - broad.z * 45.0) / tall;
    float gap = mix(0.60 - (float(CLOUD_AMOUNT) - 100.0) * 0.0030, 0.24, rainStrength);
    float body = broad.x * 0.62 + fine.y * 0.25 + fine.z * 0.13 + (puff.x - 0.5) * 0.085 - gap;
    // narrower toward the top, rounded off at the floor
    float up = max(h, 0.0);
    return body - 0.24 * up * up - 0.05 * up - max(0.10 - h, 0.0) * 0.9;
}

// dir: which way. limit: how far one can see there. Gives colour, already multiplied, and cover
vec4 cloudsAlong(vec3 dir, float limit) {
    float slope = abs(dir.y) < 0.004 ? 0.004 : dir.y, a = (CLOUD_FLOOR - cameraPosition.y) / slope, b = (CLOUD_FLOOR + CLOUD_TALL - cameraPosition.y) / slope;
    float from = max(min(a, b), 0.0), to = min(max(a, b), min(limit, CLOUD_FAR));
    if (to <= from) return vec4(0.0);

    float t = from, before = from, d = 0.0, h = 0.0;
    bool hit = false;
    for (int i = 0; i < CLOUD_STEPS * 3 && t <= to; i++) {
        d = cloudIn(cameraPosition + dir * t, h);
        if (d > 0.0) { hit = true; break; }
        before = t;
        t += clamp(-d * 230.0, 9.0 + t * 0.014, 60.0 + t * 0.05) * 10.0 / float(CLOUD_STEPS);
    }
    if (!hit) return vec4(0.0);
    for (int i = 0; i < 4; i++) { // back to where it begins
        float half_ = (before + t) * 0.5, hh, dd = cloudIn(cameraPosition + dir * half_, hh);
        if (dd > 0.0) { t = half_; h = hh; } else before = half_;
    }
    vec3 p = cameraPosition + dir * t, far = skyTone(dir, sunAngle, rainStrength);

    vec4 time = timeOfDay(sunAngle);
    vec3 lamp = sunAt(sunAngle), c0, c1, c2, c3, glow;
    if (lamp.y < -0.05) lamp = -lamp; // the moon
    cloudColors(time, c0, c1, c2, c3, glow);
    // light: how much cloud lies between here and the lamp, close by and farther on; and floors are dark
    vec3 toward = normalize(lamp + vec3(0.0, 0.30, 0.0));
    float none, close_ = cloudIn(p + toward * 16.0, none), on = cloudIn(p + toward * 55.0, none);
    float shade = clamp(close_ * 3.4, -0.25, 0.40) + clamp(on * 1.7, -0.20, 0.32);
    vec4 stroke = texture(paint, (p.xz + p.y * vec2(1.1, 1.6)) / 210.0 + 0.11);
    float light = 0.52 + rainStrength * 0.16 + 0.34 * clamp(h, 0.0, 1.0) - shade - 0.22 * smoothstep(0.22, 0.0, h) + (stroke.x - 0.5) * 0.16, edge;
    light = washesSoft(light, 5.0, 0.07 + min(t * 0.00012, 0.25), edge);
    vec3 color = glaze(ramp4(c0, c1, c2, c3, light), 0.92 + 0.28 * edge + 0.16 * smoothstep(0.55, 0.57, stroke.y));

    // soft outlines: where the ray only grazes a cloud it comes out again right away, so little paint lies there
    float cover = 0.0, thin = 1.0;
    for (int i = 1; i <= 3; i++) {
        float deep = cloudIn(p + dir * (2.5 + t * 0.008) * float(i), none);
        cover += smoothstep(-0.004, 0.012 + t * 0.000012, deep);
        thin = 1.0 - smoothstep(0.0, 0.09, deep);
    }
    // thin edges light up in front of the lamp, and a low sun colours the side it shines on
    color = mix(color, glow, pow(max(dot(dir, lamp), 0.0), 9.0) * thin * 0.75);
    color = mix(color, glow, (time.y + time.z) * smoothstep(0.05, -0.22, shade) * 0.40);
    color = mix(color, dot(color, vec3(0.32, 0.42, 0.26)) * vec3(0.74, 0.80, 0.88), rainStrength * 0.8);
    color = mix(color, far, smoothstep(400.0, CLOUD_FAR * 0.85, t) * 0.55);
    cover = min(cover * 0.42, 1.0);
    if (cover < 0.98) // an edge in front of more cloud: no gap between them
        for (int i = 1; i <= 4; i++) cover = max(cover, smoothstep(-0.012, 0.010, cloudIn(p + dir * (14.0 + t * 0.03) * float(i * i) * 0.6, none)));
    cover = cover * 0.98 * (1.0 - smoothstep(CLOUD_FAR * 0.50, CLOUD_FAR * 0.95, t)) * smoothstep(3.0, 45.0, t); // no wall when you fly in
    return vec4(color * cover, cover);
}
