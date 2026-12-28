class_name CatchStage
extends Node3D
## The 3D catch presentation on the results screen: the caught fish shown
## side-on at its real size (the same scale and proportions as in the lake),
## lying in front of a measuring board marked in centimeters, its nose at 0.
## The camera backs off to fit the fish, so a MONSTER fills the board with
## big numbers while a MISERABLE one sits small on a short board - the size
## reads from the ruler, not from the label alone. A sunburst backdrop in the
## size-class colour sits behind.

@export var camera: Camera3D
## The fish model is placed under this node (FishingUI.get_preview_model()).
@export var model_holder: Node3D
@export var board_color: Color = Color(0.86, 0.78, 0.6)
@export var tick_color: Color = Color(0.12, 0.1, 0.08)
@export var fov: float = 24.0
## Gentle turn of the fish, radians (it stays side-on).
@export var sway: float = 0.1
## Board length: 0 = just this fish, 1 = the species' biggest. In between, a
## small fish lies on a long board (it looks small), a MONSTER fills it.
@export_range(0.0, 1.0) var board_species_share: float = 0.5

var fish_length_m: float = 0.3
## Centimeters between numbered marks on the board (for tests).
var label_step_cm: int = 5
## Length of the ruler on the board, cm (for tests).
var board_length_cm: float = 0.0
var _board: Node3D
var _backdrop: MeshInstance3D
var _backdrop_mat: ShaderMaterial
var _time: float = 0.0
var _model: Node3D
var _nose_x: float = 0.0
var _tail_x: float = 0.0
var _top: float = 0.0
var _bottom: float = 0.0
var _depth: float = 0.0
var _board_x0: float = 0.0
var _board_x1: float = 0.0
var _board_top: float = 0.0
var _board_bottom: float = 0.0
var _board_z: float = 0.0


func _ready() -> void:
	_backdrop_mat = ShaderMaterial.new()
	_backdrop_mat.shader = load("res://assets/shaders/catch_backdrop.gdshader")
	_backdrop = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.material = _backdrop_mat
	_backdrop.mesh = quad
	_backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_backdrop)
	get_viewport().size_changed.connect(frame)


func _process(delta: float) -> void:
	_time += delta
	if _model != null and is_instance_valid(_model):
		_model.rotation.y = -PI * 0.5 + sin(_time * 0.7) * sway


## Shows a fish of this size (cm). girth: the individual's plumpness.
func present(fish: FishData, size_cm: float, girth: float = 1.0) -> Node3D:
	for child in model_holder.get_children():
		child.queue_free()
	if _board != null:
		_board.queue_free()
		_board = null
	_model = null
	_time = 0.0
	fish_length_m = size_cm / 100.0
	var L: float = fish_length_m
	# Fish extent once turned side-on (head to -x): nose, tail, top, bottom, depth.
	_nose_x = -L * 0.5
	_tail_x = L * 0.5
	_top = L * 0.15
	_bottom = -L * 0.15
	_depth = L * 0.06
	if fish.model_scene != null:
		_model = fish.model_scene.instantiate() as Node3D
		model_holder.add_child(_model)
		var scale := fish.get_body_scale(size_cm) * Vector3(girth, girth, 1.0)
		_model.scale = scale
		if _model is FishModel:
			(_model as FishModel).set_size_morph(fish.get_size_morph(size_cm))
		_model.rotation.y = -PI * 0.5  # the model's head (+z) to the left, flank to the camera
		var box := _model_box(_model)
		if box.size != Vector3.ZERO:
			_nose_x = -box.end.z * scale.z
			_tail_x = -box.position.z * scale.z
			_top = box.end.y * scale.y
			_bottom = box.position.y * scale.y
			_depth = maxf(box.size.x * scale.x * 0.5, 0.005)
	_board = _build_board(size_cm, lerpf(size_cm, maxf(fish.max_size_cm, size_cm), board_species_share))
	add_child(_board)
	var cls: int = fish.get_size_class(size_cm)
	_backdrop_mat.set_shader_parameter(&"ray_color", FishData.size_class_color(cls))
	_backdrop_mat.set_shader_parameter(&"ray_strength", lerpf(0.22, 0.45, cls / 5.0))
	_backdrop_mat.set_shader_parameter(&"ray_count", 10.0 + cls * 2.0)
	frame()
	return _model


## Backdrop colours (0.6.1: the results screen tints it by size class).
func set_backdrop_colors(base: Color, rays: Color) -> void:
	_backdrop_mat.set_shader_parameter(&"base_color", base)
	_backdrop_mat.set_shader_parameter(&"ray_color", rays)


## Points the camera so the board and the fish fill the view.
func frame() -> void:
	if camera == null or _board == null:
		return
	var aspect: float = 1.6
	var vp := get_viewport()
	if vp != null and vp.get_visible_rect().size.y > 1.0:
		aspect = vp.get_visible_rect().size.x / vp.get_visible_rect().size.y
	var L: float = (_board_x1 - _board_x0) / 1.2
	var t: float = tan(deg_to_rad(fov) * 0.5)
	var left: float = _board_x0 - L * 0.04
	var right: float = _board_x1 + L * 0.04
	var low: float = _board_bottom - L * 0.03
	var high: float = maxf(_top, _board_top) + L * 0.05
	var center := Vector3((left + right) * 0.5, (low + high) * 0.5, 0.0)
	var dist: float = maxf((right - left) * 0.5 / (t * aspect), (high - low) * 0.5 / t) + _depth
	camera.fov = fov
	camera.near = maxf(dist * 0.02, 0.005)
	camera.far = dist * 8.0
	camera.global_transform = Transform3D(Basis.IDENTITY, center + Vector3(0.0, 0.0, dist))
	# Backdrop fills the view behind everything.
	var back_z: float = _board_z - L * 0.3
	var h: float = 2.0 * (dist - back_z) * t * 1.15
	_backdrop.position = Vector3(center.x, center.y, back_z)
	_backdrop.scale = Vector3(h * aspect, h, 1.0)


