@tool
extends EditorScript
## Rebuilds the 1.1 family home (res://scenes/environment/house.tscn) and its
## furniture scenes from tools/home_builder/home_builder.gd.
## How to use: open this file in the Script editor, then File > Run (Ctrl+Shift+X).
## WARNING: hand edits to house.tscn are replaced. Materials in
## res://assets/materials/home/ are kept unless OVERWRITE_MATERIALS is true.

const OVERWRITE_MATERIALS := false


func _run() -> void:
	HomeBuilder.build(OVERWRITE_MATERIALS)
	print("Home rebuilt. Reopen house.tscn / main.tscn to see the changes.")
