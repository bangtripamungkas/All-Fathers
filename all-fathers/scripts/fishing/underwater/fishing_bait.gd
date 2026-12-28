class_name FishingBait
extends Node3D
## The hook with its bait, hanging on a leader line below the float. It
## sinks after the cast, sways in the current, jerks when a fish nudges it,
## and follows the fish's mouth once a fish takes it. Fish look for this node.
##
## 0.9.1: the bait on the hook matches the bait of the cast (BaitData
## bait_type): earthworm, a piece of bread, or an artificial lure (which
## carries its own hook, so the plain hook is hidden). All three are built
## once at start; changing bait only switches which one is visible.
## The line under water runs from the float to the hook. In a fight the
## float sits where the rod-to-fish line enters the water
## (FishingController.get_line_entry_point), so this line angles toward the
## fish's mouth; it sags a little when slack. It is drawn after the fish has
## moved (process_priority), so it never lags a frame behind the mouth.

@export var bobber: FishingFloat
@export var controller: FishingController
@export var environment: UnderwaterEnvironment
## Bait depth below the float (FishingConfig.bait_depth is used if a controller is set).
@export var depth: float = 1.1
## Length of line below the float while it hangs from the rod.
@export var hang_length: float = 0.25
@export var sink_speed: float = 0.9
## Hook and worm are drawn a bit larger than life so they read on screen.
@export var model_scale: float = 1.7
@export var line_color: Color = Color(0.9, 0.92, 0.9, 0.55)

## The fish holding the bait in its mouth (set by FishPopulation).
var holder: FishAgent

var _sunk: float = 0.0
var _time: float = 0.0
var _jerk: Vector3 = Vector3.ZERO
var _model: Node3D
var _hook: Node3D
var _worm: Node3D
var _bread: Node3D
var _lure: Node3D
## "worm", "bread" or "lure": the bait model shown now.
var visual_kind: String = "worm"
var _line := ImmediateMesh.new()
var _line_instance: MeshInstance3D


func _ready() -> void:
	# Run after the fish and the controller have moved this frame.
	process_priority = 10
	_build_model()
	_line_instance = MeshInstance3D.new()
	_line_instance.mesh = _line
	_line_instance.top_level = true
	_line_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line_instance.extra_cull_margin = 100.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = line_color
	_line_instance.material_override = mat
	add_child(_line_instance)
	if controller != null:
		controller.nibbled.connect(_on_nibbled)
		controller.cast_released.connect(func(_p: float) -> void:
			_sunk = 0.0
			show_bait(controller.get_current_bait()))
		controller.bait_changed.connect(show_bait)
		show_bait(controller.get_current_bait())


## Shows the model for this bait (by bait_type; unknown types = the worm).
func show_bait(b: BaitData) -> void:
	var kind: String = "worm"
	if b != null:
		match b.bait_type:
			BaitData.BaitType.BREAD:
				kind = "bread"
			BaitData.BaitType.ARTIFICIAL_LURE:
				kind = "lure"
	visual_kind = kind
	if _worm == null:
		return
	_worm.visible = kind == "worm"
	_bread.visible = kind == "bread"
	_lure.visible = kind == "lure"
	_hook.visible = kind != "lure"


## True while the bait is in the water waiting for fish.
func is_in_water() -> bool:
	return bobber != null and bobber.mode in [FishingFloat.Mode.FLOATING, FishingFloat.Mode.BITE]


## Where the hook is (what fish swim to).
func get_bait_position() -> Vector3:
	return global_position


func _process(delta: float) -> void:
	if bobber == null:
		return
	_time += delta
	var target_depth: float = controller.config.bait_depth if controller != null and controller.config != null else depth
	var float_pos: Vector3 = bobber.global_position
	var target: Vector3
	match bobber.mode:
		FishingFloat.Mode.HANGING, FishingFloat.Mode.FLYING:
			_sunk = 0.0
			target = float_pos + Vector3.DOWN * hang_length
			if holder != null and is_instance_valid(holder) and holder.has_bait and holder.visible:
				global_position = holder.get_mouth_position()  # a landed fish on the hook
			else:
				global_position = target if bobber.mode == FishingFloat.Mode.FLYING \
						else global_position.lerp(target, 1.0 - exp(-12.0 * delta))
		_:
			if holder != null and is_instance_valid(holder) and holder.has_bait:
				global_position = holder.get_mouth_position()
			else:
				_sunk = minf(_sunk + sink_speed * delta, target_depth)
				var floor_y: float = environment.get_height(float_pos.x, float_pos.z) + 0.3 if environment != null else -10.0
				var y: float = maxf(float_pos.y - 0.05 - _sunk, floor_y)
				var current := Vector3(sin(_time * 0.8) * 0.03, sin(_time * 1.3) * 0.01, cos(_time * 0.6) * 0.03)
				_jerk = _jerk.move_toward(Vector3.ZERO, delta * 0.6)
				target = Vector3(float_pos.x, y, float_pos.z) + current * minf(_sunk, 1.0) + _jerk
				global_position = global_position.lerp(target, 1.0 - exp(-10.0 * delta))
	# The hook hangs from the line, turning slowly; the worm wriggles, the
	# lure swims nose-first and wobbles harder when it is retrieved.
	_model.rotation = Vector3(sin(_time * 1.1) * 0.12, _time * 0.25, sin(_time * 0.9) * 0.1)
	match visual_kind:
		"worm":
			_worm.rotation = Vector3(0.0, 0.0, sin(_time * 3.0) * 0.25)
		"bread":
			_bread.rotation = Vector3(sin(_time * 0.7) * 0.2, 0.0, sin(_time * 0.5) * 0.15)
		"lure":
			var moving: float = controller.retrieve_speed_ratio if controller != null else 0.0
			_lure.rotation = Vector3(0.0, 0.0, sin(_time * lerpf(3.0, 14.0, moving)) * lerpf(0.12, 0.45, moving))
	_draw_line(float_pos)


