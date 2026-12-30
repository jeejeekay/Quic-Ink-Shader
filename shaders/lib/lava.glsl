// Lava that lives: hot currents wander through it, the crust between them cools and darkens.
uniform sampler2D ripples;
uniform float frameTimeCounter;

vec3 liveLava(vec3 color, vec3 world, float far, out vec3 shine) {
    const float life = float(GLOW_LIFE) * 0.01;
    // falls run downward, lakes drift
    vec2 at = world.xz + world.y * vec2(0.35, 0.55) + frameTimeCounter * vec2(0.05, 0.08) * life;
    float slow = texture(ripples, at / 61.0 + frameTimeCounter * 0.0011 * life).b;
    // the small current is pushed about by the big one, like wet paint
    float quick = texture(ripples, at / 19.0 + (slow - 0.5) * 0.35 - frameTimeCounter * vec2(0.0021, 0.0013) * life).b;
    float heat = slow * 0.55 + quick * 0.45;
    heat = mix(0.55, smoothstep(0.34, 0.66, heat), 1.0 / (1.0 + far * far * 0.0002));
    heat += sin(frameTimeCounter * 0.7 + slow * 9.0) * 0.08 * life;
    float bright = dot(color, vec3(0.4, 0.45, 0.15));
    vec3 cool = vec3(0.62, 0.17, 0.10), warm = vec3(0.95, 0.45, 0.13), hot = vec3(1.0, 0.83, 0.47);
    vec3 paint = heat < 0.5 ? mix(cool, warm, max(heat, 0.0) * 2.0) : mix(warm, hot, min(heat * 2.0 - 1.0, 1.0));
    color = mix(color, paint * (0.55 + bright * 0.9), 0.62);
    shine = color * vec3(1.0, 0.80, 0.55) * (0.55 + 0.45 * clamp(heat, 0.0, 1.0)); // redder than the lava: a halo of light, not of paint
    return color;
}
