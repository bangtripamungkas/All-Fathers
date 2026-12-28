class_name FishingRod
extends Node3D
## Visual fishing rod: bends under tension, swings back while charging,
## whips forward when casting, twitches on bites and spins the reel.
## The rod points along its local -Z axis.
##
## 0.9.2 first-person fight: the rod comes up into view with the angler's
## hands on it (set_fight), sweeps left / right with the steering input
## (set_sweep: the same value that steers the fish), lifts while reeling in,
## dips while giving line, and its tip bends toward the side the line pulls.

## Rod sections from the handle to the tip. Each one bends a little more.
@export var sections: Array[NodePath] = []
## How strongly each section bends (same order as sections).
@export var section_weights: PackedFloat32Array = PackedFloat32Array([0.1, 0.2, 0.3, 0.4])
## Total bend of the rod at full tension, in degrees.
@export var max_bend_degrees: float = 55.0
## How far the rod swings back at full casting power, in degrees.
@export var charge_lift_degrees: float = 45.0
@export var tip: Node3D
@export var reel_crank: Node3D

@export_group("First-person fight (0.9.2)")
## Simple hands on the grip and the reel handle.
@export var show_hands: bool = true
@export var skin_color: Color = Color(0.66, 0.47, 0.36)
@export var sleeve_color: Color = Color(0.9, 0.89, 0.86)
## In a fight the rod is held up in front of the eye: this offset, in the
## eye camera's space (x right, y up, -z ahead), brings the reel and hands
## into the right of the view, above the REEL IN button and clear of the
## fight HUD.
@export var fight_offset: Vector3 = Vector3(0.06, 0.36, -0.05)
## ...and pointed a little lower toward the fish (degrees, negative = down).
@export var fight_pitch_degrees: float = -12.0
## Sweep at full steering (degrees left / right) and the roll of the reel
## that goes with it.
@export var sweep_degrees: float = 24.0
@export var sweep_roll_degrees: float = 10.0
## Rod raised while reeling in / lowered toward the fish while giving line.
@export var lift_up_degrees: float = 9.0
@export var lift_down_degrees: float = 12.0
## Sideways bend of the tip toward the line at full tension (degrees).
@export var side_bend_degrees: float = 28.0

var _pivots: Array[Node3D] = []
var _target_bend: float = 0.0
var _bend: float = 0.0
var _twitch: float = 0.0
var _reeling: bool = false
var _reel_direction: float = 1.0
var _pose_tween: Tween


var _rest_transform: Transform3D
var _tip_local: Vector3
var _sweep: float = 0.0
var _lift: float = 0.0
var _side_pull: float = 0.0
var _side_bend: float = 0.0
var _fight_w: float = 0.0
var _fight_on: bool = false
var _fight_offset_local: Vector3
var _pose_written: bool = false
var _grip_hand: Node3D
var _crank_hand: MeshInstance3D
var _crank_arm: MeshInstance3D
var _crank_knob: Node3D
const CRANK_ELBOW := Vector3(0.2, -0.24, 0.42)


func _ready() -> void:
	for path in sections:
		var pivot := get_node_or_null(path) as Node3D
		if pivot != null:
			_pivots.append(pivot)
	_rest_transform = transform
	_tip_local = global_transform.affine_inverse() * get_tip_position()
	var mount := get_parent() as Node3D
	_fight_offset_local = mount.transform.basis.orthonormalized().inverse() * fight_offset if mount != null else fight_offset
	_crank_knob = get_node_or_null("ReelCrank/CrankKnob") as Node3D
	if show_hands:
		_build_hands()


## Where the tip is when the rod rests (not drawn back for a cast, not bent):
## the steady point casts are measured from.
func get_rest_tip_position() -> Vector3:
	var parent := get_parent() as Node3D
	var parent_xf: Transform3D = parent.global_transform if parent != null else Transform3D.IDENTITY
	return parent_xf * _rest_transform * _tip_local


