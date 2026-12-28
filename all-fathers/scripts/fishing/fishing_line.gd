class_name FishingLine
extends MeshInstance3D
## Draws the fishing line from the rod tip to the float, with a gentle sag.
## Place this node at the scene origin (it draws in world coordinates).

@export var rod: FishingRod
@export var bobber: Node3D
## The controller, used to straighten the line under tension (optional).
@export var controller: FishingController
@export var points: int = 20
## How much the line sags in the middle, per meter of length.
@export var sag_per_meter: float = 0.06
@export var line_color: Color = Color(0.92, 0.92, 0.88, 0.9)
## Line colour near breaking tension.
@export var danger_color: Color = Color(1.0, 0.25, 0.15, 1.0)
## Tension (0..1) where the line starts to change colour and vibrate.
@export var strain_start: float = 0.55

var _mesh := ImmediateMesh.new()
var _material: StandardMaterial3D


func _ready() -> void:
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = line_color
	material_override = material
	_material = material
	# The line moves every frame; never let it be culled by a stale box.
	extra_cull_margin = 1000.0
	# 0.9.1: draw after the controller has moved the float this frame.
	process_priority = 10


func _process(_delta: float) -> void:
	_mesh.clear_surfaces()
	if rod == null or bobber == null or not bobber.visible:
		return
	var a: Vector3 = to_local(rod.get_tip_position())
	var b: Vector3 = to_local(bobber.global_position + Vector3.UP * 0.05)
	var tension: float = 0.0
	if controller != null and controller.state == FishingController.State.REELING:
		tension = 0.4 + controller.tension * 0.6
	var sag: float = a.distance_to(b) * sag_per_meter * (1.0 - tension)
	# Under strain the line turns red and hums (vibrates).
	var strain: float = 0.0
	if controller != null and controller.state == FishingController.State.REELING:
		strain = clampf((controller.tension - strain_start) / maxf(1.0 - strain_start, 0.01), 0.0, 1.0)
	_material.albedo_color = line_color.lerp(danger_color, strain)
	var side: Vector3 = (b - a).cross(Vector3.UP).normalized()
	var hum: float = sin(Time.get_ticks_msec() * 0.11) * 0.025 * strain * strain
	_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in points + 1:
		var t: float = float(i) / float(points)
		var p: Vector3 = a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		p += side * hum * sin(t * PI * 3.0)
		_mesh.surface_add_vertex(p)
	_mesh.surface_end()