func _on_nibbled() -> void:
	_jerk = Vector3(randf_range(-0.05, 0.05), -0.04, randf_range(-0.05, 0.05))


func _draw_line(float_pos: Vector3) -> void:
	_line.clear_surfaces()
	var hooked: bool = controller != null and controller.state == FishingController.State.REELING
	# In the fight the float is the water entry point: start at its centre so
	# the surface line (which ends just above it) and this one meet.
	var top: Vector3 = float_pos if hooked else float_pos + Vector3.DOWN * 0.08
	var bottom := get_line_attach_point()
	var length: float = top.distance_to(bottom)
	var sag: float = 0.0
	if hooked:
		sag = length * 0.05 * (1.0 - clampf(controller.tension * 1.4, 0.0, 1.0))
	_line.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var segments: int = 8 if sag > 0.002 else 1
	for i in segments + 1:
		var t: float = float(i) / float(segments)
		var p: Vector3 = top.lerp(bottom, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		_line.surface_add_vertex(p)
	_line.surface_end()


## Where the line ties on: the hook eye, or the nose of the lure. With a
## fish on, that is at its mouth.
func get_line_attach_point() -> Vector3:
	return global_position + Vector3.UP * 0.03 * model_scale


func _build_model() -> void:
	_model = Node3D.new()
	_model.name = "HookAndBait"
	_model.scale = Vector3.ONE * model_scale
	add_child(_model)
	_hook = Node3D.new()
	_hook.name = "Hook"
	_model.add_child(_hook)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.62, 0.64, 0.66)
	steel.metallic = 0.9
	steel.roughness = 0.25
	steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lead := StandardMaterial3D.new()
	lead.albedo_color = Color(0.32, 0.33, 0.34)
	lead.metallic = 0.4
	lead.roughness = 0.5
	var worm_mat := StandardMaterial3D.new()
	worm_mat.albedo_color = Color(0.62, 0.30, 0.28)
	worm_mat.roughness = 0.35
	worm_mat.rim_enabled = true
	worm_mat.rim = 0.3
	worm_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# J-shaped hook: shank down from the eye, bend, point back up.
	var hook_pts: Array = [Vector3(0, 0.03, 0), Vector3(0, -0.005, 0)]
	for k in 7:
		var a: float = PI * float(k) / 6.0
		hook_pts.append(Vector3(0.006 - cos(a) * 0.006 - 0.0, -0.005 - sin(a) * 0.008, 0.0) + Vector3(-0.0, 0, 0))
	hook_pts.append(Vector3(0.012, 0.006, 0.0))
	_add_tube(_hook, hook_pts, 0.0009, steel)
	_add_tube(_hook, [Vector3(0.012, 0.006, 0), Vector3(0.0105, 0.003, 0)], 0.0012, steel)  # barb
	var eye := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.0012
	torus.outer_radius = 0.0022
	eye.mesh = torus
	eye.material_override = steel
	eye.position = Vector3(0, 0.032, 0)
	eye.rotation = Vector3(0, 0, PI * 0.5)
	_hook.add_child(eye)
	# Split-shot sinker on the line above the hook.
	var shot := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.004
	sphere.height = 0.008
	shot.mesh = sphere
	shot.material_override = lead
	shot.position = Vector3(0, 0.09, 0)
	_model.add_child(shot)

	# Earthworm threaded on the hook, with loose wriggling ends.
	_worm = Node3D.new()
	_worm.name = "Worm"
	_worm.position = Vector3(0.003, -0.004, 0)
	_hook.add_child(_worm)
	var worm_pts: Array = []
	for k in 14:
		var t: float = float(k) / 13.0
		worm_pts.append(Vector3(sin(t * 5.0) * 0.012 + t * 0.006, 0.026 - t * 0.05, cos(t * 4.0) * 0.008))
	_add_tube(_worm, worm_pts, 0.0028, worm_mat, true)
	_build_bread()
	_build_lure(steel)
	show_bait(controller.get_current_bait() if controller != null else null)


