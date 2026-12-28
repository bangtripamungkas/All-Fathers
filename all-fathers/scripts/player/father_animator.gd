class_name FatherAnimator
extends Node
## Procedural animation for Pak Bambang (1.2), driven straight on the MPFB
## "game_engine" skeleton of assets/models/father/pak_bambang.glb (built by
## tools/character_builder/blender/build_pak_bambang.py).
##
## Body layer: idle (breathing, weight shift, looking around), walk / run
## (blended by the body's speed), and activity poses: sit, eat, fish, use
## (household chores). Activity changes crossfade over `blend_time`.
## Face layer: expressions (netral, senang, tertawa, kaget, bingung, lelah),
## blinking and chewing. The expression follows FatherNeeds unless one is
## forced with play_expression().
##
## Pose values are Euler angles (radians) per pose bone, in the character's
## axes (Y up, facing +Z), written for the LEFT side; the right side is
## mirrored (y and z negated). For a hanging limb a negative x swings it
## forward; for the spine, positive x leans forward. BONE_MAP turns pose bones
## into rig bones, compensating for the rig's rest orientations.
## The face uses the model's blend shapes (smile, laugh, surprised, confused,
## tired, blink, jaw_open) on every mesh that has them.

signal activity_changed(activity: StringName)

## The character whose velocity drives walking (defaults to the parent).
@export var body: CharacterBody3D
@export var skeleton: Skeleton3D
## Seconds an activity change takes to blend.
@export var blend_time: float = 0.3
## Speed (m/s) where the walk fully turns into a run.
@export var run_speed_full: float = 3.8
## Follow FatherNeeds and DailyGoals for the face.
@export var auto_expression: bool = true

## Blend-shape weights per expression.
const EXPRESSIONS := {
	&"netral": {},
	&"senang": {&"smile": 0.85},
	&"tertawa": {&"laugh": 1.0},
	&"kaget": {&"surprised": 1.0},
	&"bingung": {&"confused": 1.0},
	&"lelah": {&"tired": 1.0},
}
const FACE_SHAPES := [&"smile", &"laugh", &"surprised", &"confused", &"tired"]

const SIDE_BONES := ["shoulder", "upper_arm", "forearm", "hand", "thigh", "shin", "foot"]
const CENTER_BONES := ["hips", "spine", "chest", "neck", "head"]
## Pose bone -> [[rig bone, share of the rotation], ...] ("_l"/"_r" added for side bones).
const BONE_MAP := {
	"hips": [["pelvis", 1.0]],
	"spine": [["spine_01", 1.0]],
	"chest": [["spine_02", 0.5], ["spine_03", 0.5]],
	"neck": [["neck_01", 1.0]],
	"head": [["head", 1.0]],
	"shoulder": [["clavicle", 1.0]],
	"upper_arm": [["upperarm", 1.0]],
	"forearm": [["lowerarm", 1.0]],
	"hand": [["hand", 1.0]],
	"thigh": [["thigh", 1.0]],
	"shin": [["calf", 1.0]],
	"foot": [["foot", 1.0]],
}
const HIPS_BONE := "pelvis"
const HEAD_BONE := "head"
## Metres from the head bone's origin up to the middle of the head.
const HEAD_CENTER_UP := 0.09
const FINGERS := ["index", "middle", "ring", "pinky"]

## Current activity: &"" (free walking), &"sit", &"eat", &"fish" or &"use".
var activity: StringName = &""
## Current face expression (one of EXPRESSIONS).
var expression: StringName = &"netral"

