#ifndef WEATHER_GLSL
#define WEATHER_GLSL 1
// What bad weather does to the sky. Rain and snow themselves are the game's own. Worked out once per frame (shaders.properties)
uniform float snowy;     // 0 it rains here, 1 it snows here
uniform float afterRain; // 0 to 1, fades for minutes after the rain has stopped (the rainbow)
#endif
