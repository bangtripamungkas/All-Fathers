@tool
class_name FatherBuilder
extends RefCounted
## Builds Pak Bambang, the main character (1.2), from code: a Skeleton3D, one
## skinned body mesh and a few props, saved as res://scenes/characters/father_model.tscn.
##
## Look (from the character concept sheet): 34 years old, short black hair with
## a side part, square black glasses, mustache + goatee, white "I <heart> Istri"
## T-shirt worn over a purple plaid sarung, black flip-flops.
##
## How to use: run tools/rebuild_father.gd (File > Run). The cloth textures come
## from tools/character_builder/make_father_textures.py (Python + Pillow).
## Materials in res://assets/materials/father/ are kept unless overwrite is true,
## so colours can be tuned in the editor.
##
## Conventions: model space, metres, the character faces +Z, his left is +X.
## Bone rests are pure translations, so a bone rotation is about the parent's axes:
## for a limb that hangs down, rotation.x < 0 swings it forward.

const MODEL_DIR := "res://assets/models/father/"
const MAT_DIR := "res://assets/materials/father/"
const TEX_DIR := "res://assets/textures/father/"
const SCENE_PATH := "res://scenes/characters/father_model.tscn"

# Head: centre and radii of the base ellipsoid (the shape function adds the rest).
const HEAD_C := Vector3(0.0, 1.615, 0.014)
const HR := Vector3(0.0815, 0.1145, 0.104)
## Mouth line height and half width, in head direction space (d.y, d.x).
const MOUTH_Y := -0.432
const MOUTH_W := 0.30
const EYE_R := 0.0118

# Left-side joints (mirrored for the right).
const CLAV := Vector3(0.05, 1.43, -0.012)
const SH := Vector3(0.172, 1.39, -0.012)
const EL := Vector3(0.214, 1.115, -0.025)
const WR := Vector3(0.228, 0.868, -0.005)
const KN := Vector3(0.232, 0.785, 0.004)
const HIP := Vector3(0.095, 0.93, 0.0)
const KNEE := Vector3(0.1, 0.5, 0.0)
const ANKLE := Vector3(0.1, 0.085, -0.012)

# Torso (shirt) rings: y, half width, front depth, back depth, z centre, superellipse exponent.
const TORSO := [
	[0.875, 0.176, 0.13, 0.116, 0.0, 2.3],
	[0.95, 0.170, 0.132, 0.113, 0.0, 2.3],
	[1.05, 0.162, 0.134, 0.110, 0.0, 2.4],
	[1.15, 0.158, 0.126, 0.108, 0.0, 2.5],
	[1.25, 0.168, 0.12, 0.112, 0.0, 2.6],
	[1.33, 0.184, 0.112, 0.112, -0.005, 2.8],
	[1.39, 0.194, 0.1, 0.105, -0.01, 3.0],
	[1.43, 0.170, 0.082, 0.09, -0.012, 2.6],
	[1.455, 0.115, 0.064, 0.072, -0.012, 2.2],
	[1.47, 0.066, 0.056, 0.06, -0.012, 2.0],
]
# Sarung rings (same layout). The top hides under the shirt.
const SARUNG := [
	[0.12, 0.192, 0.148, 0.138, 0.0, 2.2],
	[0.2, 0.19, 0.146, 0.136, 0.0, 2.2],
	[0.4, 0.186, 0.142, 0.132, 0.0, 2.2],
	[0.62, 0.181, 0.137, 0.128, 0.0, 2.3],
	[0.8, 0.177, 0.13, 0.126, 0.0, 2.3],
	[0.92, 0.166, 0.118, 0.106, 0.0, 2.3],
	[0.99, 0.158, 0.112, 0.098, 0.0, 2.3],
]
## Size of one tartan repeat on the sarung, metres.
const PLAID_TILE := 0.21

const SURFACES := ["skin", "shirt", "print", "sarung", "hair", "beard", "eye", "iris", "lips",
	"mouth", "teeth", "frame", "lens", "sandal"]


class Surf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	var i := PackedInt32Array()


var _overwrite := false
var _surfaces := {}
var _bone_names: Array[String] = []
var _bone_parent: Array[int] = []
var _bone_pos: Array[Vector3] = []
var _bone_index := {}
var _anchor := {}


static func build(overwrite_materials: bool = false) -> void:
	var b := FatherBuilder.new()
	b._overwrite = overwrite_materials
	b._build()


# =========================================================================== main
func _build() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MODEL_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MAT_DIR))
	_compute_anchors()
	_define_bones()

	_build_head()
	_build_face()
	_build_glasses()
	_build_neck_and_torso()
	_build_print()
	for s in [1.0, -1.0]:
		_build_arm(s)
		_build_hand(s)
		_build_leg(s)
		_build_foot_and_sandal(s)
	_build_sarung()
	var body := _commit(true)
	body.custom_aabb = AABB(Vector3(-1.0, -0.3, -1.0), Vector3(2.0, 2.4, 2.0))
	ResourceSaver.save(body, MODEL_DIR + "father_body.res")

	var skin := Skin.new()
	for k in _bone_names.size():
		skin.add_named_bind(_bone_names[k], Transform3D(Basis(), -_bone_pos[k]))
	ResourceSaver.save(skin, MODEL_DIR + "father_skin.tres")

	_build_spoon()
	ResourceSaver.save(_commit(false), MODEL_DIR + "prop_spoon.res")
	_build_rod()
	ResourceSaver.save(_commit(false), MODEL_DIR + "prop_rod.res")
	_build_hat()
	ResourceSaver.save(_commit(false), MODEL_DIR + "prop_hat.res")

	_save_scene()
	print("FatherBuilder: wrote ", SCENE_PATH)


func _save_scene() -> void:
	var root := Node3D.new()
	root.name = "FatherModel"
	var skel := Skeleton3D.new()
	skel.name = "Skeleton"
	root.add_child(skel)
	skel.owner = root
	for k in _bone_names.size():
		skel.add_bone(_bone_names[k])
	for k in _bone_names.size():
		var parent: int = _bone_parent[k]
		skel.set_bone_parent(k, parent)
		var local: Vector3 = _bone_pos[k] - (_bone_pos[parent] if parent >= 0 else Vector3.ZERO)
		skel.set_bone_rest(k, Transform3D(Basis(), local))
	skel.reset_bone_poses()

	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = load(MODEL_DIR + "father_body.res")
	mi.skin = load(MODEL_DIR + "father_skin.tres")
	skel.add_child(mi)
	mi.owner = root
	mi.skeleton = NodePath("..")

	var hand := BoneAttachment3D.new()
	hand.name = "HandR"
	hand.bone_name = "hand_r"
	skel.add_child(hand)
	hand.owner = root
	_add_prop(hand, root, "Spoon", "prop_spoon.res")
	_add_prop(hand, root, "Rod", "prop_rod.res")

	var head := BoneAttachment3D.new()
	head.name = "Head"
	head.bone_name = "head"
	skel.add_child(head)
	head.owner = root
	_add_prop(head, root, "Hat", "prop_hat.res")

	var scene := PackedScene.new()
	scene.pack(root)
	ResourceSaver.save(scene, SCENE_PATH)
	root.free()


