#ifndef WEATHER_GLSL
#define WEATHER_GLSL 1
// Rain and snow as paint: on the water, on the ground and in the sky. Every part has a switch of its own.
// How it develops is worked out once per frame (shaders.properties): the ground dries slowly, snow settles slowly
uniform float snowy;      // 0 it rains here, 1 it snows here
uniform float dampGround; // 0 to 1, long after the rain has stopped
#endif
