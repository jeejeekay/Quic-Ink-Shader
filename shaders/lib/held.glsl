// The light of a torch or lamp in your hands falls on what is round you. It only raises the light a corner
// has already, so it costs next to nothing and no part of the world is built anew.
uniform int heldBlockLightValue;
uniform int heldBlockLightValue2; // the other hand
// light: the block light as in the light picture. pos: seen from the camera
float withHeld(float light, vec3 pos) {
#ifdef HELD_LIGHT
    float most = float(max(heldBlockLightValue, heldBlockLightValue2));
    // (never quite 15: that is how things lit from within are told)
    if (most > 0.0) return max(light, min((most - length(pos + vec3(0.0, 0.7, 0.0))) / 16.0 + 0.03125, 0.93));
#endif
    return light;
}
