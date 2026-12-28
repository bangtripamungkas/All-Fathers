class_name HomeLights
extends Node3D
## Evening lamps of the home (1.1): the OmniLight3D children fade in when
## the sun goes down and out in the morning, following the scene's
## GameClock. Kept to a handful of lights without shadows, because every
## light costs an extra pass per object in the Compatibility renderer.

## Hour the lamps start to come on, and the hour they are fully on.
@export var on_start_hour: float = 17.5
@export var on_full_hour: float = 18.8
## Morning: fully on until this hour, off from `off_hour`.
@export var off_start_hour: float = 5.3
@export var off_hour: float = 6.4

var _clock: GameClock
var _lights: Array[OmniLight3D] = []
var _energy: Array[float] = []


func _ready() -> void:
	for c in get_children():
		if c is OmniLight3D:
			_lights.append(c as OmniLight3D)
			_energy.append((c as OmniLight3D).light_energy)
	_apply()


func _process(_delta: float) -> void:
	_apply()


## 0 = lamps off (day) .. 1 = fully on (night).
func get_level() -> float:
	if _clock == null or not is_instance_valid(_clock):
		_clock = get_tree().get_first_node_in_group(&"game_clock") as GameClock
	if _clock == null:
		return 0.0
	var h: float = _clock.get_hour()
	if h >= on_start_hour:
		return clampf(inverse_lerp(on_start_hour, on_full_hour, h), 0.0, 1.0)
	if h < off_start_hour:
		return 1.0
	return 1.0 - clampf(inverse_lerp(off_start_hour, off_hour, h), 0.0, 1.0)


func _apply() -> void:
	var level: float = get_level()
	for i in _lights.size():
		_lights[i].visible = level > 0.01
		_lights[i].light_energy = _energy[i] * level