func _add_prop(parent: Node3D, root: Node, prop_name: String, file: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = prop_name
	mi.mesh = load(MODEL_DIR + file)
	mi.visible = false
	parent.add_child(mi)
	mi.owner = root


# =========================================================================== bones
func _compute_anchors() -> void:
	for s in [1.0, -1.0]:
		var sfx := _sfx(s)
		var ed := _eye_dir(s)
		var surf := _head_point(ed, false)
		var n := _head_normal(ed, false)
		_anchor["eye" + sfx] = surf - n * 0.0094
		_anchor["brow" + sfx] = _head_point(_face_dir(s * 0.36, 0.31))
		_anchor["mouth" + sfx] = _head_point(_face_dir(s * MOUTH_W, MOUTH_Y))


func _define_bones() -> void:
	_add_bone("root", "", Vector3.ZERO)
	_add_bone("hips", "root", Vector3(0, 0.95, 0))
	_add_bone("spine", "hips", Vector3(0, 1.06, 0))
	_add_bone("chest", "spine", Vector3(0, 1.24, -0.005))
	_add_bone("neck", "chest", Vector3(0, 1.45, -0.012))
	_add_bone("head", "neck", Vector3(0, 1.56, 0.0))
	_add_bone("jaw", "head", Vector3(0, HEAD_C.y - 0.014, 0.0))
	for s in [1.0, -1.0]:
		var sfx := _sfx(s)
		_add_bone("brow" + sfx, "head", _anchor["brow" + sfx])
		_add_bone("lid" + sfx, "head", _anchor["eye" + sfx])
		_add_bone("mouth" + sfx, "head", _anchor["mouth" + sfx])
	for s in [1.0, -1.0]:
		var sfx := _sfx(s)
		_add_bone("shoulder" + sfx, "chest", _m(CLAV, s))
		_add_bone("upper_arm" + sfx, "shoulder" + sfx, _m(SH, s))
		_add_bone("forearm" + sfx, "upper_arm" + sfx, _m(EL, s))
		_add_bone("hand" + sfx, "forearm" + sfx, _m(WR, s))
	for s in [1.0, -1.0]:
		var sfx := _sfx(s)
		_add_bone("thigh" + sfx, "hips", _m(HIP, s))
		_add_bone("shin" + sfx, "thigh" + sfx, _m(KNEE, s))
		_add_bone("foot" + sfx, "shin" + sfx, _m(ANKLE, s))


func _add_bone(bone_name: String, parent: String, pos: Vector3) -> void:
	_bone_index[bone_name] = _bone_names.size()
	_bone_names.append(bone_name)
	_bone_parent.append(int(_bone_index[parent]) if parent != "" else -1)
	_bone_pos.append(pos)


# =========================================================================== head shape
func _eye_dir(s: float) -> Vector3:
	return _face_dir(s * 0.36, 0.11)


## A head direction from face coordinates (u = d.x, v = d.y), on the front.
static func _face_dir(u: float, v: float) -> Vector3:
	return Vector3(u, v, sqrt(maxf(0.02, 1.0 - u * u - v * v))).normalized()


## The skin surface in direction d (unit vector from HEAD_C).
func _head_point(d: Vector3, dents: bool = true) -> Vector3:
	var p := Vector3(d.x * HR.x, d.y * HR.y, d.z * HR.z)
	var low := _ss(-0.1, -0.9, d.y)
	var front := _ss(-0.2, 0.6, d.z)
	# Narrower jaw and chin, longer chin, back of the skull tucks into the neck.
	p.x *= lerpf(1.0, 0.7, low * (0.55 + 0.45 * front))
	if d.z < 0.0:
		p.z *= lerpf(1.0, 0.72, low)
	else:
		p.z *= lerpf(1.0, 0.95, low)
	p.y *= lerpf(1.0, 1.06, low * front)
	# Crown: a bit narrower and further back.
	var top := _ss(0.3, 1.0, d.y)
	p.x *= lerpf(1.0, 0.93, top)
	p.z -= top * 0.006
	# Flatter face plane, cheekbones.
	p.z -= _ss(0.6, 1.0, d.z) * 0.006
	p.x *= 1.0 + 0.035 * exp(-pow((d.y + 0.02) / 0.22, 2.0)) * _ss(0.1, 0.6, d.z)
	if dents:
		for s in [1.0, -1.0]:
			var e := _eye_dir(s)
			var dx: float = (d.x - e.x) / 0.15
			var dy: float = (d.y - e.y) / 0.085
			p -= d * exp(-(dx * dx + dy * dy)) * _ss(0.4, 0.8, d.z) * 0.011
		# Brow ridge.
		var by: float = (d.y - 0.27) / 0.08
		p += d * exp(-by * by) * _ss(0.6, 0.9, d.z) * exp(-pow(d.x / 0.55, 2.0)) * 0.003
		# Soft chin point.
		var cy: float = (d.y + 0.78) / 0.12
		p += d * exp(-cy * cy - pow(d.x / 0.18, 2.0)) * _ss(0.3, 0.7, d.z) * 0.004
	return HEAD_C + p


func _head_normal(d: Vector3, dents: bool = true) -> Vector3:
	var helper := Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT
	var t1 := d.cross(helper).normalized()
	var t2 := d.cross(t1).normalized()
	var e := 0.01
	var a := _head_point((d + t1 * e).normalized(), dents) - _head_point((d - t1 * e).normalized(), dents)
	var b := _head_point((d + t2 * e).normalized(), dents) - _head_point((d - t2 * e).normalized(), dents)
	var n := a.cross(b).normalized()
	if n.dot(_head_point(d, dents) - HEAD_C) < 0.0:
		n = -n
	return n


func _head_weights(d: Vector3) -> Dictionary:
	var jaw_front := _ss(-0.41, -0.45, d.y) * _ss(0.15, 0.5, d.z)
	var jaw_side := _ss(-0.55, -0.85, d.y) * _ss(-0.35, 0.15, d.z)
	var jaw := maxf(jaw_front, jaw_side)
	var neck := _ss(-0.6, -0.95, d.y) * _ss(0.2, -0.4, d.z) * 0.6
	return {"head": maxf(0.0, 1.0 - jaw - neck), "jaw": jaw, "neck": neck}


# =========================================================================== head
func _build_head() -> void:
	var rows := 60
	var cols := 64
	var P: Array = []
	var N: Array = []
	var W: Array = []
	var UV: Array = []
	for i in rows + 1:
		var lat: float = -PI * 0.5 + PI * float(i) / rows
		var pr := PackedVector3Array()
		var nr := PackedVector3Array()
		var wr: Array = []
		var ur := PackedVector2Array()
		for j in cols + 1:
			var lon: float = TAU * float(j) / cols
			var d := Vector3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon))
			pr.append(_head_point(d))
			nr.append(_head_normal(d))
			wr.append(_head_weights(d))
			ur.append(Vector2(float(j) / cols, float(i) / rows))
		P.append(pr)
		N.append(nr)
		W.append(wr)
		UV.append(ur)
	_grid("skin", P, N, UV, W)
	# Ears.
	for s in [1.0, -1.0]:
		var ed := Vector3(s, 0.02, -0.14).normalized()
		var c := _head_point(ed) + Vector3(s * 0.005, 0.0, 0.0)
		var basis := Basis(Vector3.UP, s * 0.22) * Basis(Vector3.RIGHT, -0.18)
		_ellipsoid("skin", c, Vector3(0.0062, 0.028, 0.0165), basis, 10, 14, {"head": 1.0})
		# Inner bowl hint: a slightly darker inset shell would need its own material;
		# a smaller ellipsoid pushed in keeps the ear from looking like a coin.
		_ellipsoid("skin", c + Vector3(s * 0.003, -0.002, 0.002), Vector3(0.0034, 0.019, 0.0105), basis, 8, 10, {"head": 1.0})
	_build_nose()


func _build_nose() -> void:
	var widths := [0.0072, 0.0078, 0.0084, 0.0094, 0.011, 0.0138, 0.0168, 0.0155, 0.011]
	var fwd := [0.003, 0.0055, 0.0095, 0.0135, 0.0175, 0.0205, 0.0175, 0.012, 0.004]
	var ys := [0.14, 0.07, 0.0, -0.06, -0.12, -0.17, -0.215, -0.245, -0.27]
	var centers: Array[Vector3] = []
	var radii: Array[Vector2] = []
	var wts: Array[Dictionary] = []
	for k in ys.size():
		var base := _head_point(_face_dir(0.0, float(ys[k])), false)
		var f: float = fwd[k]
		var back := 0.006
		centers.append(base + Vector3(0, 0, (f - back) * 0.5))
		radii.append(Vector2((f + back) * 0.5, widths[k]))
		wts.append({"head": 1.0})
	_tube("skin", centers, radii, wts, Vector3(0, 0, 1), 14, true, true, 2.3)