## For tests: the fish's real length in the scene (nose to tail, meters).
func get_shown_length() -> float:
	return _tail_x - _nose_x


static func _model_box(model: Node3D) -> AABB:
	var mesh := model.get_node_or_null(^"Mesh") as MeshInstance3D
	if mesh == null:
		for child in model.get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).mesh != null:
				mesh = child
				break
	if mesh == null or mesh.mesh == null:
		return AABB()
	return mesh.transform * mesh.mesh.get_aabb()


## Board behind the fish with a cm ruler along its lower edge, 0 at the nose.
func _build_board(size_cm: float, board_for_cm: float) -> Node3D:
	var root := Node3D.new()
	root.name = "MeasuringBoard"
	var L: float = size_cm / 100.0
	var want_cm: float = board_for_cm * 1.06
	label_step_cm = 50
	for step in [1, 2, 5, 10, 20, 25, 50]:
		if want_cm / step <= 8.0:
			label_step_cm = step
			break
	var board_cm: float = ceilf(want_cm / label_step_cm - 0.15) * label_step_cm
	board_length_cm = board_cm
	# Board and labels are sized from the board, not the fish, so a small fish
	# looks small on it.
	L = board_cm / 100.0 / 1.1
	var minor_cm: float = label_step_cm / 5.0 if label_step_cm % 5 == 0 else label_step_cm / 2.0
	var strip_h: float = L * 0.11
	_board_x0 = _nose_x - L * 0.05
	_board_x1 = _nose_x + board_cm / 100.0 + L * 0.06
	# Room for fins (they grow with size_morph in the shader).
	_board_top = _top * 1.35 + L * 0.03
	_board_bottom = _bottom * 1.35 - strip_h - L * 0.01
	_board_z = -_depth - L * 0.012
	var wood := StandardMaterial3D.new()
	wood.albedo_color = board_color
	wood.roughness = 0.85
	var board := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(_board_x1 - _board_x0, _board_top - _board_bottom, L * 0.02)
	box.material = wood
	board.mesh = box
	board.position = Vector3((_board_x0 + _board_x1) * 0.5, (_board_top + _board_bottom) * 0.5, _board_z - L * 0.01)
	root.add_child(board)
	# Ticks: one mesh of thin quads on the board face.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	var front: float = _board_z + L * 0.0015
	var y_edge: float = _board_bottom + strip_h
	var steps: int = int(floor(board_cm / minor_cm + 0.001))
	var per_label: int = roundi(label_step_cm / minor_cm)
	for i in steps + 1:
		var cm: float = i * minor_cm
		var x: float = _nose_x + cm / 100.0
		var major: bool = i % per_label == 0
		var len_t: float = strip_h * (0.5 if major else 0.25)
		var w: float = L * (0.0035 if major else 0.002)
		_quad(st, Vector3(x - w, y_edge - len_t, front), Vector3(x + w, y_edge, front))
		if major:
			var label := Label3D.new()
			label.text = "%d" % roundi(cm) if i > 0 else "0"
			label.font_size = 64
			label.outline_size = 0
			label.modulate = tick_color
			label.pixel_size = strip_h * 0.34 / 64.0
			label.position = Vector3(x, _board_bottom + strip_h * 0.24, front + L * 0.001)
			label.shaded = false
			label.double_sided = false
			root.add_child(label)
	var unit := Label3D.new()
	unit.text = "cm"
	unit.font_size = 64
	unit.outline_size = 0
	unit.modulate = tick_color
	unit.pixel_size = strip_h * 0.3 / 64.0
	unit.position = Vector3(_board_x1 - L * 0.04, _board_top - strip_h * 0.3, front + L * 0.001)
	root.add_child(unit)
	# Edge line under the ticks and the nose stop at 0.
	_quad(st, Vector3(_board_x0, y_edge - L * 0.0025, front), Vector3(_board_x1, y_edge + L * 0.0015, front))
	_quad(st, Vector3(_nose_x - L * 0.012, y_edge, front), Vector3(_nose_x, _board_top, front))
	var ticks := MeshInstance3D.new()
	ticks.mesh = st.commit()
	var tick_mat := StandardMaterial3D.new()
	tick_mat.albedo_color = tick_color
	tick_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tick_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ticks.material_override = tick_mat
	root.add_child(ticks)
	return root


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var p0 := Vector3(a.x, a.y, a.z)
	var p1 := Vector3(b.x, a.y, a.z)
	var p2 := Vector3(b.x, b.y, a.z)
	var p3 := Vector3(a.x, b.y, a.z)
	for p in [p0, p2, p1, p0, p3, p2]:
		st.add_vertex(p)
