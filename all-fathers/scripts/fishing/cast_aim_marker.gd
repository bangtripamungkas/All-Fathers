class_name CastAimMarker
extends Node3D
## Shows where a cast will go, on the water: a dashed line from the rod in
## the aimed direction and, while charging, a ring where the float will land
## (its size is the random spread). Gold while the power rises, red when it
## falls back (overcharge). Only in IDLE and CHARGING, and only seen from
## above the water (visual layer 3, which the underwater camera skips).

@export var controller: FishingController
@export var dash_count: int = 22
@export var rise_color: Color = Color(1.0, 0.84, 0.35, 0.85)
@export var fall_color: Color = Color(1.0, 0.35, 0.22, 0.9)
@export var idle_color: Color = Color(1.0, 1.0, 1.0, 0.45)
## How far the aim line reaches before you start charging (m).
@export var idle_length: float = 9.0
## Visual layer bit (layer 3 = 4: surface-only effects).
@export_flags_3d_render var layer_mask: int = 4

var _dashes: MultiMeshInstance3D
var _ring: MeshInstance3D
var _material: StandardMaterial3D
var _time: float = 0.0


func _ready() -> void:
	top_level = true
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.no_depth_test = false
	_material.albedo_color = idle_color
	var dash := BoxMesh.new()
	dash.size = Vector3(0.09, 0.01, 0.45)
	dash.material = _material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = dash
	mm.instance_count = dash_count
	_dashes = MultiMeshInstance3D.new()
	_dashes.multimesh = mm
	_dashes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dashes.layers = layer_mask
	_dashes.extra_cull_margin = 60.0
	add_child(_dashes)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.0
	torus.rings = 40
	torus.ring_segments = 4
	torus.material = _material
	_ring = MeshInstance3D.new()
	_ring.mesh = torus
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.layers = layer_mask
	add_child(_ring)
	visible = false


func _process(delta: float) -> void:
	_time += delta
	if controller == null or controller.config == null:
		visible = false
		return
	var st: int = controller.state
	var charging: bool = st == FishingController.State.CHARGING
	visible = st == FishingController.State.IDLE or charging
	if not visible:
		return
	var origin: Vector3 = controller._cast_origin()
	var target: Vector3
	if charging:
		target = controller.estimate_landing_point(controller.get_display_power())
	else:
		target = controller._clamp_to_area(origin + controller._cast_forward() * idle_length)
	var water: float = controller.water_height + 0.03
	origin.y = water
	target.y = water
	var color: Color = idle_color
	if charging:
		color = fall_color if controller.charge_falling else rise_color
	_material.albedo_color = color
	# Dashes along the line, drifting outward so the direction reads at a glance.
	var dir: Vector3 = target - origin
	var length: float = dir.length()
	var basis := Basis.looking_at(dir.normalized() if length > 0.01 else Vector3.FORWARD, Vector3.UP)
	var start: float = 1.2
	var step: float = maxf((length - start) / float(dash_count), 0.3)
	var shift: float = fposmod(_time * 1.5, step)
	for i in dash_count:
		var d: float = start + shift + i * step
		var xf := Transform3D(basis, origin + dir.normalized() * minf(d, length))
		if d > length:
			xf = xf.scaled_local(Vector3.ZERO)  # hidden past the end
		_dashes.multimesh.set_instance_transform(i, xf)
	_ring.visible = charging
	if charging:
		var r: float = maxf(controller.config.cast_spread, 0.4)
		var pulse: float = 1.0 + 0.06 * sin(_time * 8.0)
		_ring.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(r * pulse, 0.02, r * pulse)), target)