# =========================================================================== face details
func _build_face() -> void:
	# Eyes, irises and the upper lids (lid bones blink / squint).
	for s in [1.0, -1.0]:
		var sfx := _sfx(s)
		var c: Vector3 = _anchor["eye" + sfx]
		var forward := Basis(Vector3.RIGHT, PI * 0.5)  # pole -> +Z
		_sphere_patch("eye", c, Vector3.ONE * EYE_R, forward, -PI * 0.5, PI * 0.5, 0.0, TAU, 10, 14, {"head": 1.0})
		_sphere_patch("iris", c, Vector3.ONE * (EYE_R + 0.0003), forward, PI * 0.5 - 0.62, PI * 0.5, 0.0, TAU, 3, 16, {"head": 1.0})
		_sphere_patch("skin", c, Vector3.ONE * (EYE_R + 0.0011), Basis(), 0.45, PI * 0.5 + 0.9, -1.35, 1.35, 8, 12, {"lid" + sfx: 1.0})
		_sphere_patch("skin", c, Vector3.ONE * (EYE_R + 0.0009), Basis(), -PI * 0.5 - 0.6, -0.42, -1.35, 1.35, 6, 12, {"head": 1.0})

	# Brows (on the brow bones).
	for s in [1.0, -1.0]:
		var sfx := _sfx(s)
		_face_patch("hair", 3, 14, func(u: float, v: float) -> Array:
			var x: float = s * lerpf(0.12, 0.62, u)
			var t: float = u
			var centre_y: float = 0.29 + 0.035 * sin(t * PI * 0.85) - 0.02 * t
			var half_h: float = lerpf(0.028, 0.014, t)
			var y: float = centre_y + lerpf(-half_h, half_h, v)
			var bulge: float = sin(v * PI) * sin(clampf(u * 1.2, 0.0, 1.0) * PI * 0.5 + 0.4)
			return [_face_dir(x, y), 0.0012 + 0.0016 * bulge, {"brow" + sfx: 1.0}, 1.0])

	# Mustache (head + a little corner pull).
	_face_patch("beard", 5, 22, func(u: float, v: float) -> Array:
		var x: float = lerpf(-0.31, 0.31, u)
		var a: float = absf(x) / 0.31
		var y_top: float = -0.31 - 0.02 * a * a
		var y_bot: float = -0.405 - 0.028 * pow(a, 3.0)
		var y: float = lerpf(y_top + 0.03 * pow(a, 4.0), y_bot, v)
		var thick: float = 0.0008 + 0.0017 * sin(v * PI) * (1.0 - 0.5 * a)
		var wc: float = _ss(0.12, 0.34, absf(x)) * 0.5
		return [_face_dir(x, y), thick, _corner_weights(x, wc, "head"), 1.0])

	# Goatee (on the jaw): a soul patch under the lip widening into the chin.
	_face_patch("beard", 8, 18, func(u: float, v: float) -> Array:
		var y: float = lerpf(-0.53, -0.74, v)
		var hw: float = _piecewise(v, [[0.0, 0.1], [0.45, 0.22], [1.0, 0.18]])
		var x: float = lerpf(-hw, hw, u)
		var edge: float = sqrt(sin(u * PI)) * sqrt(sin(clampf(v, 0.04, 0.96) * PI))
		return [_face_dir(x, y), 0.0008 + 0.0016 * edge, {"jaw": 1.0}, 1.0])

	# Lower lip (jaw), the closed mouth line, and the mouth interior / teeth,
	# which have no height at rest and open with the jaw.
	_face_patch("lips", 3, 16, func(u: float, v: float) -> Array:
		var x: float = lerpf(-0.27, 0.27, u)
		var a: float = absf(x) / 0.27
		var y: float = lerpf(MOUTH_Y - 0.008, MOUTH_Y - 0.06 * (1.0 - 0.6 * a * a), v)
		return [_face_dir(x, y), 0.0012 + 0.0012 * sin(v * PI), _corner_weights(x, _ss(0.1, 0.27, absf(x)), "jaw"), 1.0])
	_face_patch("mouth", 1, 20, func(u: float, v: float) -> Array:
		var x: float = lerpf(-MOUTH_W, MOUTH_W, u)
		var a: float = absf(x) / MOUTH_W
		var half: float = 0.006 * (1.0 - a * a)
		var y: float = MOUTH_Y + lerpf(half, -half, v)
		return [_face_dir(x, y), 0.0016, _corner_weights(x, _ss(0.1, MOUTH_W, absf(x)), "head"), 1.0])
	_face_patch("mouth", 1, 18, func(u: float, v: float) -> Array:
		var x: float = lerpf(-0.27, 0.27, u)
		var lower: String = "jaw" if v > 0.5 else "head"
		return [_face_dir(x, MOUTH_Y - 0.004), 0.0009, _corner_weights(x, _ss(0.1, 0.27, absf(x)), lower), 1.0])
	_face_patch("teeth", 1, 14, func(u: float, v: float) -> Array:
		var x: float = lerpf(-0.2, 0.2, u)
		var wd := _corner_weights(x, _ss(0.1, 0.27, absf(x)) * 0.5, "head")
		if v > 0.5:
			wd = {"head": 0.6, "jaw": 0.4}
		return [_face_dir(x, MOUTH_Y - 0.004), 0.0012, wd, 1.0])

	# Hair: a shell over the skull, thick on top with a side part on his right,
	# short at the sides and back, sideburns, clear above the ears.
	var rows := 30
	var cols := 96
	_face_patch_custom("hair", rows, cols, func(i: int, j: int) -> Array:
		var lon: float = TAU * float(j) / cols
		var theta: float = absf(wrapf(lon, -PI, PI))
		var line: float = _piecewise(theta, [[0.0, 0.5], [0.45, 0.47], [0.8, 0.4], [1.0, 0.32],
			[1.15, 0.27], [1.25, 0.13], [1.38, 0.11], [1.48, 0.3], [1.95, 0.3], [2.2, -0.15], [2.6, -0.42], [PI, -0.48]])
		var t: float = float(i) / rows
		var lat: float = lerpf(asin(line) - 0.02, PI * 0.5, pow(t, 0.85))
		var d := Vector3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon))
		var mask: float = _ss(0.0, 0.14, t)
		var thick: float = lerpf(lerpf(0.003, 0.0055, _ss(0.0, -0.6, d.z)), 0.014, _ss(0.35, 0.8, d.y))
		thick += 0.006 * _ss(0.2, 0.7, d.z) * _ss(0.45, 0.75, d.y)
		thick += 0.003 * _ss(0.0, 0.5, d.x) * _ss(0.4, 0.8, d.y)
		thick *= 1.0 - 0.45 * exp(-pow((d.x + 0.32) / 0.06, 2.0)) * _ss(0.45, 0.7, d.y) * _ss(-0.3, 0.3, d.z)
		return [d, 0.0010 + thick * mask, _head_weights(d), 1.0]
	, 10.0)


func _corner_weights(x: float, corner: float, rest_bone: String) -> Dictionary:
	var side := "mouth_l" if x > 0.0 else "mouth_r"
	return {rest_bone: 1.0 - corner, side: corner}