var _time: float = 0.0
var _phase: float = 0.0
var _speed: float = 0.0
var _from_pose: Dictionary = {}
var _last_pose: Dictionary = {}
var _fade: float = 1.0
var _bone: Dictionary = {}
var _hips_rest: Vector3 = Vector3.ZERO
## Rig bone index -> [parent rest (model axes), bone rest (model axes)] rotations.
var _rest: Dictionary = {}
## Model axes -> skeleton axes, and the skeleton's scale.
var _to_skel: Quaternion = Quaternion.IDENTITY
var _skel_scale: float = 1.0
## [MeshInstance3D, {shape name: index}] for every mesh with blend shapes.
var _shape_meshes: Array = []
var _face: Dictionary = {}
var _forced_expression: StringName = &""
var _forced_time: float = 0.0
var _blink_timer: float = 2.0
var _blink: float = 0.0
var _goals_done: int = 0
var _props: Dictionary = {}


func _ready() -> void:
	if body == null:
		body = get_parent() as CharacterBody3D
	if skeleton == null and body != null:
		var found := body.find_children("*", "Skeleton3D", true, false)
		if not found.is_empty():
			skeleton = found[0] as Skeleton3D
	if skeleton == null:
		push_warning("FatherAnimator: no Skeleton3D found.")
		set_process(false)
		return
	for k in skeleton.get_bone_count():
		_bone[skeleton.get_bone_name(k)] = k
	_setup_rest()
	_hips_rest = skeleton.get_bone_rest(_bone_idx(HIPS_BONE)).origin
	for n in _model_root().find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_blend_shape_count() == 0:
			continue
		var idx := {}
		for k in mi.mesh.get_blend_shape_count():
			idx[mi.mesh.get_blend_shape_name(k)] = k
		_shape_meshes.append([mi, idx])
	for shape in FACE_SHAPES:
		_face[shape] = 0.0
	for prop in ["Spoon", "Rod", "Hat"]:
		var p := skeleton.find_child(prop, true, false) as Node3D
		if p != null:
			_props[prop] = p
	_goals_done = DailyGoals.count_done()
	_blink_timer = randf_range(1.5, 4.0)
	_last_pose = _idle_pose(0.0)
	_apply_props()


## Starts (or ends, with &"") an activity pose: sit, eat, fish, use.
func set_activity(new_activity: StringName) -> void:
	if new_activity == activity:
		return
	activity = new_activity
	_from_pose = _last_pose.duplicate()
	_fade = 0.0
	_apply_props()
	activity_changed.emit(activity)


## Shows an expression for `duration` seconds (0 = until cleared with &"").
func play_expression(expr: StringName, duration: float = 2.0) -> void:
	if expr != &"" and not EXPRESSIONS.has(expr):
		return
	_forced_expression = expr
	_forced_time = duration if duration > 0.0 else INF


## World position of the middle of the head (for the portrait camera etc.).
## The rig's head bone starts at the skull base; its +Y runs up the head.
func get_head_position() -> Vector3:
	if skeleton == null:
		return Vector3.ZERO
	var pose := skeleton.get_bone_global_pose(_bone_idx(HEAD_BONE))
	return skeleton.global_transform * (pose.origin + pose.basis.y.normalized() * HEAD_CENTER_UP)


func _process(delta: float) -> void:
	_time += delta
	if body != null:
		var v := body.velocity
		_speed = Vector2(v.x, v.z).length()
	var run := _ss(2.6, run_speed_full, _speed)
	var cycle_len: float = lerpf(lerpf(0.9, 1.55, clampf(_speed / 2.2, 0.0, 1.0)), 2.6, run)
	_phase = fmod(_phase + _speed / cycle_len * TAU * delta, TAU)

	var target: Dictionary
	match activity:
		&"sit":
			target = _sit_pose(_time)
		&"eat":
			target = _eat_pose(_time)
		&"fish":
			target = _fish_pose(_time)
		&"use":
			target = _use_pose(_time)
		_:
			var move := _ss(0.05, 0.8, _speed)
			target = _idle_pose(_time)
			if move > 0.0:
				target = _blend(target, _gait_pose(_phase, run), move)
	if _fade < 1.0:
		_fade = minf(1.0, _fade + delta / maxf(0.01, blend_time))
		var f := _fade * _fade * (3.0 - 2.0 * _fade)
		target = _blend(_from_pose, target, f)
	_last_pose = target
	_apply_body(target)
	_update_face(delta)


