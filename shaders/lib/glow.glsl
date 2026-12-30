// What glows, and how it lives.

// Only the bright pixels of a block glow: the flame, not the stick
// (never call anything "tex" in here: Colorwheel swaps that word for its own texture)
float glowOf(vec3 color) { return smoothstep(0.55, 0.95, max(color.r, max(color.g, color.b))); }

// Lit as brightly as can be (light 15, which no block next to a lamp reaches) and with a colour of its own
float selfLit(float blockLight, vec3 color) {
    float most = max(color.r, max(color.g, color.b)), least = min(color.r, min(color.g, color.b));
    return blockLight > 0.955 ? glowOf(color) * smoothstep(0.25, 0.6, 1.0 - least / max(most, 0.01)) : 0.0;
}

// A slow breath, different from place to place. Worked out per corner, so it costs next to nothing
float breath(vec3 world, float time) {
    float a = sin(time * 1.1 + world.x * 0.9 + world.z * 0.7) + sin(time * 1.9 - world.x * 0.5 + world.y * 1.3 + world.z * 0.4) * 0.6;
    return 1.0 + a * 0.16 * float(GLOW_LIFE) * 0.01;
}