# =========================================================================== glasses
func _build_glasses() -> void:
	var eye_l: Vector3 = _anchor["eye_l"]
	var z_plane: float = eye_l.z + EYE_R + 0.0125
	var cy: float = eye_l.y + 0.001
	var half := Vector2(0.0262, 0.0172)
	var corner := 0.0065
	for s in [1.0, -1.0]:
		var centre := Vector3(s * 0.035, cy, z_plane)
		var yaw := Basis(Vector3.UP, s * 0.09)
		var path: Array[Vector3] = []
		var radii: Array[Vector2] = []
		var wts: Array[Dictionary] = []
		for k in 32:
			var a: float = TAU * float(k) / 32.0
			var q := _rounded_rect_point(a, half, corner)
			path.append(centre + yaw * Vector3(q.x, q.y, 0.0))
			# Thicker top bar, like the concept's frames.
			var thick: float = lerpf(0.0024, 0.0034, _ss(0.0, 0.8, sin(a)))
			radii.append(Vector2(0.0021, thick))
			wts.append({"head": 1.0})
		_tube("frame", path, radii, wts, yaw * Vector3(0, 0, 1), 6, false, false, 3.0, true)
		# Lens.
		var lens_pts: Array[Vector3] = []
		for k in 24:
			var a: float = TAU * float(k) / 24.0
			var q := _rounded_rect_point(a, half - Vector2(0.0015, 0.0015), corner)
			lens_pts.append(centre + yaw * Vector3(q.x, q.y, -0.0005))
		var ci := _vert("lens", centre + yaw * Vector3(0, 0, 0.0005), yaw * Vector3(0, 0, 1), Vector2(0.5, 0.5), {"head": 1.0})
		var first := -1
		var prev := -1
		for k in lens_pts.size():
			var vi := _vert("lens", lens_pts[k], yaw * Vector3(0, 0, 1), Vector2.ZERO, {"head": 1.0})
			if k == 0:
				first = vi
			else:
				_tri("lens", ci, prev, vi)
			prev = vi
		_tri("lens", ci, prev, first)
		# Temple arm: hinge at the outer top corner, back over the ear.
		var hinge := centre + yaw * Vector3(s * (half.x + 0.001), half.y - 0.004, -0.002)
		var temple: Array[Vector3] = [
			hinge,
			Vector3(s * (HR.x + 0.0025), cy + 0.009, z_plane - 0.022),
			Vector3(s * (HR.x + 0.0055), cy + 0.007, HEAD_C.z + 0.02),
			Vector3(s * (HR.x + 0.0065), cy + 0.0, HEAD_C.z - 0.03),
			Vector3(s * (HR.x + 0.003), cy - 0.018, HEAD_C.z - 0.055),
		]
		var tr: Array[Vector2] = []
		var tw: Array[Dictionary] = []
		for k in temple.size():
			tr.append(Vector2(0.0017, 0.0034 if k < 3 else 0.0024))
			tw.append({"head": 1.0})
		_tube("frame", temple, tr, tw, Vector3(s, 0, 0), 6, true, true, 3.0)
	# Bridge.
	var bridge: Array[Vector3] = []
	var br: Array[Vector2] = []
	var bw: Array[Dictionary] = []
	for k in 5:
		var t: float = float(k) / 4.0
		var x: float = lerpf(0.035 - half.x + 0.001, -(0.035 - half.x + 0.001), t)
		bridge.append(Vector3(x, cy + half.y - 0.0045 + 0.003 * sin(t * PI), z_plane + 0.001))
		br.append(Vector2(0.0019, 0.0022))
		bw.append({"head": 1.0})
	_tube("frame", bridge, br, bw, Vector3(0, 0, 1), 6, true, true, 3.0)


func _rounded_rect_point(a: float, half: Vector2, r: float) -> Vector2:
	# Superellipse-ish rounded rectangle: direction a, squared-off corners.
	var c := cos(a)
	var s := sin(a)
	var e := 2.0 / 7.0
	var x: float = signf(c) * pow(absf(c), e) * half.x
	var y: float = signf(s) * pow(absf(s), e) * half.y
	return Vector2(x, y) * (1.0 - r * 0.0)


# =========================================================================== torso
func _build_neck_and_torso() -> void:
	# Neck.
	var nc: Array[Vector3] = [Vector3(0, 1.40, -0.012), Vector3(0, 1.47, -0.01), Vector3(0, 1.53, -0.006), Vector3(0, 1.58, 0.0)]
	var nr: Array[Vector2] = [Vector2(0.066, 0.07), Vector2(0.06, 0.064), Vector2(0.057, 0.06), Vector2(0.054, 0.058)]
	var nw: Array[Dictionary] = [{"chest": 1.0}, {"chest": 0.4, "neck": 0.6}, {"neck": 0.8, "head": 0.2}, {"neck": 0.3, "head": 0.7}]
	_tube("skin", nc, nr, nw, Vector3(0, 0, 1), 16, false, true)

	# Shirt body: sampled from the TORSO table, plus a rolled collar band.
	var rows := 30
	var cols := 40
	var P: Array = []
	var W: Array = []
	var UV: Array = []
	var centers: Array = []
	var y0: float = TORSO[0][0]
	var y1: float = TORSO[TORSO.size() - 1][0]
	for i in rows + 1:
		var y: float = lerpf(y0, y1, float(i) / rows)
		var pr := PackedVector3Array()
		var wr: Array = []
		var ur := PackedVector2Array()
		for j in cols + 1:
			var a: float = TAU * float(j) / cols
			var p := _ring_point(TORSO, y, a)
			pr.append(p)
			wr.append(_torso_weights(p))
			ur.append(Vector2(float(j) / cols * 4.0, (y1 - y) * 4.0))
		P.append(pr)
		W.append(wr)
		UV.append(ur)
		centers.append(Vector3(0, y, _ring_params(TORSO, y)[4]))
	# Collar: fold inward and down a little.
	var pr2 := PackedVector3Array()
	var wr2: Array = []
	var ur2 := PackedVector2Array()
	for j in cols + 1:
		var top: Vector3 = (P[rows] as PackedVector3Array)[j]
		var inward := Vector3(top.x, 0, top.z - (-0.012)).normalized()
		var p := top - inward * 0.007 - Vector3(0, 0.012, 0)
		pr2.append(p)
		wr2.append({"chest": 0.7, "neck": 0.3})
		ur2.append(Vector2(float(j) / cols * 4.0, 0.0))
	P.append(pr2)
	W.append(wr2)
	UV.append(ur2)
	centers.append(Vector3(0, y1 + 0.05, -0.012))
	var N := _grid_normals(P, true, centers)
	_grid("shirt", P, N, UV, W)


func _torso_weights(p: Vector3) -> Dictionary:
	var y := p.y
	var ws := _ss(0.95, 1.1, y)
	var wc := _ss(1.15, 1.32, y)
	var d := {"hips": 1.0 - ws, "spine": ws * (1.0 - wc), "chest": ws * wc}
	var ax := absf(p.x)
	var side := "_l" if p.x > 0.0 else "_r"
	var arm := _ss(0.13, 0.19, ax) * _ss(1.3, 1.4, y) * 0.35
	var clav := _ss(0.06, 0.15, ax) * _ss(1.35, 1.45, y) * 0.4
	var neck := _ss(1.455, 1.475, y) * 0.3
	var keep := 1.0 - arm - clav - neck
	for k in d.keys():
		d[k] = float(d[k]) * keep
	d["upper_arm" + side] = arm
	d["shoulder" + side] = clav
	d["neck"] = neck
	return d


## The "I <heart> Istri" print: a decal patch 1.5 mm off the shirt front.
func _build_print() -> void:
	var rows := 10
	var cols := 14
	var a_half := 0.62
	var y_top := 1.365
	var y_bot := 1.115
	var P: Array = []
	var N: Array = []
	var W: Array = []
	var UV: Array = []
	for i in rows + 1:
		var y: float = lerpf(y_top, y_bot, float(i) / rows)
		var pr := PackedVector3Array()
		var nr := PackedVector3Array()
		var wr: Array = []
		var ur := PackedVector2Array()
		for j in cols + 1:
			var a: float = lerpf(-a_half, a_half, float(j) / cols)
			var p := _ring_point(TORSO, y, a)
			var n := _ring_normal(TORSO, y, a)
			pr.append(p + n * 0.0015)
			nr.append(n)
			wr.append(_torso_weights(p))
			ur.append(Vector2(float(j) / cols, float(i) / rows))
		P.append(pr)
		N.append(nr)
		W.append(wr)
		UV.append(ur)
	_grid("print", P, N, UV, W)


