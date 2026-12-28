class_name FishingFloat
extends Node3D
## The fishing float (bobber). Dangles from the rod tip, flies in an arc
## when cast, bobs on the water, dips on nibbles and plunges on a bite.

enum Mode { HANGING, FLYING, FLOATING, BITE, HOOKED }

@export var water_height: float = 0.0
## How far below the rod tip the float hangs before casting.
@export var hang_length: float = 0.6

var mode: Mode = Mode.HANGING
var _rod: FishingRod
var _rest: Vector3
var _dip: float = 0.0
var _wake: float = 0.0
var _time: float = 0.0
var _fly_from: Vector3
var _fly_to: Vector3
var _fly_arc: float = 2.0
var _dip_tween: Tween
var _ripple_mesh: TorusMesh
var _ripple_material: StandardMaterial3D


func _ready() -> void:
	_ripple_mesh = TorusMesh.new()
	_ripple_mesh.inner_radius = 0.92
	_ripple_mesh.outer_radius = 1.0
	_ripple_mesh.rings = 32
	_ripple_mesh.ring_segments = 4
	_ripple_material = StandardMaterial3D.new()
	_ripple_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ripple_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ripple_material.albedo_color = Color(0.9, 0.95, 1.0, 0.55)
	_ripple_mesh.material = _ripple_material


func hang_from(rod: FishingRod) -> void:
	_rod = rod
	_kill_dip()
	_dip = 0.0
	mode = Mode.HANGING
	rotation = Vector3.ZERO


func fly(from: Vector3, to: Vector3, duration: float, arc_height: float) -> void:
	_fly_from = from
	_fly_to = to
	_fly_arc = arc_height
	mode = Mode.FLYING
	var tween := create_tween()
	tween.tween_method(_fly_step, 0.0, 1.0, duration)


func land() -> void:
	mode = Mode.FLOATING
	_rest = Vector3(_fly_to.x, water_height, _fly_to.z)
	global_position = _rest
	spawn_ripple(_rest, 1.6, 1.2)
	spawn_ripple(_rest, 0.8, 0.8)


func nibble() -> void:
	_animate_dip(-0.06, 0.12, 0.3)
	spawn_ripple(_rest, 0.6, 0.6)


func plunge() -> void:
	mode = Mode.BITE
	_animate_dip(-0.35, 0.12, 0.0)
	spawn_ripple(_rest, 2.2, 1.0)
	spawn_ripple(_rest, 1.2, 0.7)


## Before a bite: the float is reeled a little closer (it keeps floating).
func slide_to(pos: Vector3) -> void:
	var moved: float = Vector2(pos.x - _rest.x, pos.z - _rest.z).length()
	_rest = Vector3(pos.x, water_height, pos.z)
	_wake += moved
	if _wake > 0.6:
		_wake = 0.0
		spawn_ripple(_rest, 0.7, 0.7)


## Where the float rests on the water.
func get_rest_position() -> Vector3:
	return _rest


## While reeling: the float is dragged (half under water) toward the shore.
func drag_to(pos: Vector3) -> void:
	if mode != Mode.HOOKED:
		mode = Mode.HOOKED
		_kill_dip()
	global_position = Vector3(pos.x, water_height - 0.08, pos.z)
	if randf() < 0.04:
		spawn_ripple(global_position, 0.7, 0.6)


func is_under_water() -> bool:
	return global_position.y < water_height - 0.05


func spawn_ripple(at: Vector3, size: float, duration: float) -> void:
	var ring := MeshInstance3D.new()
	ring.mesh = _ripple_mesh
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.layers = 4  # layer 3: surface-only effects (the underwater camera skips it)
	get_parent().add_child(ring)
	ring.global_position = Vector3(at.x, water_height + 0.02, at.z)
	ring.scale = Vector3(0.1, 0.02, 0.1)
	var tween := ring.create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(size, 0.02, size), duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring, "transparency", 1.0, duration)
	tween.chain().tween_callback(ring.queue_free)


func _process(delta: float) -> void:
	_time += delta
	match mode:
		Mode.HANGING:
			if _rod != null:
				var sway := Vector3(sin(_time * 1.3), 0.0, cos(_time * 1.1)) * 0.03
				var target: Vector3 = _rod.get_tip_position() + Vector3.DOWN * hang_length + sway
				# Glide back to the rod after reeling in (no jump), then follow it exactly.
				var gap: float = global_position.distance_to(target)
				global_position = target if gap < 0.02 else global_position.lerp(target, 1.0 - exp(-7.0 * delta))
		Mode.FLOATING, Mode.BITE:
			var bob: float = sin(_time * 2.2) * 0.012
			global_position = _rest + Vector3(0.0, bob + _dip, 0.0)
			rotation.z = sin(_time * 1.7) * 0.06


func _fly_step(t: float) -> void:
	var pos: Vector3 = _fly_from.lerp(_fly_to, t)
	pos.y += _fly_arc * 4.0 * t * (1.0 - t)
	global_position = pos


func _animate_dip(depth: float, down_time: float, up_time: float) -> void:
	_kill_dip()
	_dip_tween = create_tween()
	_dip_tween.tween_property(self, "_dip", depth, down_time).set_trans(Tween.TRANS_QUAD)
	if up_time > 0.0:
		_dip_tween.tween_property(self, "_dip", 0.0, up_time).set_trans(Tween.TRANS_SINE)


func _kill_dip() -> void:
	if _dip_tween != null:
		_dip_tween.kill()
		_dip_tween = null