## A pinched piece of bread squeezed onto the hook: a few soft lumps, pale
## crumb with a darker crust side.
func _build_bread() -> void:
	_bread = Node3D.new()
	_bread.name = "Bread"
	_bread.position = Vector3(0.004, -0.006, 0)
	_hook.add_child(_bread)
	var crumb := StandardMaterial3D.new()
	crumb.albedo_color = Color(0.93, 0.88, 0.74)
	crumb.roughness = 0.95
	crumb.rim_enabled = true
	crumb.rim = 0.4
	var crust := StandardMaterial3D.new()
	crust.albedo_color = Color(0.72, 0.5, 0.26)
	crust.roughness = 0.9
	var lumps: Array = [[Vector3(0, 0, 0), 0.011, crumb], [Vector3(0.006, 0.006, 0.003), 0.008, crumb],
			[Vector3(-0.005, -0.005, -0.002), 0.008, crumb], [Vector3(0.004, -0.003, 0.006), 0.006, crust]]
	for l in lumps:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = l[1]
		sm.height = l[1] * 1.6
		sm.radial_segments = 10
		sm.rings = 5
		mi.mesh = sm
		mi.material_override = l[2]
		mi.position = l[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bread.add_child(mi)


## A small crankbait: a perch-coloured body, diving lip, eye and a treble
## hook underneath. It hangs nose up from the line (the tie is at the eye).
func _build_lure(steel: Material) -> void:
	_lure = Node3D.new()
	_lure.name = "Lure"
	_model.add_child(_lure)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.92, 0.72, 0.18)
	body_mat.metallic = 0.35
	body_mat.roughness = 0.3
	body_mat.rim_enabled = true
	body_mat.rim = 0.5
	var back_mat := StandardMaterial3D.new()
	back_mat.albedo_color = Color(0.18, 0.42, 0.22)
	back_mat.roughness = 0.4
	var lip_mat := StandardMaterial3D.new()
	lip_mat.albedo_color = Color(0.85, 0.9, 0.95, 0.6)
	lip_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lip_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.05, 0.05, 0.05)
	# Body: nose at the top (y = 0.028, the tie), tail at the bottom.
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.007
	sm.height = 0.05
	sm.radial_segments = 12
	sm.rings = 8
	body.mesh = sm
	body.material_override = body_mat
	body.scale = Vector3(1.0, 1.0, 0.8)
	body.position = Vector3(0, 0.0, 0)
	_lure.add_child(body)
	var back := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.0045
	bm.height = 0.04
	bm.radial_segments = 8
	bm.rings = 6
	back.mesh = bm
	back.material_override = back_mat
	back.position = Vector3(0, 0.001, -0.0035)
	_lure.add_child(back)
	var lip := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.011, 0.012)
	lip.mesh = quad
	lip.material_override = lip_mat
	lip.position = Vector3(0, 0.029, 0.004)
	lip.rotation = Vector3(-0.9, 0, 0)
	_lure.add_child(lip)
	for x in [-0.0045, 0.0045]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.0016
		em.height = 0.0032
		em.radial_segments = 6
		em.rings = 3
		eye.mesh = em
		eye.material_override = eye_mat
		eye.position = Vector3(x, 0.017, 0.002)
		_lure.add_child(eye)
	# Treble hook hanging from the belly.
	for k in 3:
		var a: float = TAU * float(k) / 3.0
		var out := Vector3(cos(a), 0.0, sin(a))
		var pts: Array = [Vector3(0, -0.006, 0.004), Vector3(0, -0.014, 0.004) + out * 0.001,
				Vector3(0, -0.018, 0.004) + out * 0.004, Vector3(0, -0.014, 0.004) + out * 0.006]
		_add_tube(_lure, pts, 0.0006, steel)
	for m in _lure.get_children():
		if m is GeometryInstance3D:
			(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_tube(parent: Node3D, points: Array, radius: float, material: Material, taper: bool = false) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 6
	var n: int = points.size()
	for i in n:
		var a: Vector3 = points[maxi(i - 1, 0)]
		var b: Vector3 = points[mini(i + 1, n - 1)]
		var dir: Vector3 = (b - a).normalized()
		var ref := Vector3.FORWARD if absf(dir.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
		var u := dir.cross(ref).normalized()
		var v := dir.cross(u).normalized()
		var t: float = float(i) / float(n - 1)
		var r: float = radius * (sin(PI * clampf(t, 0.08, 0.92)) if taper else 1.0)
		for j in segs + 1:
			var ang: float = TAU * float(j) / segs
			var normal := u * cos(ang) + v * sin(ang)
			st.set_normal(normal)
			st.add_vertex(points[i] + normal * r)
	for i in n - 1:
		for j in segs:
			var i0: int = i * (segs + 1) + j
			var i1: int = i0 + segs + 1
			for idx in [i0, i0 + 1, i1, i0 + 1, i1 + 1, i1]:
				st.add_index(idx)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