# =========================================================================== arms and hands
func _build_arm(s: float) -> void:
	var sfx := _sfx(s)
	var sh := _m(SH, s)
	var el := _m(EL, s)
	var wr := _m(WR, s)
	var kn := _m(KN, s)
	var ua := "upper_arm" + sfx
	var fa := "forearm" + sfx
	var hd := "hand" + sfx
	var cl := "shoulder" + sfx

	# Sleeve: a dome over the shoulder, then the short sleeve with a hem.
	var sc: Array[Vector3] = [
		Vector3(s * 0.15, 1.428, -0.012), Vector3(s * 0.162, 1.416, -0.012), Vector3(s * 0.172, 1.396, -0.012),
		sh.lerp(el, 0.12), sh.lerp(el, 0.3), sh.lerp(el, 0.42), sh.lerp(el, 0.45), sh.lerp(el, 0.43)]
	var sr: Array[Vector2] = [Vector2(0.02, 0.018), Vector2(0.045, 0.04), Vector2(0.062, 0.057),
		Vector2(0.066, 0.062), Vector2(0.064, 0.06), Vector2(0.062, 0.058), Vector2(0.0625, 0.0585), Vector2(0.057, 0.053)]
	var sw: Array[Dictionary] = [{"chest": 0.6, ua: 0.4}, {"chest": 0.45, ua: 0.55}, {"chest": 0.2, cl: 0.1, ua: 0.7},
		{ua: 1.0}, {ua: 1.0}, {ua: 1.0}, {ua: 1.0}, {ua: 1.0}]
	_tube("shirt", sc, sr, sw, Vector3(0, 0, 1), 16, true, false, 2.0, false, Vector2(1, 1))

	# Skin from inside the sleeve to the knuckles.
	var c: Array[Vector3] = [sh.lerp(el, 0.1), sh.lerp(el, 0.35), sh.lerp(el, 0.6), sh.lerp(el, 0.85), el,
		el.lerp(wr, 0.2), el.lerp(wr, 0.5), el.lerp(wr, 0.8), wr, wr.lerp(kn, 0.35), wr.lerp(kn, 0.75), kn]
	var r: Array[Vector2] = [Vector2(0.05, 0.049), Vector2(0.047, 0.045), Vector2(0.044, 0.042), Vector2(0.04, 0.038),
		Vector2(0.038, 0.037), Vector2(0.041, 0.038), Vector2(0.035, 0.031), Vector2(0.029, 0.024), Vector2(0.027, 0.02),
		Vector2(0.037, 0.016), Vector2(0.042, 0.015), Vector2(0.04, 0.013)]
	var w: Array[Dictionary] = [{ua: 0.85, cl: 0.15}, {ua: 1.0}, {ua: 1.0}, {ua: 0.9, fa: 0.1}, {ua: 0.5, fa: 0.5},
		{fa: 0.9, ua: 0.1}, {fa: 1.0}, {fa: 1.0}, {fa: 0.5, hd: 0.5}, {hd: 1.0}, {hd: 1.0}, {hd: 1.0}]
	_tube("skin", c, r, w, Vector3(0, 0, 1), 14, false, true)


func _build_hand(s: float) -> void:
	var hd := "hand" + _sfx(s)
	var kn := _m(KN, s)
	var wr := _m(WR, s)
	var zs := [-0.026, -0.009, 0.008, 0.025]
	var lens := [0.056, 0.068, 0.074, 0.068]
	var rads := [0.0074, 0.0081, 0.0084, 0.0082]
	for k in 4:
		var L: float = lens[k]
		var rr: float = rads[k]
		var st := kn + Vector3(0, 0.006, float(zs[k]))
		var pts: Array[Vector3] = [st, st + Vector3(-s * 0.003, -L * 0.4, 0), st + Vector3(-s * 0.011, -L * 0.75, 0),
			st + Vector3(-s * 0.019, -L * 0.95, 0), st + Vector3(-s * 0.021, -L, 0)]
		var rs: Array[Vector2] = [Vector2(rr, rr * 0.95), Vector2(rr, rr * 0.92), Vector2(rr * 0.9, rr * 0.85),
			Vector2(rr * 0.75, rr * 0.7), Vector2(rr * 0.3, rr * 0.3)]
		var ws: Array[Dictionary] = [{hd: 1.0}, {hd: 1.0}, {hd: 1.0}, {hd: 1.0}, {hd: 1.0}]
		_tube("skin", pts, rs, ws, Vector3(0, 0, 1), 8, false, true)
	var tb := wr + Vector3(-s * 0.01, -0.03, 0.026)
	var tp: Array[Vector3] = [tb, tb + Vector3(-s * 0.006, -0.022, 0.016), tb + Vector3(-s * 0.012, -0.042, 0.024),
		tb + Vector3(-s * 0.014, -0.054, 0.026)]
	var tr: Array[Vector2] = [Vector2(0.012, 0.011), Vector2(0.0105, 0.0095), Vector2(0.009, 0.0085), Vector2(0.004, 0.004)]
	var tw: Array[Dictionary] = [{hd: 1.0}, {hd: 1.0}, {hd: 1.0}, {hd: 1.0}]
	_tube("skin", tp, tr, tw, Vector3(s, 0, 0), 8, true, true)


# =========================================================================== legs, feet, sandals
func _build_leg(s: float) -> void:
	var sfx := _sfx(s)
	var th := "thigh" + sfx
	var sn := "shin" + sfx
	var ft := "foot" + sfx
	var x := s * 0.1
	var c: Array[Vector3] = [Vector3(x, 0.66, 0.0), Vector3(x, 0.52, 0.0), Vector3(x, 0.44, -0.006),
		Vector3(x, 0.34, -0.004), Vector3(x, 0.24, -0.006), Vector3(x, 0.15, -0.01), Vector3(x, 0.095, -0.012)]
	var r: Array[Vector2] = [Vector2(0.056, 0.058), Vector2(0.05, 0.049), Vector2(0.054, 0.05), Vector2(0.047, 0.044),
		Vector2(0.038, 0.036), Vector2(0.031, 0.03), Vector2(0.029, 0.028)]
	var w: Array[Dictionary] = [{th: 1.0}, {th: 0.5, sn: 0.5}, {sn: 1.0}, {sn: 1.0}, {sn: 1.0}, {sn: 0.9, ft: 0.1}, {sn: 0.5, ft: 0.5}]
	_tube("skin", c, r, w, Vector3(0, 0, 1), 12, true, false)


