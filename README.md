# Quic Ink Shader

A small, light shader pack for Iris and Oculus, made for the Minecraft modpack Quicreate Skyblock (Forge 1.20.1, Oculus 1.8.0, Colorwheel for Create's moving parts). Blocks and mobs keep the look of the game. It is about water, sky, fog, clouds and glow, in ink colours that run like watercolour.

In work. So far: water, glow, living lava, the overworld sky with its sun, moon, clouds, Milky Way and wandering planets, storms and lightning, the sky of the Moon and the six orbits of Ad Astra.

- `shaders/lib`, `shaders/program`: the shaders. `shaders/lib/settings.glsl` has every setting.
- `python3 tools/build.py` writes the folders for each world and zips the pack.
- `python3 tools/check.py` compiles everything on a software graphics driver, imitating what Oculus does to the files. It is not Oculus: always look in the game too.
- `python3 tools/make_textures.py` bakes the noise maps.
- `python3 tools/make_edges.py` works out from the game's own water rules which side of a stream ends in the air, and bakes that.

Frame rate comes first: no extra pass over the screen without a good reason.
