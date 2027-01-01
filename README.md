# Quicolor-Paint

A bold watercolour shader pack for Iris and Oculus, by IGoByJake. Made for the Minecraft modpack Quicreate Skyblock: Minecraft 1.20.1, Forge, Oculus 1.8.0, and Colorwheel for Create's moving parts.

Blocks and mobs keep the look of the game. What gets painted is everything around them:

- **Water**: turquoise into deep blue, foam along the shores of the sea, ripples on streams, and a deep that swallows what sinks.
- **Sky**: washes of colour for every hour, a painted sun and moon, soft clouds, planets in the night, storms with lightning.
- **Nether and End**: dark ink with glowing rims in the colour of each biome, and a great whirl over violet mist.
- **Ad Astra**: the Moon, Mars, Venus, Mercury, Glacio and the six orbits each have a sky of their own.
- **Glow**: lava, lamps, beams, and light from what you hold.
- **A curved world**, and ink lines round blocks up close.

Every part can be switched off in the settings.

## Needs
- Oculus (Forge) or Iris (Fabric). Not OptiFine.
- Colorwheel, if you play with Create.
- Tried on an NVIDIA card with Minecraft 1.20.1 on Forge. On Macs the corners of the foam are less exact.

## Working on it
- `shaders/lib`, `shaders/program`: the shaders. `shaders/lib/settings.glsl` has every setting.
- `python3 tools/build.py` writes the folders for each world and zips the pack.
- `python3 tools/check.py` compiles everything on a software graphics driver, imitating what Oculus does to the files. It is not Oculus: always look in the game too.
- `python3 tools/make_textures.py` bakes the noise maps.

Frame rate comes first: no extra pass over the screen without a good reason.

## Credits
Idea, direction and testing: IGoByJake. Code and noise textures written with AI help (Claude). No code from other shader packs. MIT License.