func get_tip_position() -> Vector3:
	return tip.global_position if tip != null else global_position


## Charging: lift the rod back over the shoulder (0..1).
func set_charge(power: float) -> void:
	_kill_pose_tween()
	rotation.x = deg_to_rad(charge_lift_degrees * power)
	_target_bend = -0.15 * power  # the tip lags behind a little


func play_cast() -> void:
	_kill_pose_tween()
	_target_bend = 0.0
	_bend = -0.5  # whip
	_pose_tween = create_tween()
	_pose_tween.tween_property(self, "rotation:x", deg_to_rad(-22.0), 0.14) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_pose_tween.tween_property(self, "rotation:x", 0.0, 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Tension 0..1: how much the rod bends toward the fish.
func set_bend(amount: float) -> void:
	_target_bend = clampf(amount, 0.0, 1.0)


func get_bend() -> float:
	return _bend


func twitch(strength: float = 0.5) -> void:
	_twitch = maxf(_twitch, strength)


## Spins the reel handle; direction -1 = giving line (reel out).
func set_reeling(active: bool, direction: float = 1.0) -> void:
	_reeling = active
	_reel_direction = direction


func reset() -> void:
	_kill_pose_tween()
	_fight_on = false
	_fight_w = 0.0
	_sweep = 0.0
	_lift = 0.0
	_side_pull = 0.0
	_side_bend = 0.0
	_apply_pose()
	rotation.x = 0.0
	_target_bend = 0.0
	_reeling = false


## 0.9.2: steering sweep (-1 left .. 1 right), lift (-1 lowered .. 1 raised)
## and how hard the line pulls the tip sideways (-1 .. 1, + = to the right).
func set_sweep(sweep: float, lift: float = 0.0, side_pull: float = 0.0) -> void:
	_sweep = clampf(sweep, -1.0, 1.0)
	_lift = clampf(lift, -1.0, 1.0)
	_side_pull = clampf(side_pull, -1.0, 1.0)


func get_sweep() -> float:
	return _sweep


## 0.9.2: hold the rod up in front of the eye for a fight. snap: at once
## (the camera cuts to first person in the same frame).
func set_fight(on: bool, snap: bool = false) -> void:
	_fight_on = on
	if snap:
		_fight_w = 1.0 if on else 0.0
		_apply_pose()


## 0..1: how far the rod is in its fight pose.
func get_fight_weight() -> float:
	return _fight_w


func _process(delta: float) -> void:
	_fight_w = move_toward(_fight_w, 1.0 if _fight_on else 0.0, delta * 3.0)
	_side_bend = lerpf(_side_bend, _side_pull, minf(1.0, delta * 5.0))
	_apply_pose()
	_bend = lerpf(_bend, _target_bend, minf(1.0, delta * 8.0))
	_twitch = maxf(0.0, _twitch - delta * 3.0)
	var shake: float = sin(Time.get_ticks_msec() * 0.06) * _twitch * 0.35
	# Near breaking point the rod shudders.
	var strain: float = clampf((_bend - 0.82) / 0.18, 0.0, 1.0)
	shake += sin(Time.get_ticks_msec() * 0.09) * strain * 0.05
	for i in _pivots.size():
		var weight: float = section_weights[i] if i < section_weights.size() else 0.25
		_pivots[i].rotation.x = -deg_to_rad(max_bend_degrees * weight * (_bend + shake))
		_pivots[i].rotation.y = -deg_to_rad(side_bend_degrees * weight * _side_bend * clampf(_bend * 1.4, 0.0, 1.0))
	if _reeling and reel_crank != null:
		reel_crank.rotate_x(delta * 14.0 * _reel_direction)
	_update_crank_hand()


## Fight pose + sweep + lift on top of the rest pose. The charge and cast
## animations own rotation.x outside a fight (nothing is written then).
func _apply_pose() -> void:
	var active: bool = _fight_w > 0.0 or absf(_sweep) > 0.0 or absf(_lift) > 0.0
	if not active and not _pose_written:
		return
	_pose_written = active
	position = _rest_transform.origin + _fight_offset_local * _fight_w
	rotation.y = -deg_to_rad(sweep_degrees) * _sweep
	rotation.z = -deg_to_rad(sweep_roll_degrees) * _sweep
	if _pose_tween == null or not _pose_tween.is_running():
		rotation.x = deg_to_rad(lift_up_degrees if _lift > 0.0 else lift_down_degrees) * _lift \
				+ deg_to_rad(fight_pitch_degrees) * _fight_w


# ------------------------------------------------------------- hands (0.9.2)
func _build_hands() -> void:
	var skin := StandardMaterial3D.new()
	skin.albedo_color = skin_color
	skin.roughness = 0.75
	var sleeve := StandardMaterial3D.new()
	sleeve.albedo_color = sleeve_color
	sleeve.roughness = 0.95
	_grip_hand = Node3D.new()
	_grip_hand.name = "GripHand"
	add_child(_grip_hand)
	# Fist round the grip just behind the reel foot, thumb along the top.
	_limb(_grip_hand, Vector3(0.0, -0.006, 0.0), Vector3(0.0, -0.006, 0.09), 0.034, skin, "Fist")
	_limb(_grip_hand, Vector3(0.012, 0.024, -0.02), Vector3(0.008, 0.026, 0.04), 0.011, skin, "Thumb")
	_limb(_grip_hand, Vector3(0.0, -0.035, -0.012), Vector3(0.0, -0.05, -0.03), 0.01, skin, "Finger")
	_limb(_grip_hand, Vector3(-0.004, -0.02, 0.08), Vector3(-0.07, -0.2, 0.42), 0.032, skin, "Forearm")
	_limb(_grip_hand, Vector3(-0.07, -0.2, 0.42), Vector3(-0.1, -0.29, 0.6), 0.05, sleeve, "Sleeve")
	# The other hand on the reel handle's knob (follows it round).
	_crank_hand = _limb(self, Vector3.ZERO, Vector3(0.07, 0.0, 0.0), 0.027, skin, "CrankHand")
	_crank_arm = _limb(self, Vector3.ZERO, Vector3(0.0, 0.0, 0.3), 0.03, skin, "CrankForearm")
	_update_crank_hand()


## A capsule from a to b (rod space), radius r.
func _limb(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material, node_name: String) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = r
	mesh.height = maxf(a.distance_to(b) + r * 2.0, r * 2.01)
	mesh.radial_segments = 10
	mesh.rings = 2
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_place_limb(mi, a, b)
	return mi


## Points a capsule (its +Y axis) from a to b and stretches it to fit.
func _place_limb(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var dir: Vector3 = b - a
	var length: float = dir.length()
	if length < 0.0001:
		return
	var mesh := mi.mesh as CapsuleMesh
	var basis := Basis(Quaternion(Vector3.UP, dir / length))
	var full: float = length + mesh.radius * 2.0
	basis = basis.scaled_local(Vector3(1.0, full / mesh.height, 1.0))
	mi.transform = Transform3D(basis, (a + b) * 0.5)


func _update_crank_hand() -> void:
	if _crank_hand == null or _crank_knob == null:
		return
	var knob: Vector3 = to_local(_crank_knob.global_position)
	var fist_a: Vector3 = knob + Vector3(0.012, 0.0, 0.0)
	var fist_b: Vector3 = knob + Vector3(0.07, -0.01, 0.01)
	_place_limb(_crank_hand, fist_a, fist_b)
	_place_limb(_crank_arm, fist_b + Vector3(-0.01, -0.01, 0.015), CRANK_ELBOW)


## Hands on the rod (for tests): grip and crank hand nodes.
func get_hand_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if _grip_hand != null:
		out.append(_grip_hand)
	if _crank_hand != null:
		out.append(_crank_hand)
	return out


func _kill_pose_tween() -> void:
	if _pose_tween != null:
		_pose_tween.kill()
		_pose_tween = null
