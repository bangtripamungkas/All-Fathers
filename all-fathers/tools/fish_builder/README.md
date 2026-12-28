# Textured fish (Blender)

Mujair, Lele and Sapu-sapu are modelled and painted by a Blender script, from reference photos. No photo is copied into the textures: scales, marbling and the maze pattern are all generated.

## Rebuild

From the project folder, with the Godot editor closed:

```
blender -b --python tools/fish_builder/blender/build_fish.py -- ikan_lele
godot --headless --path . --import
godot --headless --path . -s res://tools/fish_builder/convert_fish.gd
```

- Leave the id out to build all three.
- `--preview DIR` also renders pictures to a folder. Add `--no-export` to leave the game files alone.

## Files

| File | What it is |
|---|---|
| `blender/build_fish.py` | Shape, colours and fins of each fish |
| `blender/fish_core.py` | Shared code: skin, texture atlas, mesh, export |
| `blender/<id>.blend`, `.glb` | Built model (overwritten by a rebuild) |
| `convert_fish.gd` | Makes the Godot mesh, materials and scene |
| `assets/textures/fish/<id>_*.png` | Colour, normal and ORM (occlusion, roughness, metallic) maps |
| `assets/materials/fish/<id>_skin.tres`, `_fins.tres` | Tint, shine, swimming. Kept on a rebuild; `-- --reset-materials` remakes them |
| `legacy_1_0_1/` | Backup of the old procedural Mujair and Lele, and of the files changed with them |

## Good to know

- **Quick colour changes:** set `tint`, `roughness_scale` or `sheen_strength` on the material in the Inspector. No rebuild needed.
- **Lele back fin:** `LELE_LONG_DORSAL` in `build_fish.py`. True = a real Indonesian lele, False = the short fin of the reference photo.
- **Swimming** is still done by `fish_swim.gdshaderinc`. The vertex colours carry the data it needs, so keep them if you edit a fish by hand.
- `tools/rebuild_fish_meshes.gd` no longer touches Mujair and Lele.
