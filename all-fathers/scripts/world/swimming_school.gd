class_name SwimmingSchool
extends Node3D
## Moves a small school of fish (one merged mesh) slowly to and fro with a
## gentle bob: the aquarium and the koi pond (1.1). Purely decorative.

## How far it wanders from its start position (metres per axis).
@export var radius: Vector3 = Vector3(0.12, 0.04, 0.03)
## Seconds for one full loop.
@export var period: float = 9.0
## Turns the school slowly around its centre (koi pond).
@export var turn_speed: float = 0.0

var _origin: Vector3
var _t: float = 0.0


func _ready() -> void:
	_origin = position
	_t = randf() * period


func _process(delta: float) -> void:
	_t += delta
	var a: float = TAU * _t / maxf(period, 0.1)
	position = _origin + Vector3(sin(a) * radius.x, sin(a * 2.3) * radius.y, sin(a * 0.7 + 1.0) * radius.z)
	if turn_speed != 0.0:
		rotation.y += turn_speed * delta