# ----------------------------------------------------------------------------- body poses
func _idle_pose(t: float) -> Dictionary:
	var breathe := sin(t * TAU * 0.22)
	var shift := sin(t * TAU * 0.06)
	var p := {}
	p["hips_pos"] = Vector3(0.008 * shift, -0.003 + 0.0015 * breathe, 0.0)
	p["hips"] = Vector3(0.0, 0.03 * sin(t * 0.21), 0.02 * shift)
	p["spine"] = Vector3(0.01, 0.0, -0.014 * shift)
	p["chest"] = Vector3(0.015 * breathe, 0.0, -0.006 * shift)
	p["head"] = Vector3(0.03 * sin(t * 0.23), 0.14 * sin(t * 0.31) * sin(t * 0.13 + 1.0), 0.0)
	p["upper_arm_l"] = Vector3(0.03, 0.0, 0.07 + 0.008 * breathe)
	p["upper_arm_r"] = Vector3(0.03, 0.0, -(0.07 + 0.008 * breathe))
	p["forearm_l"] = Vector3(-0.16, 0.0, 0.0)
	p["forearm_r"] = Vector3(-0.16, 0.0, 0.0)
	p["hand_l"] = Vector3(-0.05, 0.0, -0.05)
	p["hand_r"] = Vector3(-0.05, 0.0, 0.05)
	p["thigh_l"] = Vector3(0.0, 0.0, -0.02 * shift)
	p["thigh_r"] = Vector3(0.0, 0.0, -0.02 * shift)
	p["shin_l"] = Vector3(0.03 + 0.03 * maxf(0.0, -shift), 0.0, 0.0)
	p["shin_r"] = Vector3(0.03 + 0.03 * maxf(0.0, shift), 0.0, 0.0)
	return p


## Walk (run = 0) to run (run = 1) at gait phase ph.
func _gait_pose(ph: float, run: float) -> Dictionary:
	var thigh_amp: float = lerpf(0.36, 0.68, run)
	var knee_amp: float = lerpf(0.62, 1.05, run)
	var arm_amp: float = lerpf(0.28, 0.55, run)
	var elbow: float = lerpf(0.22, 1.3, run)
	var bob: float = lerpf(0.02, 0.045, run)
	var lean: float = lerpf(0.04, 0.17, run)
	var p := {}
	p["hips_pos"] = Vector3(0.0, bob * cos(2.0 * ph) - bob * 0.5 - 0.03 * run, 0.0)
	p["hips"] = Vector3(0.0, 0.07 * sin(ph), 0.02 * cos(2.0 * ph))
	p["spine"] = Vector3(lean * 0.5, -0.04 * sin(ph), 0.0)
	p["chest"] = Vector3(lean * 0.5, -0.07 * sin(ph), 0.0)
	p["head"] = Vector3(-lean * 0.7, 0.0, 0.0)
	for side in [1.0, -1.0]:
		var sfx := "_l" if side > 0.0 else "_r"
		var q: float = ph if side > 0.0 else ph + PI
		var thigh: float = -thigh_amp * sin(q) - 0.06 * run
		var knee: float = 0.06 + knee_amp * pow(maxf(0.0, cos(q - 0.3)), 1.5)
		p["thigh" + sfx] = Vector3(thigh, 0.0, 0.0)
		p["shin" + sfx] = Vector3(knee, 0.0, 0.0)
		p["foot" + sfx] = Vector3(-(thigh + knee) * 0.85 - 0.12 * maxf(0.0, cos(q)), 0.0, 0.0)
		p["upper_arm" + sfx] = Vector3(arm_amp * sin(q), 0.0, side * 0.09)
		p["forearm" + sfx] = Vector3(-(elbow + 0.25 * maxf(0.0, -sin(q))), 0.0, 0.0)
		p["hand" + sfx] = Vector3(-0.05, 0.0, -side * 0.05)
	return p


