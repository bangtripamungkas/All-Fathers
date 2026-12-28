class_name ComputerInteraction
extends SeatInteraction
## Sit down at a desk and use the computer: the monitor lights up and the
## computer screen UI (panel_scene) is shown until the father stands up.

## The monitor's screen mesh.
@export var screen: MeshInstance3D
## Material used while the computer is in use.
@export var screen_on_material: Material


func _on_start(interactor: Node3D) -> void:
	super(interactor)
	if screen != null:
		screen.material_override = screen_on_material


func _on_stop(interactor: Node3D) -> void:
	super(interactor)
	if screen != null:
		screen.material_override = null