func _build_foot_and_sandal(s: float) -> void:
	var sfx := _sfx(s)
	var ft := "foot" + sfx
	var sn := "shin" + sfx
	var x := s * 0.1
	# Foot: z, top height, half width (the sole of the foot sits at y 0.019).
	var prof := [[-0.056, 0.07, 0.022], [-0.04, 0.088, 0.031], [-0.01, 0.104, 0.035], [0.03, 0.088, 0.04],
		[0.08, 0.064, 0.045], [0.125, 0.048, 0.046], [0.16, 0.042, 0.042], [0.182, 0.037, 0.032], [0.192, 0.033, 0.014]]
	var c: Array[Vector3] = []
	var r: Array[Vector2] = []
	var w: Array[Dictionary] = []
	for k in prof.size():
		var z: float = prof[k][0]
		var top: float = prof[k][1]
		var bottom := 0.019
		var inward: float = -s * 0.006 * _ss(0.06, 0.18, z)
		c.append(Vector3(x + inward, (top + bottom) * 0.5, z))
		r.append(Vector2((top - bottom) * 0.5, prof[k][2]))
		var blend: float = _ss(0.03, -0.02, z) * 0.35
		w.append({ft: 1.0 - blend, sn: blend})
	_tube("skin", c, r, w, Vector3(0, 1, 0), 12, true, true, 2.6)

	# Sandal sole (rubber slab).
	var sole := [[-0.07, 0.012], [-0.062, 0.03], [-0.04, 0.038], [0.0, 0.04], [0.05, 0.047], [0.1, 0.053],
		[0.15, 0.052], [0.186, 0.044], [0.204, 0.03], [0.212, 0.012]]
	c = []
	r = []
	w = []
	for k in sole.size():
		var z: float = sole[k][0]
		var inward: float = -s * 0.006 * _ss(0.06, 0.18, z)
		c.append(Vector3(x + inward, 0.0095, z))
		r.append(Vector2(0.0095, sole[k][1]))
		w.append({ft: 1.0})
	_tube("sandal", c, r, w, Vector3(0, 1, 0), 16, true, true, 6.0)

	# Thong straps: from the toe post over the instep to both sides.
	var post := Vector3(x - s * 0.014, 0.022, 0.135)
	for side in [1.0, -1.0]:
		var ox: float = s * side
		var pts: Array[Vector3] = [post, Vector3(x + ox * 0.004 - s * 0.006, 0.058, 0.1),
			Vector3(x + ox * 0.03, 0.068, 0.058), Vector3(x + ox * 0.046, 0.034, 0.036), Vector3(x + ox * 0.049, 0.016, 0.03)]
		var rs: Array[Vector2] = []
		var ws: Array[Dictionary] = []
		for k in pts.size():
			rs.append(Vector2(0.0042, 0.0042))
			ws.append({ft: 1.0})
		_tube("sandal", pts, rs, ws, Vector3(0, 1, 0), 6, true, true)


# =========================================================================== sarung
func _build_sarung() -> void:
	var rows := 26
	var cols := 48
	var P: Array = []
	var W: Array = []
	var UV: Array = []
	var centers: Array = []
	var y_hem: float = SARUNG[0][0]
	var y_top: float = SARUNG[SARUNG.size() - 1][0]
	var circumference := 1.05
	var repeats := roundf(circumference / PLAID_TILE)
	for i in rows + 1:
		var y: float = lerpf(y_top, y_hem, float(i) / rows)
		var pr := PackedVector3Array()
		var wr: Array = []
		var ur := PackedVector2Array()
		for j in cols + 1:
			var a: float = TAU * float(j) / cols
			var p := _ring_point(SARUNG, y, a)
			# The front fold of the wrapped cloth: a soft vertical ridge.
			var fold: float = exp(-pow((wrapf(a, -PI, PI) - 0.42) / 0.09, 2.0)) * lerpf(0.002, 0.009, _ss(0.95, 0.2, y))
			var hem_k: float = _ss(0.9, 0.12, y)
			fold += (sin(a * 6.0 + 0.7) * 0.0035 + sin(a * 11.0 + 2.1) * 0.0015) * hem_k
			var radial := Vector3(p.x, 0, p.z).normalized()
			p += radial * fold
			pr.append(p)
			wr.append(_sarung_weights(p, y))
			ur.append(Vector2(float(j) / cols * repeats, (y_top - y) / PLAID_TILE))
		P.append(pr)
		W.append(wr)
		UV.append(ur)
		centers.append(Vector3(0, y, 0))
	# Hem: turn the edge up inside, so the cloth has some thickness.
	var hem := PackedVector3Array()
	var hw: Array = []
	var hu := PackedVector2Array()
	for j in cols + 1:
		var bottom: Vector3 = (P[rows] as PackedVector3Array)[j]
		var radial := Vector3(bottom.x, 0, bottom.z).normalized()
		var p := bottom - radial * 0.006 + Vector3(0, 0.01, 0)
		hem.append(p)
		hw.append(W[rows][j])
		hu.append(Vector2(float(j) / cols * repeats, (y_top - y_hem + 0.01) / PLAID_TILE))
	P.append(hem)
	W.append(hw)
	UV.append(hu)
	centers.append(Vector3(0, y_hem - 0.05, 0))
	var N := _grid_normals(P, true, centers)
	_grid("sarung", P, N, UV, W)


func _sarung_weights(p: Vector3, y: float) -> Dictionary:
	var hw: float = _ring_params(SARUNG, y)[1]
	var leg := _ss(0.92, 0.45, y)
	var left := clampf(0.5 + 0.5 * (p.x / hw) * 1.6, 0.0, 1.0)
	var shin := _ss(0.5, 0.15, y) * 0.6
	var d := {"hips": 1.0 - leg}
	d["thigh_l"] = leg * left * (1.0 - shin)
	d["thigh_r"] = leg * (1.0 - left) * (1.0 - shin)
	d["shin_l"] = leg * left * shin
	d["shin_r"] = leg * (1.0 - left) * shin
	return d


# =========================================================================== props
func _build_spoon() -> void:
	# Hand space of hand_r: fingers point -Y, thumb +Z, palm faces +X.
	var pts: Array[Vector3] = [Vector3(0.012, -0.06, -0.03), Vector3(0.012, -0.058, 0.04), Vector3(0.012, -0.05, 0.1)]
	var rs: Array[Vector2] = [Vector2(0.003, 0.0045), Vector2(0.0025, 0.004), Vector2(0.002, 0.003)]
	var ws: Array[Dictionary] = [{}, {}, {}]
	_tube("steel", pts, rs, ws, Vector3(0, 1, 0), 6, true, true)
	_ellipsoid("steel", Vector3(0.012, -0.047, 0.125), Vector3(0.016, 0.004, 0.024), Basis(Vector3.RIGHT, 0.15), 6, 10, {})


func _build_rod() -> void:
	var dir := Vector3(0.0, -0.8, 0.6).normalized()
	var base := Vector3(0.012, -0.055, 0.0) - dir * 0.35
	var pts: Array[Vector3] = []
	var rs: Array[Vector2] = []
	var ws: Array[Dictionary] = []
	for k in 6:
		var t: float = float(k) / 5.0
		pts.append(base + dir * (2.1 * t))
		var rr: float = lerpf(0.012, 0.002, pow(t, 0.7))
		rs.append(Vector2(rr, rr))
		ws.append({})
	_tube("rod", pts, rs, ws, Vector3(1, 0, 0), 8, true, true)
	# Reel.
	_ellipsoid("rod", base + dir * 0.3 + Vector3(0.0, -0.03, -0.02), Vector3(0.025, 0.025, 0.018), Basis(), 6, 10, {})


func _build_hat() -> void:
	# Caping: a shallow straw cone, sitting on the hair. Head-bone space.
	var top := Vector3(0, 0.215, -0.01)
	var pts: Array[Vector3] = [top, Vector3(0, 0.18, -0.01), Vector3(0, 0.115, -0.01), Vector3(0, 0.07, -0.01)]
	var rs: Array[Vector2] = [Vector2(0.004, 0.004), Vector2(0.06, 0.06), Vector2(0.17, 0.17), Vector2(0.235, 0.235)]
	var ws: Array[Dictionary] = [{}, {}, {}, {}]
	_tube("hat", pts, rs, ws, Vector3(0, 0, 1), 28, false, false)
	# Underside, so the cone is not see-through from below.
	var pts2: Array[Vector3] = [Vector3(0, 0.067, -0.01), Vector3(0, 0.145, -0.01)]
	var rs2: Array[Vector2] = [Vector2(0.232, 0.232), Vector2(0.09, 0.09)]
	var ws2: Array[Dictionary] = [{}, {}]
	_tube("hat", pts2, rs2, ws2, Vector3(0, 0, 1), 28, false, true)


# =========================================================================== geometry helpers
func _sfx(s: float) -> String:
	return "_l" if s > 0.0 else "_r"


