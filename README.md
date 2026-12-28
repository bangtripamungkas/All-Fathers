# The All-Fathers (Bapak Simulator)

A cozy 3D game about being an Indonesian dad: look after yourself and the house, then escape to the lake to fish. Built with Godot for Android and PC.

**Version 1.2.0**, a playable prototype in active development. See [CHANGELOG.md](CHANGELOG.md) for the history.

"Bapak Simulator" is the working title inside the Godot project. The Android app is labelled "All Fathers".

![Jambidan Lake](all-fathers/assets/ui/locations/jambidan_lake_preview.jpg)

## What is in the game so far

**Home**
- Play as Pak Bambang, with walking, running and activity animations and facial expressions.
- An Indonesian family house with a terrace, carport, koi pond and garden. Walls and roofs move out of the camera's way.
- Things to do around the house, plus personal needs, daily goals, a wallet, a day/night clock and sleep.

**Fishing**
- 13 species to catch: 12 real ones, such as nila, gurame, lele and toman, and one fictional ancient fish.
- Two locations, Jambidan Lake and Forest River. A third, Forgotten Lake, is listed but not open yet.
- Fish that judge your bait and how you move it, and are more or less active depending on the time of day.
- Three baits, three rods and three hooks, each changing how you fish.
- A first-person fight with line tension, stamina, runs, jumps and rod steering.
- Catch records with your top catches.

**Platforms**
- Keyboard and mouse, touch and gamepad controls.
- Graphics settings that adapt to slower Android devices.

## Run it

1. Install [Godot 4.7.2](https://godotengine.org/download) (standard version, not .NET).
2. Clone this repository.
3. In Godot, choose **Import** and select `all-fathers/project.godot`. The first import takes a while.
4. Press **F5**.

To build for Android, set up the Android SDK and export templates in Godot, then use the included **Android** export preset (arm64).

## Main controls on PC

| Action | Key |
|---|---|
| Move | W A S D or arrow keys |
| Run | Shift |
| Interact / leave | E / Esc |
| Zoom at home | Mouse wheel, or + and - |
| Cast, hook, reel in | Left mouse or Space |
| Give line | Right mouse, S or Down |
| Aim, or steer the rod in a fight | A / D |
| Bait / rod and hook / location | B / G / L |

To go fishing, walk to the fishing gear by the house entrance and press E.

## Project layout

| Path | Contents |
|---|---|
| `all-fathers/scenes/` | House, characters, fishing and location scenes |
| `all-fathers/scripts/` | Game code (GDScript) |
| `all-fathers/data/` | Fish, equipment, locations and fishing balance |
| `all-fathers/assets/` | Models, textures, materials and shaders |
| `all-fathers/tools/` | Scripts that generate the house, fish and character |

More detail:
- [Fishing gameplay and tuning](all-fathers/FISHING_GAMEPLAY.md)
- [Time of day and species](all-fathers/FISHING_TIME_AND_SPECIES.md)
- [Art direction](all-fathers/ART_DIRECTION.md)
- [Fish model pipeline](all-fathers/tools/fish_builder/README.md)

## Known issues

- A crash when choosing a fishing location has been reported on an Android device. The cause is not known yet.
- Frame rate on low-end Android tablets still needs testing with the newest fish models.
- Ten of the 13 fish still use simpler generated models. Mujair, lele and sapu-sapu have the new textured ones.

## Versioning

Versions use `MAJOR.MINOR.PATCH`, and each release is tagged in Git, for example `v1.2.0`:

- **MAJOR:** a new stage of the game
- **MINOR:** new features or content
- **PATCH:** fixes and polish

For each release, update `config/version` in `project.godot`, the version name and code in `export_presets.cfg`, and the changelog.

## Credits

Pak Bambang's body, hair and shirt are based on CC0 assets from [MakeHuman](http://www.makehumancommunity.org/), assembled with the MPFB extension for Blender.
