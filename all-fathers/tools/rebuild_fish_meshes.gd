@tool
extends EditorScript
## Rebuilds the procedural fish meshes in res://assets/models/fish/.
## How to use: open this file in the Script editor, then File > Run (Ctrl+Shift+X).
## Existing fish materials (res://assets/materials/fish/) are kept, so your
## colour tweaks survive. Set OVERWRITE_MATERIALS to true to reset them.
## Not Mujair, Lele and Sapu-sapu: those are Blender models, see
## res://tools/fish_builder/README.md.
## 1.0.1: also rebuilds the 1.0.1 species and their model scenes
## (FishSpeciesMeshes, res://scenes/fishing/fish/<id>.tscn).

const OVERWRITE_MATERIALS := false


func _run() -> void:
	FishMeshBuilder.rebuild_all(OVERWRITE_MATERIALS)
	FishSpeciesMeshes.rebuild(OVERWRITE_MATERIALS)
	print("Fish meshes rebuilt. Reopen fish scenes to see the changes.")