static func _m(v: Vector3, s: float) -> Vector3:
	return Vector3(v.x * s, v.y, v.z)


## Smoothstep that also works with a > b (falls instead of rises).
static func _ss(a: float, b: float, x: float) -> float:
	if is_equal_approx(a, b):
		return 1.0 if x >= b else 0.0
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _piecewise(x: float, table: Array) -> float:
	if x <= float(table[0][0]):
		return float(table[0][1])
	for k in range(1, table.size()):
		var x1: float = table[k][0]
		if x <= x1:
			var x0: float = table[k - 1][0]
			var t: float = (x - x0) / maxf(0.00001, x1 - x0)
			return lerpf(float(table[k - 1][1]), float(table[k][1]), t)
	return float(table[table.size() - 1][1])


## Catmull-Rom interpolated ring parameters at height y.
static func _ring_params(table: Array, y: float) -> Array:
	var n := table.size()
	var k := 0
	while k < n - 2 and y > float(table[k + 1][0]):
		k += 1
	var y0: float = table[k][0]
	var y1: float = table[k + 1][0]
	var t := clampf((y - y0) / (y1 - y0), 0.0, 1.0)
	var out: Array = [y]
	for p in range(1, 6):
		var a: float = table[maxi(k - 1, 0)][p]
		var b: float = table[k][p]
		var c: float = table[k + 1][p]
		var d: float = table[mini(k + 2, n - 1)][p]
		var t2 := t * t
		var t3 := t2 * t
		out.append(0.5 * ((2.0 * b) + (-a + c) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t2 + (-a + 3.0 * b - 3.0 * c + d) * t3))
	return out


static func _ring_point(table: Array, y: float, a: float) -> Vector3:
	var p := _ring_params(table, y)
	var e: float = p[5]
	var sn := sin(a)
	var cs := cos(a)
	var x: float = float(p[1]) * signf(sn) * pow(absf(sn), 2.0 / e)
	var depth: float = p[2] if cs >= 0.0 else p[3]
	var z: float = float(p[4]) + depth * signf(cs) * pow(absf(cs), 2.0 / e)
	return Vector3(x, y, z)


static func _ring_normal(table: Array, y: float, a: float) -> Vector3:
	var da := 0.01
	var dy := 0.005
	var t1 := _ring_point(table, y, a + da) - _ring_point(table, y, a - da)
	var t2 := _ring_point(table, y + dy, a) - _ring_point(table, y - dy, a)
	var n := t2.cross(t1).normalized()
	var p := _ring_point(table, y, a)
	if n.dot(Vector3(p.x, 0, p.z)) < 0.0:
		n = -n
	return n


## A tube through `centers`, elliptical (superellipse) rings of radii (r.x along
## the frame normal from `ref`, r.y along the binormal).
func _tube(sname: String, centers: Array[Vector3], radii: Array[Vector2], wts: Array[Dictionary], ref: Vector3,
		segs: int, cap0: bool, cap1: bool, expo: float = 2.0, closed_path: bool = false, uv_scale: Vector2 = Vector2.ZERO) -> void:
	var count := centers.size()
	var P: Array = []
	var W: Array = []
	var UV: Array = []
	var ring_c: Array = []
	var frames: Array = []
	var rows := count + (1 if closed_path else 0)
	for kk in rows:
		var k := kk % count
		var prev: Vector3
		var next: Vector3
		if closed_path:
			prev = centers[(k - 1 + count) % count]
			next = centers[(k + 1) % count]
		else:
			prev = centers[maxi(k - 1, 0)]
			next = centers[mini(k + 1, count - 1)]
		var t := (next - prev).normalized()
		var nrm := (ref - t * ref.dot(t))
		if nrm.length_squared() < 0.000001:
			nrm = Vector3.UP.cross(t)
		nrm = nrm.normalized()
		var bin := t.cross(nrm).normalized()
		frames.append([t, nrm, bin])
		var pr := PackedVector3Array()
		var ur := PackedVector2Array()
		var wr: Array = []
		for j in segs + 1:
			var a: float = TAU * float(j) / segs
			var cs := cos(a)
			var sn := sin(a)
			var ce: float = signf(cs) * pow(absf(cs), 2.0 / expo)
			var se: float = signf(sn) * pow(absf(sn), 2.0 / expo)
			pr.append(centers[k] + nrm * ce * radii[k].x + bin * se * radii[k].y)
			ur.append(Vector2(float(j) / segs * uv_scale.x, float(kk) / maxf(1.0, rows - 1) * uv_scale.y))
			wr.append(wts[k])
		P.append(pr)
		UV.append(ur)
		W.append(wr)
		ring_c.append(centers[k])
	var N := _grid_normals(P, true, ring_c)
	_grid(sname, P, N, UV, W)
	if cap0 and not closed_path:
		_cap(sname, centers[0], -(frames[0][0] as Vector3), P[0], wts[0])
	if cap1 and not closed_path:
		_cap(sname, centers[count - 1], frames[count - 1][0], P[count - 1], wts[count - 1])


func _cap(sname: String, c: Vector3, n: Vector3, ring: PackedVector3Array, wd: Dictionary) -> void:
	var ci := _vert(sname, c, n, Vector2(0.5, 0.5), wd)
	var idx: Array[int] = []
	for j in ring.size():
		idx.append(_vert(sname, ring[j], n, Vector2.ZERO, wd))
	for j in ring.size() - 1:
		_tri(sname, ci, idx[j], idx[j + 1])


func _ellipsoid(sname: String, c: Vector3, r: Vector3, basis: Basis, rows: int, cols: int, wd: Dictionary) -> void:
	_sphere_patch(sname, c, r, basis, -PI * 0.5, PI * 0.5, 0.0, TAU, rows, cols, wd)


## A patch of an ellipsoid: lat/lon ranges; lon = 0 faces +Z, lat = +PI/2 is +Y (before `basis`).
func _sphere_patch(sname: String, c: Vector3, r: Vector3, basis: Basis, lat0: float, lat1: float,
		lon0: float, lon1: float, rows: int, cols: int, wd: Dictionary) -> void:
	var P: Array = []
	var N: Array = []
	var W: Array = []
	var UV: Array = []
	for i in rows + 1:
		var lat: float = lerpf(lat0, lat1, float(i) / rows)
		var pr := PackedVector3Array()
		var nr := PackedVector3Array()
		var wr: Array = []
		var ur := PackedVector2Array()
		for j in cols + 1:
			var lon: float = lerpf(lon0, lon1, float(j) / cols)
			var u := Vector3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon))
			pr.append(c + basis * Vector3(u.x * r.x, u.y * r.y, u.z * r.z))
			nr.append((basis * Vector3(u.x / r.x, u.y / r.y, u.z / r.z)).normalized())
			wr.append(wd)
			ur.append(Vector2(float(j) / cols, float(i) / rows))
		P.append(pr)
		N.append(nr)
		W.append(wr)
		UV.append(ur)
	_grid(sname, P, N, UV, W)


## A patch on the head surface from face coordinates. fn(u, v) in 0..1 returns
## [direction, offset along the normal, weights, mask].
func _face_patch(sname: String, rows: int, cols: int, fn: Callable) -> void:
	_face_patch_custom(sname, rows, cols, func(i: int, j: int) -> Array:
		return fn.call(float(j) / cols, float(i) / rows))


func _face_patch_custom(sname: String, rows: int, cols: int, fn: Callable, uv_tiles: float = 1.0) -> void:
	var P: Array = []
	var N: Array = []
	var W: Array = []
	var UV: Array = []
	var M: Array = []
	for i in rows + 1:
		var pr := PackedVector3Array()
		var nr := PackedVector3Array()
		var wr: Array = []
		var ur := PackedVector2Array()
		var mr := PackedFloat32Array()
		for j in cols + 1:
			var res: Array = fn.call(i, j)
			var d: Vector3 = res[0]
			var n := _head_normal(d)
			pr.append(_head_point(d) + n * float(res[1]))
			nr.append(n)
			wr.append(res[2])
			mr.append(float(res[3]))
			ur.append(Vector2(float(j) / cols * uv_tiles, float(i) / rows))
		P.append(pr)
		N.append(nr)
		W.append(wr)
		UV.append(ur)
		M.append(mr)
	_grid(sname, P, N, UV, W, M)


