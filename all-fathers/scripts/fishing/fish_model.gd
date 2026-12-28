class_name FishModel
extends Node3D
## A procedural fish model. The swimming itself happens in the fish shaders
## (fish_swim.gdshaderinc); this script feeds them per-fish values: tail beat
## phase, swing strength, turn curve, fin beat and mouth opening.
##
## A FishAgent drives it while the fish swims in the lake. Anywhere else
## (the catch results preview, the editor) it plays a calm idle swim.

## Play a calm idle swim when no FishAgent drives this model.
@export var autoplay: bool = true
## Tail beats per second during the idle swim.
@export var idle_tail_frequency: float = 1.3
@export var mesh_path: NodePath = ^"Mesh"

var swim_phase: float = 0.0
var swim_amp: float = 0.4
var turn_bend: float = 0.0
var fin_phase: float = 0.0
var jaw_open: float = 0.0
## True while a FishAgent controls the animation.
var driven: bool = false
## -1 (smallest of its kind) .. +1 (largest): size-dependent proportions
## (head, back, tail base, fins), see fish_swim.gdshaderinc.
var size_morph: float = 0.0

var _mesh: GeometryInstance3D
var _time: float = 0.0


func _ready() -> void:
	_mesh = get_node_or_null(mesh_path) as GeometryInstance3D
	swim_phase = randf() * TAU
	fin_phase = randf() * TAU
	_push()


func _process(delta: float) -> void:
	if driven or not autoplay:
		return
	_time += delta
	advance(delta, idle_tail_frequency, 0.45, sin(_time * 0.4) * 0.15, 1.2, 0.0)


## Moves the animation forward. frequency = tail beats per second,
## amplitude 0..1, bend -1..1 (turning), fin_speed = fin beats per second.
func advance(delta: float, frequency: float, amplitude: float, bend: float, fin_speed: float, mouth: float) -> void:
	swim_phase = fposmod(swim_phase + delta * TAU * frequency, TAU)
	fin_phase = fposmod(fin_phase + delta * TAU * fin_speed, TAU)
	swim_amp = amplitude
	turn_bend = bend
	jaw_open = mouth
	_push()


## Body proportions for this individual's size (FishData.get_size_morph).
func set_size_morph(value: float) -> void:
	size_morph = clampf(value, -1.0, 1.0)
	_push()


## World position of the mouth (where the bait goes).
func get_mouth_position() -> Vector3:
	var mouth := get_node_or_null(^"Mouth") as Node3D
	return mouth.global_position if mouth != null else global_position


func _push() -> void:
	if _mesh == null:
		return
	_mesh.set_instance_shader_parameter(&"swim_phase", swim_phase)
	_mesh.set_instance_shader_parameter(&"swim_amp", swim_amp)
	_mesh.set_instance_shader_parameter(&"turn_bend", turn_bend)
	_mesh.set_instance_shader_parameter(&"fin_phase", fin_phase)
	_mesh.set_instance_shader_parameter(&"jaw_open", jaw_open)
	_mesh.set_instance_shader_parameter(&"size_morph", size_morph)