func _sit_pose(t: float) -> Dictionary:
	var breathe := sin(t * TAU * 0.2)
	var p := _sit_base()
	p["chest"] = Vector3(0.02 + 0.015 * breathe, 0.0, 0.0)
	p["head"] = Vector3(0.04 + 0.03 * sin(t * 0.27), 0.18 * sin(t * 0.19) * sin(t * 0.11 + 2.0), 0.0)
	_set_pair(p, "upper_arm", Vector3(-0.35, 0.0, 0.12))
	_set_pair(p, "forearm", Vector3(-0.85, 0.0, 0.0))
	_set_pair(p, "hand", Vector3(0.12, 0.0, 0.0))
	return p


func _sit_base() -> Dictionary:
	var p := {}
	p["hips_pos"] = Vector3(0.0, -0.4, 0.0)
	p["spine"] = Vector3(-0.04, 0.0, 0.0)
	_set_pair(p, "thigh", Vector3(-1.5, 0.0, 0.05))
	_set_pair(p, "shin", Vector3(1.5, 0.0, 0.0))
	_set_pair(p, "foot", Vector3(0.0, 0.0, 0.0))
	return p


func _eat_pose(t: float) -> Dictionary:
	var p := _sit_base()
	p["spine"] = Vector3(0.06, 0.0, 0.0)
	p["chest"] = Vector3(0.05, 0.0, 0.0)
	# Left forearm resting on the table edge.
	p["upper_arm_l"] = Vector3(-0.75, 0.0, 0.1)
	p["forearm_l"] = Vector3(-0.78, -0.35, 0.0)
	p["hand_l"] = Vector3(0.0, 0.0, 0.0)
	# Right hand: scoop at the plate, up to the mouth, down again.
	var period := 3.4
	var k: float = fmod(t, period) / period
	var up: float
	if k < 0.35:
		up = 0.0
	elif k < 0.55:
		up = _ss(0.35, 0.55, k)
	elif k < 0.68:
		up = 1.0
	elif k < 0.88:
		up = 1.0 - _ss(0.68, 0.88, k)
	else:
		up = 0.0
	var scoop := sin(k * TAU * 3.0) * (1.0 - up) * 0.08
	var arm_down := Vector3(-0.72 + scoop, 0.0, 0.12)
	var arm_up := Vector3(-0.86, -0.75, 0.05)
	var fore_down := Vector3(-0.8, -0.3, 0.0)
	var fore_up := Vector3(-1.62, 0.0, 0.0)
	p["upper_arm_r"] = _mirror(arm_down.lerp(arm_up, up))
	p["forearm_r"] = _mirror(fore_down.lerp(fore_up, up))
	p["hand_r"] = _mirror(Vector3(0.2, 0.0, 0.0).lerp(Vector3(-0.35, 0.0, 0.0), up))
	p["head"] = Vector3(0.1 + 0.04 * up, -0.05 * up, 0.0)
	return p


func _fish_pose(t: float) -> Dictionary:
	var breathe := sin(t * TAU * 0.2)
	var twitch := sin(t * 1.7) * 0.03 + sin(t * 4.3) * 0.01
	var p := {}
	p["hips_pos"] = Vector3(0.012, -0.012, 0.0)
	p["hips"] = Vector3(0.0, 0.05, 0.03)
	p["spine"] = Vector3(0.05, 0.0, -0.02)
	p["chest"] = Vector3(0.03 + 0.01 * breathe, -0.05, 0.0)
	p["head"] = Vector3(-0.05, 0.05, 0.0)
	p["thigh_l"] = Vector3(-0.06, 0.0, 0.03)
	p["thigh_r"] = Vector3(0.05, 0.0, -0.04)
	p["shin_l"] = Vector3(0.12, 0.0, 0.0)
	p["shin_r"] = Vector3(0.04, 0.0, 0.0)
	p["foot_l"] = Vector3(-0.06, 0.0, 0.0)
	# Right hand grips the rod, left hand on the reel.
	p["upper_arm_r"] = _mirror(Vector3(-0.55 + twitch, 0.0, 0.12))
	p["forearm_r"] = _mirror(Vector3(-0.95, -0.2, 0.0))
	p["hand_r"] = _mirror(Vector3(-0.1 + twitch * 2.0, 0.0, 0.0))
	p["upper_arm_l"] = Vector3(-0.62, 0.0, -0.12)
	p["forearm_l"] = Vector3(-1.05, -0.55, 0.0)
	p["hand_l"] = Vector3(0.0, 0.0, 0.0)
	return p


