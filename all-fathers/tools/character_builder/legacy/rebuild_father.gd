@tool
extends EditorScript
## Rebuilds Pak Bambang (res://scenes/characters/father_model.tscn, the body mesh,
## skin and props in res://assets/models/father/) from
## tools/character_builder/father_builder.gd.
## How to use: open this file in the Script editor, then File > Run (Ctrl+Shift+X).
## Materials in res://assets/materials/father/ are kept unless OVERWRITE_MATERIALS
## is true. Cloth textures: run tools/character_builder/make_father_textures.py.

const OVERWRITE_MATERIALS := false


func _run() -> void:
	FatherBuilder.build(OVERWRITE_MATERIALS)
	print("Father rebuilt. Reopen father.tscn / main.tscn to see the changes.")
