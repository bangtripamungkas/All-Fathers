class_name FatherController
extends CharacterBody3D
## Moves the father with WASD / arrow keys, a gamepad stick or the touch stick.
##
## Movement is relative to the active camera, so "W" always walks
## "up the screen" no matter how the isometric camera is rotated.
## 1.2: he walks by default and runs while `run` is held (Shift, left stick
## click) or when an analog stick (pad or touch) is pushed all the way.

## Walking speed in meters per second.
@export var move_speed: float = 2.2
## Running speed in meters per second.
@export var run_speed: float = 4.2
## Analog stick deflection (0..1) from which he runs.
@export var analog_run_threshold: float = 0.92
## How quickly the father reaches top speed / comes to a stop.
@export var acceleration: float = 25.0
## How quickly the body turns to face the walking direction.
@export var turn_speed: float = 12.0

## The visual part of the character (meshes). Rotated to face the walking
## direction, while the collision capsule stays upright and unrotated.
@onready var _visual: Node3D = $Visual

## True while the last movement input came from an analog stick or touch.
var _analog_input: bool = false


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		_analog_input = false
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) > 0.3:
			_analog_input = true
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		_analog_input = true


## The speed for this input: walk, or run (held run button / stick pushed fully).
func get_target_speed(input_strength: float) -> float:
	var running := Input.is_action_pressed(&"run") \
		or (_analog_input and input_strength >= analog_run_threshold)
	return run_speed if running else move_speed


func _physics_process(delta: float) -> void:
	# Gravity, so the father stays on the floor.
	if not is_on_floor():
		velocity += get_gravity() * delta

	var input_dir: Vector2 = Input.get_vector(
		"move_left", "move_right", "move_forward", "move_back"
	)
	var direction: Vector3 = _camera_relative_direction(input_dir)

	# Smoothly accelerate toward the desired horizontal velocity.
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var speed: float = get_target_speed(input_dir.length())
	horizontal = horizontal.move_toward(direction * speed, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	move_and_slide()

	# Turn to face the walking direction (the model's front is +Z).
	if direction.length_squared() > 0.001:
		var target_yaw: float = atan2(direction.x, direction.z)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, target_yaw, turn_speed * delta)


## Converts 2D input (x = right, y = down) into a flat 3D world direction
## based on where the current camera is looking.
func _camera_relative_direction(input_dir: Vector2) -> Vector3:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return Vector3(input_dir.x, 0.0, input_dir.y)

	var forward: Vector3 = -camera.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()

	var right: Vector3 = camera.global_basis.x
	right.y = 0.0
	right = right.normalized()

	# input_dir.y is negative when pressing "forward", hence the minus sign.
	return right * input_dir.x - forward * input_dir.y