func _use_pose(t: float) -> Dictionary:
	var p := _idle_pose(t)
	p["spine"] = Vector3(0.12, 0.0, 0.0)
	p["chest"] = Vector3(0.08, 0.0, 0.0)
	p["head"] = Vector3(0.18, 0.0, 0.0)
	var a := sin(t * 5.0)
	p["upper_arm_l"] = Vector3(-0.45 + 0.08 * a, 0.0, 0.05)
	p["upper_arm_r"] = _mirror(Vector3(-0.45 - 0.08 * a, 0.0, 0.05))
	p["forearm_l"] = Vector3(-0.95 + 0.12 * a, -0.2, 0.0)
	p["forearm_r"] = _mirror(Vector3(-0.95 - 0.12 * a, -0.2, 0.0))
	return p


func _set_pair(p: Dictionary, bone: String, left: Vector3) -> void:
	p[bone + "_l"] = left
	p[bone + "_r"] = _mirror(left)


static func _mirror(v: Vector3) -> Vector3:
	return Vector3(v.x, -v.y, -v.z)


func _blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for k in a.keys():
		out[k] = a[k]
	for k in b.keys():
		var va: Vector3 = out.get(k, Vector3.ZERO)
		out[k] = va.lerp(b[k], t)
	for k in a.keys():
		if not b.has(k):
			out[k] = (a[k] as Vector3).lerp(Vector3.ZERO, t)
	return out


func _apply_body(p: Dictionary) -> void:
	for bone in CENTER_BONES:
		_rot(bone, "", p.get(bone, Vector3.ZERO))
	for bone in SIDE_BONES:
		_rot(bone, "_l", p.get(bone + "_l", Vector3.ZERO))
		_rot(bone, "_r", p.get(bone + "_r", Vector3.ZERO))
	# A relaxed hand: fingers a little curled (more when holding something).
	var grip := 0.0
	if activity == &"eat" or activity == &"fish":
		grip = 0.7
	for sfx in ["_l", "_r"]:
		var curl := 0.18 + grip * (0.9 if sfx == "_r" or activity == &"fish" else 0.2)
		for f in FINGERS:
			for seg in ["_01", "_02", "_03"]:
				_curl(f + seg + sfx, curl)
	var hips := _bone_idx(HIPS_BONE)
	if hips >= 0:
		var offset: Vector3 = p.get("hips_pos", Vector3.ZERO)
		var parent_rest: Quaternion = (_rest[hips] as Array)[0]
		var local := (_to_skel * parent_rest).inverse() * offset / _skel_scale
		skeleton.set_bone_pose_position(hips, _hips_rest + local)


## Rotates the rig bones mapped to pose bone `bone` (+ side suffix) by `euler` (model axes).
func _rot(bone: String, sfx: String, euler: Vector3) -> void:
	for entry in BONE_MAP.get(bone, []):
		var share: float = entry[1]
		var k := _bone_idx(str(entry[0]) + sfx)
		if k < 0:
			continue
		var rest: Array = _rest[k]
		var r := Quaternion.from_euler(euler * share)
		skeleton.set_bone_pose_rotation(k, (rest[0] as Quaternion).inverse() * r * (rest[1] as Quaternion))