## Normals of a grid of rows, by central differences. With `seam`, the last
## column repeats the first (closed rings). Oriented away from each row centre.
func _grid_normals(P: Array, seam: bool, centers: Array) -> Array:
	var rows := P.size()
	var out: Array = []
	for i in rows:
		var row: PackedVector3Array = P[i]
		var cols := row.size()
		var nr := PackedVector3Array()
		for j in cols:
			var jl := j - 1
			var jr := j + 1
			if seam:
				if jl < 0:
					jl = cols - 2
				if jr >= cols:
					jr = 1
			else:
				jl = maxi(jl, 0)
				jr = mini(jr, cols - 1)
			var du: Vector3 = row[jr] - row[jl]
			var up_row: PackedVector3Array = P[mini(i + 1, rows - 1)]
			var dn_row: PackedVector3Array = P[maxi(i - 1, 0)]
			var dv: Vector3 = up_row[j] - dn_row[j]
			var n := du.cross(dv)
			var out_dir: Vector3 = row[j] - (centers[i] as Vector3)
			if n.length_squared() < 1e-14:
				n = out_dir
			n = n.normalized()
			if n.dot(out_dir) < 0.0:
				n = -n
			nr.append(n)
		out.append(nr)
	return out


func _grid(sname: String, P: Array, N: Array, UV: Array, W: Array, M: Array = []) -> void:
	var rows := P.size()
	var idx: Array = []
	for i in rows:
		var row: PackedVector3Array = P[i]
		var ids := PackedInt32Array()
		for j in row.size():
			ids.append(_vert(sname, row[j], (N[i] as PackedVector3Array)[j], (UV[i] as PackedVector2Array)[j], W[i][j]))
		idx.append(ids)
	for i in rows - 1:
		var a_row: PackedInt32Array = idx[i]
		var b_row: PackedInt32Array = idx[i + 1]
		for j in a_row.size() - 1:
			if not M.is_empty():
				var m0: PackedFloat32Array = M[i]
				var m1: PackedFloat32Array = M[i + 1]
				if maxf(maxf(m0[j], m0[j + 1]), maxf(m1[j], m1[j + 1])) < 0.02:
					continue
			_tri(sname, a_row[j], b_row[j], b_row[j + 1])
			_tri(sname, a_row[j], b_row[j + 1], a_row[j + 1])


# =========================================================================== mesh data
func _surf(sname: String) -> Surf:
	if not _surfaces.has(sname):
		_surfaces[sname] = Surf.new()
	return _surfaces[sname]


func _vert(sname: String, p: Vector3, n: Vector3, uv: Vector2, wd: Dictionary) -> int:
	var s := _surf(sname)
	s.v.append(p)
	s.n.append(n.normalized())
	s.uv.append(uv)
	var pairs: Array = []
	for k in wd.keys():
		var wv: float = wd[k]
		if wv > 0.0005:
			pairs.append([int(_bone_index[k]), wv])
	pairs.sort_custom(func(x: Array, y: Array) -> bool: return float(x[1]) > float(y[1]))
	if pairs.size() > 4:
		pairs = pairs.slice(0, 4)
	if pairs.is_empty():
		pairs = [[0, 1.0]]
	var total := 0.0
	for p2 in pairs:
		total += float(p2[1])
	for k in 4:
		if k < pairs.size():
			s.b.append(int(pairs[k][0]))
			s.w.append(float(pairs[k][1]) / total)
		else:
			s.b.append(0)
			s.w.append(0.0)
	return s.v.size() - 1


## Adds a triangle facing the way its vertex normals point (Godot: clockwise = front).
func _tri(sname: String, a: int, b: int, c: int) -> void:
	var s := _surf(sname)
	var g := (s.v[b] - s.v[a]).cross(s.v[c] - s.v[a])
	var nn := s.n[a] + s.n[b] + s.n[c]
	if g.dot(nn) > 0.0:
		s.i.append_array(PackedInt32Array([a, c, b]))
	else:
		s.i.append_array(PackedInt32Array([a, b, c]))


func _commit(skinned: bool) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var names: Array = []
	for k in SURFACES:
		if _surfaces.has(k):
			names.append(k)
	for k in _surfaces.keys():
		if not names.has(k):
			names.append(k)
	for sname in names:
		var s: Surf = _surfaces[sname]
		if s.i.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = s.v
		arr[Mesh.ARRAY_NORMAL] = s.n
		arr[Mesh.ARRAY_TEX_UV] = s.uv
		if skinned:
			arr[Mesh.ARRAY_BONES] = s.b
			arr[Mesh.ARRAY_WEIGHTS] = s.w
		arr[Mesh.ARRAY_INDEX] = s.i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var si := mesh.get_surface_count() - 1
		mesh.surface_set_name(si, sname)
		mesh.surface_set_material(si, _material(sname))
	_surfaces.clear()
	return mesh


# =========================================================================== materials
func _material(key: String) -> Material:
	var path := MAT_DIR + key + ".tres"
	if not _overwrite and ResourceLoader.exists(path):
		return load(path)
	var m := StandardMaterial3D.new()
	m.roughness = 0.8
	match key:
		"skin":
			m.albedo_color = Color(0.66, 0.47, 0.36)
			m.roughness = 0.62
			m.metallic_specular = 0.35
		"shirt":
			m.albedo_texture = load(TEX_DIR + "shirt_cotton.png")
			m.albedo_color = Color(1.0, 1.0, 0.99)
			m.roughness = 0.92
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"print":
			m.albedo_texture = load(TEX_DIR + "shirt_print.png")
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.85
		"sarung":
			m.albedo_texture = load(TEX_DIR + "sarung_plaid.png")
			m.roughness = 0.86
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"hair":
			m.albedo_texture = load(TEX_DIR + "hair_strands.png")
			m.albedo_color = Color(0.085, 0.072, 0.064)
			m.roughness = 0.62
			m.metallic_specular = 0.3
		"beard":
			m.albedo_color = Color(0.08, 0.068, 0.06)
			m.roughness = 0.9
			m.metallic_specular = 0.15
		"eye":
			m.albedo_color = Color(0.86, 0.84, 0.8)
			m.roughness = 0.2
		"iris":
			m.albedo_color = Color(0.07, 0.045, 0.035)
			m.roughness = 0.12
		"lips":
			m.albedo_color = Color(0.58, 0.35, 0.3)
			m.roughness = 0.5
		"mouth":
			m.albedo_color = Color(0.16, 0.06, 0.055)
			m.roughness = 0.7
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"teeth":
			m.albedo_color = Color(0.95, 0.93, 0.88)
			m.roughness = 0.35
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"frame":
			m.albedo_color = Color(0.025, 0.025, 0.027)
			m.roughness = 0.28
			m.metallic_specular = 0.6
		"lens":
			m.albedo_color = Color(0.85, 0.92, 1.0, 0.06)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.05
			m.metallic_specular = 0.5
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"sandal":
			m.albedo_color = Color(0.07, 0.07, 0.08)
			m.roughness = 0.75
		"steel":
			m.albedo_color = Color(0.75, 0.75, 0.77)
			m.metallic = 0.9
			m.roughness = 0.3
		"rod":
			m.albedo_color = Color(0.12, 0.1, 0.09)
			m.roughness = 0.4
		"hat":
			m.albedo_color = Color(0.74, 0.6, 0.37)
			m.roughness = 0.9
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
	ResourceSaver.save(m, path)
	return load(path)
