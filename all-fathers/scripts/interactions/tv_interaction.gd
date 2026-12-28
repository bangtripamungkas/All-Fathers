class_name TVInteraction
extends Interactable
## Switches a television on and off. The father is not held in place:
## he can turn the TV on and walk away.

## The mesh that shows the picture.
@export var screen: MeshInstance3D
## Material used while the TV is on (the animated screen effect).
@export var screen_on_material: Material
## Optional light that makes the room glow while the TV is on.
@export var glow_light: Light3D


func _ready() -> void:
	super()
	holds_player = false
	_apply(false)


func _on_start(interactor: Node3D) -> void:
	face_towards(interactor, get_parent().global_position)
	_apply(true)


func _on_stop(_interactor: Node3D) -> void:
	_apply(false)


func _apply(on: bool) -> void:
	if screen != null:
		screen.material_override = screen_on_material if on else null
	if glow_light != null:
		glow_light.visible = on