## Finger curl: bends the bone about its own rest x axis (the knuckle axis).
func _curl(bone: String, curl: float) -> void:
	var k := _bone_idx(bone)
	if k < 0:
		return
	var rest_rot := skeleton.get_bone_rest(k).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(k, rest_rot * Quaternion(Vector3.RIGHT, curl))


## Rest orientations in model axes, for the pose-table -> rig conversion.
func _setup_rest() -> void:
	var root := _model_root()
	var rel := root.global_transform.affine_inverse() * skeleton.global_transform
	_to_skel = rel.basis.get_rotation_quaternion()
	_skel_scale = rel.basis.get_scale().x
	var global_rest := {}
	for k in skeleton.get_bone_count():
		var g := skeleton.get_bone_rest(k).basis.get_rotation_quaternion()
		var parent := skeleton.get_bone_parent(k)
		if parent >= 0:
			g = (global_rest[parent] as Quaternion) * g
		global_rest[k] = g
	for k in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(k)
		var pg: Quaternion = global_rest[parent] if parent >= 0 else Quaternion.IDENTITY
		_rest[k] = [_to_skel * pg, _to_skel * (global_rest[k] as Quaternion)]


## The imported model's root (the skeleton's ancestor right under the body's "Visual").
func _model_root() -> Node3D:
	var n: Node = skeleton
	while n.get_parent() != null and n.get_parent() != body and str(n.get_parent().name) != "Visual":
		n = n.get_parent()
	return n as Node3D


func _bone_idx(bone: String) -> int:
	return int(_bone.get(bone, -1))


func _apply_props() -> void:
	_show_prop("Spoon", activity == &"eat")
	_show_prop("Rod", activity == &"fish")
	_show_prop("Hat", activity == &"fish")


func _show_prop(prop: String, on: bool) -> void:
	var n: Node3D = _props.get(prop)
	if n != null:
		n.visible = on


# ----------------------------------------------------------------------------- face
func _pick_expression() -> StringName:
	if _forced_expression != &"":
		return _forced_expression
	if not auto_expression:
		return &"netral"
	if activity == &"eat":
		return &"senang"
	if FatherNeeds.get_value(&"energy") < 0.25:
		return &"lelah"
	if FatherNeeds.get_value(&"hunger") < 0.2 or FatherNeeds.get_value(&"mood") < 0.3:
		return &"bingung"
	if FatherNeeds.get_value(&"mood") > 0.7:
		return &"senang"
	return &"netral"


func _update_face(delta: float) -> void:
	if _forced_time < INF and _forced_expression != &"":
		_forced_time -= delta
		if _forced_time <= 0.0:
			_forced_expression = &""
	if auto_expression:
		var done := DailyGoals.count_done()
		if done > _goals_done:
			play_expression(&"tertawa", 1.8)
		_goals_done = done
	expression = _pick_expression()
	var target: Dictionary = EXPRESSIONS[expression]
	var k := 1.0 - exp(-delta * 10.0)
	for shape in FACE_SHAPES:
		_face[shape] = lerpf(float(_face[shape]), float(target.get(shape, 0.0)), k)

	# Blink.
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink = 1.0
		_blink_timer = randf_range(2.2, 5.0)
	_blink = maxf(0.0, _blink - delta / 0.14)
	var blink_amount := sin(_blink * PI)

	var jaw := 0.0
	if activity == &"eat":
		var k2: float = fmod(_time, 3.4) / 3.4
		if k2 > 0.66:
			jaw = 0.3 * absf(sin(_time * 11.0))

	var weights := _face.duplicate()
	weights[&"blink"] = blink_amount
	weights[&"jaw_open"] = jaw
	for entry in _shape_meshes:
		var mi: MeshInstance3D = entry[0]
		var idx: Dictionary = entry[1]
		for shape in weights.keys():
			if idx.has(shape):
				mi.set_blend_shape_value(int(idx[shape]), float(weights[shape]))


static func _ss(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
