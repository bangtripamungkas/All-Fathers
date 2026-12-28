class_name IsometricCamera
extends Camera3D
## Orthographic isometric camera that smoothly follows a target node.
##
## The angle is fixed (classic isometric: 45° yaw, ~35.26° pitch down).
## Change the exported values in the Inspector to tweak the look.

## The node to follow (usually the father).
@export var target: Node3D
## Horizontal rotation around the target, in degrees.
@export var yaw_degrees: float = 45.0
## How far the camera looks down, in degrees. 35.264 = "true" isometric.
@export var pitch_degrees: float = 35.264
## Distance from the target. With an orthographic camera this does not
## change zoom; it only needs to be large enough to avoid clipping.
@export var distance: float = 20.0
## How quickly the camera catches up with the target. 0 = no smoothing.
@export var follow_speed: float = 6.0
@export_group("Zoom (1.1)")
## Mouse wheel, + / - keys and pinch (magnify) gestures change the
## orthographic size between these limits (smaller = closer).
@export var zoom_enabled: bool = true
@export var zoom_min: float = 9.0
@export var zoom_max: float = 28.0
@export var zoom_step: float = 1.6
@export var zoom_speed: float = 10.0

var _zoom_target: float = 0.0


func _ready() -> void:
	_zoom_target = size
	rotation_degrees = Vector3(-pitch_degrees, yaw_degrees, 0.0)
	# Start exactly on the target so the first frame doesn't "swoop" in.
	if target != null:
		global_position = _desired_position()


func _unhandled_input(event: InputEvent) -> void:
	if not zoom_enabled:
		return
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(-zoom_step)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(zoom_step)
	elif event is InputEventKey and event.pressed:
		var key := (event as InputEventKey).physical_keycode
		if key == KEY_EQUAL or key == KEY_KP_ADD:
			zoom_by(-zoom_step)
		elif key == KEY_MINUS or key == KEY_KP_SUBTRACT:
			zoom_by(zoom_step)
	elif event is InputEventMagnifyGesture:
		var factor: float = (event as InputEventMagnifyGesture).factor
		if factor > 0.0:
			_zoom_target = clampf(_zoom_target / factor, zoom_min, zoom_max)


## Changes the zoom target by `amount` metres of view height.
func zoom_by(amount: float) -> void:
	_zoom_target = clampf(_zoom_target + amount, zoom_min, zoom_max)


func _process(delta: float) -> void:
	if zoom_enabled and absf(size - _zoom_target) > 0.001:
		size = lerpf(size, _zoom_target, 1.0 - exp(-zoom_speed * delta))


func _physics_process(delta: float) -> void:
	if target == null:
		return

	var desired: Vector3 = _desired_position()
	if follow_speed <= 0.0:
		global_position = desired
	else:
		# Frame-rate independent smoothing.
		var weight: float = 1.0 - exp(-follow_speed * delta)
		global_position = global_position.lerp(desired, weight)


func _desired_position() -> Vector3:
	# The camera's local +Z axis points away from what it is looking at.
	return target.global_position + global_basis.z * distance
