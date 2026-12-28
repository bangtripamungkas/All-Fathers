class_name FridgeInteraction
extends Interactable
## Opens and closes a fridge door, and lists the food inside
## (the list is shown by the panel_scene, e.g. the fridge inventory panel).

## The door and everything attached to it (handle, magnets), as paths.
## They must be children of the same node (the fridge).
@export var door_paths: Array[NodePath] = []
## Hinge position, in the fridge's own coordinates.
@export var hinge_position: Vector3 = Vector3.ZERO
## How far the door swings open. Negative = hinge on the left.
@export var open_angle_degrees: float = -95.0
## Seconds the door takes to open or close.
@export var open_time: float = 0.35
## Optional light that switches on inside the fridge while it is open.
@export var interior_light: Light3D
## Placeholder food inventory, shown on screen while the fridge is open.
@export var food_items: PackedStringArray = []

var _doors: Array[Node3D] = []
var _closed_transforms: Array[Transform3D] = []
var _angle: float = 0.0
var _tween: Tween


func _ready() -> void:
	super()
	for path in door_paths:
		var door := get_node_or_null(path) as Node3D
		if door != null:
			_doors.append(door)
			_closed_transforms.append(door.transform)
	if interior_light != null:
		interior_light.visible = false


func is_door_open() -> bool:
	return _angle != 0.0


func _on_start(interactor: Node3D) -> void:
	face_towards(interactor, get_parent().global_position)
	_swing_to(open_angle_degrees)
	if interior_light != null:
		interior_light.visible = true


func _on_stop(_interactor: Node3D) -> void:
	_swing_to(0.0)
	if interior_light != null:
		interior_light.visible = false


func _swing_to(target_degrees: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_apply_angle, _angle, target_degrees, open_time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Rotates every door part around the hinge by the given angle.
func _apply_angle(degrees: float) -> void:
	_angle = degrees
	var hinge := Transform3D(Basis.IDENTITY, hinge_position)
	var swing := Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)), Vector3.ZERO)
	var around_hinge: Transform3D = hinge * swing * hinge.affine_inverse()
	for i in _doors.size():
		_doors[i].transform = around_hinge * _closed_transforms[i]
