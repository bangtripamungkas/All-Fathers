class_name FishingCameraDirector
extends Node
## The fishing camera: chooses a shot for what is happening and cuts to it
## (0.9.1, instant_cuts; before that it flew smoothly between shots).
##
## Shots (each one only starts because of a real gameplay event):
##   SURFACE        - the angler's first-person view on the jetty.
##   BAIT_FOCUS     - under water, near the bait; turns to show a fish that
##                    comes to look at it. (Starts when the float lands.)
##   FISH_FOCUS     - closer, beside the fish that bit or is hooked: shows it
##                    pulling and trying to escape. (Bite, hook.)
##   ROD_FOCUS      - up at the rod and line while the line tension is high,
##                    so the strain is easy to see. (Tension rises past
##                    rod_tension_enter.)
##   RETURN_TO_FISH - the move back down to the fish once the tension drops
##                    below rod_tension_exit; becomes FISH_FOCUS on arrival.
##   CATCH_CAMERA   - the landed fish hanging from the line beside the jetty.
##                    (Catch.) catch_sequence_finished is emitted at the end,
##                    the results screen waits for it.
##   FIGHT_POV      - 0.9.2: the fight through the angler's own eyes (the
##                    jetty camera with the rod and hands in front of it),
##                    looking out at the fish. (Hook.) The view only turns,
##                    level and rate limited, when the fish leaves a wide
##                    dead zone in the middle of the frame.
##
## 0.9.2 order: BAIT_FOCUS / FISH_FOCUS under water until the hook, cut to
## FIGHT_POV for the fight, cut to CATCH_CAMERA on a catch. The view button
## swaps FIGHT_POV and the underwater FISH_FOCUS during a fight; from the
## underwater view a dangerous tension cuts to FIGHT_POV (the bent rod)
## instead of the old side-of-rod ROD_FOCUS shot (still there, unused when
## fight_first_person is on).
##
## Tension switching uses two thresholds plus a minimum time per shot, so
## the camera never flickers between shots. The director never reads input.
##
## 0.6: the hooked fish is the main subject. Fish shots lead the fish's
## movement, keep more room around a fast fish, and turn faster (still
## smoothly limited) when the fish nears the edge of the frame. The rod shot
## is for danger only (high tension or an overloaded line). Solid objects are
## handled piece by piece (posts, planks): an underwater camera point is
## pushed sideways out of a post, never lifted out of the water.
## It also switches the underwater look (fog, light, particles, sound) when
## the camera crosses the water surface.

signal view_changed(underwater: bool)
signal shot_changed(shot: Shot)
signal catch_sequence_finished

## Kept from 0.4: SURFACE = jetty camera; DIVING = moving into the
## director's camera; UNDERWATER = the director's camera is showing a shot
## (fight shots can lift it above the water to show the rod); RISING =
## moving back to the jetty camera.
enum Mode { SURFACE, DIVING, UNDERWATER, RISING }
enum Shot { SURFACE, BAIT_FOCUS, FISH_FOCUS, ROD_FOCUS, RETURN_TO_FISH, CATCH_CAMERA, FIGHT_POV }
const SHOT_NAMES := ["Surface", "Bait focus", "Fish focus", "Rod focus", "Return to fish", "Catch camera", "First person"]

@export var controller: FishingController
@export var surface_camera: Camera3D
@export var underwater_camera: Camera3D
@export var bait: FishingBait
@export var population: FishPopulation
@export var environment: UnderwaterEnvironment
## Look used while the camera is under water (fog, colour).
@export var underwater_look: Environment
@export var sun: DirectionalLight3D
@export var audio: FishingAudio
## Optional: day/night lighting. When set, it owns the sun and the
## director only tells it when the camera is under water.
@export var day_lighting: DayNightLighting
@export var water_height: float = 0.0
## Solid things above the water (the jetty): camera shots keep out of them.
@export var solid_objects: Array[Node3D] = []
## Go underwater automatically after each cast (the player can toggle it).
@export var prefer_underwater: bool = true

@export_group("Camera motion")
## 0.9.1: shot changes (jetty <-> underwater, fish <-> rod, catch) are
## instant cuts: no flight, no pan, no turning animation. Inside a shot the
## camera still follows its subject as before. Off = the old blends.
@export var instant_cuts: bool = true
@export var dive_time: float = 1.8
@export var rise_time: float = 0.9
@export var distance: float = 0.8
@export var height: float = 0.12
@export var underwater_fov: float = 58.0
## How quickly the camera circles to keep a fish in view (radians/second).
@export var orbit_speed: float = 0.55

@export_group("Fight shots")
## Line tension (0..1) that moves the camera up to the rod...
@export_range(0.0, 1.0) var rod_tension_enter: float = 0.86
## ...and the tension it must fall back to before returning to the fish.
@export_range(0.0, 1.0) var rod_tension_exit: float = 0.6
## A shot is held at least this long before tension may change it again
## (unless the tension reaches rod_tension_urgent).
@export var min_shot_time: float = 0.9
@export_range(0.0, 1.0) var rod_tension_urgent: float = 0.9
## The camera never turns faster than this (degrees per second): no whips.
@export var max_turn_speed: float = 140.0
## Turning may speed up to this (degrees per second) while the hooked fish is
## near the edge of the frame, so it never swims out of view.
@export var max_track_turn_speed: float = 300.0
## Fish shots aim this many seconds ahead of the fish's movement.
@export var fish_lead_time: float = 0.3
## Seconds to blend between fight shots.
@export var fight_blend_time: float = 0.7
@export var fish_focus_fov: float = 56.0
@export var rod_focus_fov: float = 48.0
## How long the catch shot plays before the results screen appears.
@export var catch_time: float = 3.0
@export var catch_fov: float = 50.0

@export_group("Comfort (0.6.1)")
## How tightly the camera follows its planned path (1/s). The final camera
## position is a spring behind the path: velocity never jumps, so shot
## changes keep their momentum and nothing snaps.
@export var follow_stiffness: float = 9.0
## Most the camera may speed up or slow down (m/s^2): caps jolts.
@export var max_camera_accel: float = 40.0
## Top camera speed (m/s): long moves (fish 25 m out <-> rod) glide instead of whipping.
@export var max_camera_speed: float = 12.0
## How quickly the turning speed itself may change (deg/s^2).
@export var turn_accel: float = 900.0
## Small fish movements inside this radius (m, + half a body length) do not move the camera.
@export var fish_dead_zone: float = 0.2
## How fast the camera's idea of the fish's speed catches up (1/s): lower = calmer.
@export var fish_speed_smoothing: float = 2.5
## How tightly the view turns toward its target (1/s); turning speeds up
## and slows down smoothly (no sudden turns).
@export var turn_stiffness: float = 9.0
## Jumps: the underwater camera drifts up to just above the water (it cannot
## see through the surface), backs off a little to fit the leap, looks up
## partly, and sinks back after the fish lands. Gentle on purpose.
@export_range(0.0, 1.0) var jump_look_up: float = 0.6
## Camera height above the water while a fish jumps (m).
@export var jump_rise: float = 0.3
## Extra distance while a fish jumps (m, + the leap height).
@export var jump_back_off: float = 0.7
## Seconds after a landing before the camera may cut to the rod again.
@export var jump_hold_time: float = 1.5
## How fast the jump framing blends in when a leap starts (1/s); quick
## enough that the camera is above the surface before the fish breaks it.
@export var jump_blend_in: float = 4.0
## How fast the camera settles back after the fish is down again (1/s).
@export var jump_blend_out: float = 1.2

@export_group("First-person fight (0.9.2)")
## Fight through the angler's eyes (FIGHT_POV) instead of the underwater
## fish shot and the side-of-rod shot.
@export var fight_first_person: bool = true
## The view stays still while the fish is within this many degrees of its
## middle (smaller on narrow screens: never more than about half the frame).
@export var pov_dead_zone_degrees: float = 16.0
## Vertical dead zone (degrees).
@export var pov_pitch_dead_zone: float = 7.0
## Fastest the view turns to keep the fish in frame (degrees / second).
@export var pov_turn_speed: float = 40.0
## How quickly a turn starts and stops (1 / s).
@export var pov_turn_response: float = 3.0
## Up / down limits of the view (degrees; negative = looking down). The
## horizon stays level (no roll ever).
@export var pov_pitch_limits: Vector2 = Vector2(-36.0, -5.0)
## The fish sits this many degrees above the middle (rod and line below).
@export var pov_fish_above_center: float = 4.0

@export_group("Underwater light")
@export var underwater_sun_color: Color = Color(0.72, 0.95, 0.88)
@export var underwater_sun_energy: float = 1.05

var mode: Mode = Mode.SURFACE
var shot: Shot = Shot.SURFACE
var is_underwater: bool = false

var _shot_time: float = 0.0
var _arrived_time: float = 0.0
var _blend_t: float = 1.0
var _blend_time: float = 1.0
var _from: Transform3D
var _from_fov: float = 62.0
var _out_rot: Quaternion = Quaternion.IDENTITY
var _surface_fov: float = 62.0
var _orbit: float = 0.0
var _focus: Vector3
var _pos: Vector3
var _pose_ready: bool = false
var _side: float = 1.0
var _shake: float = 0.0
var _fov_kick: float = 0.0
var _time: float = 0.0
var _sun_color: Color
var _sun_energy: float
var _fight_fish: FishAgent
var _solid_boxes: Array[AABB] = []
var _catch_pending: bool = false
var _fish_vel: Vector3 = Vector3.ZERO
# Camera velocity, carried into a new blend so a move that starts while the
# camera is still moving never stops it dead.
var _cam_vel: Vector3 = Vector3.ZERO
var _cam_last: Vector3
var _cam_last_ok: bool = false
## Final camera position / velocity (the spring that follows the planned path).
var _out_pos: Vector3
var _out_vel: Vector3 = Vector3.ZERO
var _follow_ok: bool = false
var _turn_vel: Vector3 = Vector3.ZERO  # angular velocity (axis * rad/s), world space
## Dead-zone anchor that follows the hooked fish only once it moves away.
var _anchor: Vector3
var _anchor_ok: bool = false
## 0..1 while the hooked fish is jumping (eases in and out): camera height
## and back-off. Falls as soon as the fish is back under and settling.
var jump_weight: float = 0.0
## 0..1 while the fish rises and is in the air: look-up and framing the leap.
var air_weight: float = 0.0
var _jump_hold: float = 0.0
var _fish_prev: Vector3
var _fish_prev_ok: bool = false
## 0..1: how far off-centre the tracked fish is (1 = at the frame edge).
var fish_frame_offset: float = 0.0
## The next camera update jumps straight to the new shot's pose (a cut).
var _snap_pending: bool = false
var _eye_rest: Vector3
var _eye_yaw: float = 0.0
var _eye_pitch: float = 0.0
var _eye_yaw_vel: float = 0.0
var _eye_pitch_vel: float = 0.0
var _fight_underwater: bool = false  # the player chose the underwater view in this fight
var _pov_for_danger: bool = false    # in FIGHT_POV only because the tension got dangerous
var _dust: CPUParticles3D
var _bubbles: CPUParticles3D
var _overlay: CanvasLayer
var _vignette: ColorRect
var _flash: ColorRect


func _ready() -> void:
	if surface_camera != null:
		_surface_fov = surface_camera.fov
		_eye_rest = surface_camera.rotation
		_eye_yaw = _eye_rest.y
		_eye_pitch = _eye_rest.x
	if sun != null:
		_sun_color = sun.light_color
		_sun_energy = sun.light_energy
	if underwater_camera != null:
		underwater_camera.current = false
		_build_effects()
	for n in solid_objects:
		if n != null:
			_solid_boxes.append_array(_world_aabbs(n))
	if controller != null:
		controller.cast_landed.connect(func(_d: float) -> void:
			if prefer_underwater:
				dive())
		controller.fish_bit.connect(_on_fish_bit)
		controller.nibbled.connect(func() -> void: _shake = maxf(_shake, 0.012))
		controller.fish_hooked.connect(_on_fish_hooked)
		controller.fish_caught.connect(_on_fish_caught)
		controller.fish_escaped.connect(_on_fish_escaped)
		controller.state_changed.connect(_on_state_changed)


# ================================================================ commands
## Fly from the jetty camera down to the bait.
func dive() -> void:
	if underwater_camera == null or bait == null:
		return
	if shot == Shot.SURFACE:
		set_shot(Shot.BAIT_FOCUS, dive_time)


## Return to the jetty camera.
func rise() -> void:
	if shot != Shot.SURFACE and underwater_camera != null:
		set_shot(Shot.SURFACE, rise_time)


## Switch between underwater and surface view (the view button).
func toggle_view() -> void:
	if shot == Shot.CATCH_CAMERA:
		return
	if fight_first_person and controller != null and controller.state == FishingController.State.REELING:
		# 0.9.2: during a fight the button swaps first person and the
		# underwater fish shot (the casting preference stays as it was).
		_fight_underwater = not _fight_underwater and _fight_fish_valid()
		_pov_for_danger = false
		set_shot(Shot.FISH_FOCUS if _fight_underwater else Shot.FIGHT_POV, dive_time)
		return
	prefer_underwater = not prefer_underwater
	if not prefer_underwater:
		rise()
		return
	if controller == null:
		return
	match controller.state:
		FishingController.State.WAITING:
			dive()
		FishingController.State.BITE:
			set_shot(Shot.FISH_FOCUS if _bite_fish() != null else Shot.BAIT_FOCUS, dive_time)
		FishingController.State.REELING:
			if _fight_fish_valid():
				set_shot(Shot.FISH_FOCUS, dive_time)


## Moves to a shot, blending from wherever the camera is now.
func set_shot(new_shot: Shot, blend_time: float) -> void:
	if new_shot == shot:
		return
	var active := get_viewport().get_camera_3d() if is_inside_tree() else null
	if active != null:
		_from = active.global_transform
		_from_fov = active.fov
		# Start from the camera's un-shaken position: the shake is added again
		# on top of the blend, which made the first frame jump by the shake.
		if active == underwater_camera and _cam_last_ok:
			_from.origin = _cam_last
	elif surface_camera != null:
		_from = surface_camera.global_transform
		_from_fov = _surface_fov
	var was_surface: bool = is_surface_shot(shot) and mode == Mode.SURFACE
	# Long moves (e.g. from a fish 20 m out up to the rod) take longer, so
	# the camera never whips.
	blend_time = clampf(maxf(blend_time, 0.45 + _from.origin.distance_to(_shot_anchor(new_shot)) * 0.045), 0.01, 1.8)
	shot = new_shot
	_shot_time = 0.0
	_pose_ready = false  # each shot settles from its own target; the blend covers the move
	if was_surface or not _follow_ok:
		_out_pos = _from.origin
		_out_vel = Vector3.ZERO
		_turn_vel = Vector3.ZERO
		_follow_ok = true
	_blend_t = 0.0
	_blend_time = maxf(blend_time, 0.01)
	_out_rot = _from.basis.get_rotation_quaternion()
	if new_shot == Shot.FIGHT_POV:
		_aim_eye_at_fish(true)  # a cut: the first frame already shows the fish
	if not is_surface_shot(new_shot):
		if underwater_camera != null:
			underwater_camera.global_transform = _from
			underwater_camera.fov = _from_fov
			underwater_camera.current = true
		if was_surface:
			# Start circling from the side the camera comes from.
			var b: Vector3 = bait.get_bait_position() if bait != null else Vector3.ZERO
			var to_cam: Vector3 = _from.origin - b
			_orbit = atan2(to_cam.x, to_cam.z)
	mode = Mode.RISING if is_surface_shot(new_shot) else (Mode.DIVING if was_surface or mode == Mode.DIVING else Mode.UNDERWATER)
	if instant_cuts:
		_blend_t = 1.0
		_snap_pending = true
	shot_changed.emit(new_shot)
	if instant_cuts:
		# Cut: the camera is at the new shot this very frame.
		if underwater_camera != null and is_inside_tree():
			_drive_camera(0.0)
			_update_look(0.0)  # fog / light match the new side of the surface now


func get_shot_name() -> String:
	return SHOT_NAMES[shot]


## True for the shots seen through the jetty (eye) camera itself.
static func is_surface_shot(s: Shot) -> bool:
	return s == Shot.SURFACE or s == Shot.FIGHT_POV


## True while the fight is shown in first person (the eye camera is live).
func is_first_person_fight() -> bool:
	return shot == Shot.FIGHT_POV and mode == Mode.SURFACE


## Text for the view button.
func get_view_label() -> String:
	if controller != null and controller.state == FishingController.State.REELING and fight_first_person:
		return "View: Underwater" if not is_surface_shot(shot) else "View: First person"
	return "View: Underwater" if prefer_underwater else "View: Surface"


## Roughly where a shot will put the camera (to size the blend).
func _shot_anchor(s: Shot) -> Vector3:
	match s:
		Shot.ROD_FOCUS, Shot.SURFACE, Shot.CATCH_CAMERA, Shot.FIGHT_POV:
			return surface_camera.global_position if surface_camera != null else Vector3.ZERO
		Shot.FISH_FOCUS, Shot.RETURN_TO_FISH:
			var fish: FishAgent = _fight_fish if _fight_fish_valid() else _bite_fish()
			if fish != null:
				return fish.global_position
	return bait.get_bait_position() if bait != null else Vector3.ZERO


## True while a catch shot is coming or playing (the results screen waits).
func is_catch_pending() -> bool:
	return _catch_pending


## The fish the fight shots follow (null if none).
func get_fight_fish() -> FishAgent:
	return _fight_fish if _fight_fish_valid() else null


# ================================================================ update
func _process(delta: float) -> void:
	_time += delta
	_shot_time += delta
	_arrived_time = _arrived_time + delta if _blend_t >= 1.0 else 0.0
	_shake = move_toward(_shake, 0.0, delta * 0.08)
	_fov_kick = move_toward(_fov_kick, 0.0, delta * 9.0)
	var jump_phase: int = _fight_fish.get_jump_phase() if _fight_fish_valid() else -1
	var jumping: bool = jump_phase >= 0 and jump_phase <= 2
	jump_weight = move_toward(jump_weight, 1.0 if jumping else 0.0, delta * (jump_blend_in if jumping else jump_blend_out))
	var airborne: bool = jump_phase == 0 or jump_phase == 1
	air_weight = move_toward(air_weight, 1.0 if airborne else 0.0, delta * (jump_blend_in if airborne else jump_blend_out * 2.0))
	_update_fight_shot()
	if shot == Shot.CATCH_CAMERA and _catch_pending and _shot_time >= catch_time:
		_catch_pending = false
		catch_sequence_finished.emit()
	if underwater_camera != null and (not is_surface_shot(shot) or mode == Mode.RISING):
		_drive_camera(delta)
	if shot == Shot.FIGHT_POV:
		_update_eye(delta)
	_update_look(delta)


func _drive_camera(delta: float) -> void:
	var goal_fov: float = underwater_fov
	var goal: Transform3D
	if is_surface_shot(shot):
		goal = surface_camera.global_transform
		goal_fov = _surface_fov
	else:
		var pose: Array = _shot_pose(delta)
		goal = pose[0]
		goal_fov = pose[1]
	var xf: Transform3D = goal
	var fov: float = goal_fov
	if _snap_pending:
		# A cut: the position and turning springs start at rest on the goal.
		_snap_pending = false
		_out_pos = goal.origin
		_out_vel = Vector3.ZERO
		_follow_ok = true
		_out_rot = goal.basis.get_rotation_quaternion()
		_turn_vel = Vector3.ZERO
	if _blend_t < 1.0:
		_blend_t = minf(1.0, _blend_t + delta / _blend_time)
		var e: float = _ease(_blend_t)
		xf = Transform3D(Basis(_from.basis.get_rotation_quaternion().slerp(
				goal.basis.get_rotation_quaternion(), smoothstep(0.0, 0.85, e))), _blend_path(goal.origin, e))
		fov = lerpf(_from_fov, goal_fov, e)
	# The camera itself follows the planned path on a spring with limited
	# acceleration: momentum carries over shot changes, nothing snaps.
	var pos: Vector3 = _follow(xf.origin, delta)
	# Turning: speed limited (faster while the hooked fish nears the frame
	# edge), and the turning speed itself changes smoothly.
	var want: Quaternion = xf.basis.get_rotation_quaternion()
	var angle: float = _out_rot.angle_to(want)
	var turn_speed: float = max_turn_speed
	if shot in [Shot.FISH_FOCUS, Shot.RETURN_TO_FISH] and _fight_fish_valid():
		fish_frame_offset = _frame_offset(_fight_fish, Transform3D(Basis(_out_rot), pos), fov)
		turn_speed = lerpf(max_turn_speed, max_track_turn_speed, smoothstep(0.45, 0.85, fish_frame_offset))
	# Angular spring (critically damped) toward the planned rotation, with
	# capped angular acceleration and speed. The angular velocity is a vector,
	# so a turn in progress carries over a shot change and eases out instead
	# of stopping dead when the new plan starts where the camera is.
	var err: Vector3 = Vector3.ZERO
	if angle > 0.00001:
		var d: Quaternion = (want * _out_rot.inverse()).normalized()
		if d.w < 0.0:
			d = -d
		err = d.get_axis().normalized() * d.get_angle()
	var ang_acc: Vector3 = err * turn_stiffness * turn_stiffness - _turn_vel * 2.0 * turn_stiffness
	ang_acc = ang_acc.limit_length(deg_to_rad(turn_accel))
	_turn_vel = (_turn_vel + ang_acc * delta).limit_length(deg_to_rad(turn_speed))
	var step_angle: float = _turn_vel.length() * delta
	if step_angle > 0.0000001:
		_out_rot = (Quaternion(_turn_vel.normalized(), step_angle) * _out_rot).normalized()
	elif angle <= 0.0002:
		_out_rot = want
	var arrived: bool = angle <= deg_to_rad(0.5) and pos.distance_to(xf.origin) < 0.03 and _out_vel.length() < 0.4
	if _blend_t >= 1.0 and (not is_surface_shot(shot) or arrived):
		if mode in [Mode.DIVING, Mode.RISING] or shot == Shot.RETURN_TO_FISH:
			_on_blend_done()
	if is_surface_shot(shot) and mode == Mode.SURFACE:
		return
	var shake := Vector3(sin(_time * 37.0), sin(_time * 41.0 + 1.0), 0.0) * _shake
	underwater_camera.global_transform = Transform3D(Basis(_out_rot), pos).translated_local(shake)
	_cam_vel = _out_vel
	_cam_last = pos
	_cam_last_ok = true
	underwater_camera.fov = fov + _fov_kick


## Critically damped spring toward the planned position, with capped
## acceleration and speed (velocity stays continuous = no jolts).
func _follow(goal: Vector3, delta: float) -> Vector3:
	if not _follow_ok:
		_out_pos = goal
		_out_vel = Vector3.ZERO
		_follow_ok = true
		return goal
	if delta <= 0.0:
		return _out_pos
	var w: float = follow_stiffness
	var accel: Vector3 = (goal - _out_pos) * w * w - _out_vel * 2.0 * w
	accel = accel.limit_length(max_camera_accel)
	_out_vel = (_out_vel + accel * delta).limit_length(max_camera_speed)
	_out_pos += _out_vel * delta
	# Never below the lake bed (the planned path is already clear of it).
	if environment != null and _out_pos.y < water_height:
		_out_pos.y = maxf(_out_pos.y, environment.get_height(_out_pos.x, _out_pos.z) + 0.12)
	return _out_pos


func _on_blend_done() -> void:
	match shot:
		Shot.SURFACE, Shot.FIGHT_POV:
			mode = Mode.SURFACE
			surface_camera.current = true
			_cam_last_ok = false
			_cam_vel = Vector3.ZERO
			_follow_ok = false
		Shot.RETURN_TO_FISH:
			mode = Mode.UNDERWATER
			shot = Shot.FISH_FOCUS
			_shot_time = 0.0
			shot_changed.emit(shot)
		_:
			mode = Mode.UNDERWATER


## Path from the blend start to the (moving) goal. Crossing the surface
## dives in (or climbs out) steeply, so the camera never skims the water.
func _blend_path(goal: Vector3, e: float) -> Vector3:
	var p0: Vector3 = _from.origin
	var above_from: bool = p0.y > water_height
	var above_goal: bool = goal.y > water_height
	var p1: Vector3
	var p2: Vector3
	if above_from and not above_goal:
		p1 = p0 + (-_from.basis.z) * p0.distance_to(goal) * 0.35
		p2 = goal + Vector3.UP * 1.4 + (p0 - goal).normalized() * 0.8
	elif not above_from and above_goal:
		p1 = p0 + Vector3.UP * 1.2
		p2 = goal + (p0 - goal).normalized() * 0.6 + Vector3.UP * 0.3
	else:
		p1 = p0.lerp(goal, 0.33)
		p2 = p0.lerp(goal, 0.66)
	var p: Vector3 = _bezier(p0, p1, p2, goal, e)
	if not above_from and not above_goal:
		p = _keep_in_water(p)
	return p


## [Transform3D, fov] for the current shot.
func _shot_pose(delta: float) -> Array:
	match shot:
		Shot.BAIT_FOCUS:
			return [_bait_pose(delta), underwater_fov]
		Shot.FISH_FOCUS, Shot.RETURN_TO_FISH:
			var fish: FishAgent = _fight_fish if _fight_fish_valid() else _bite_fish()
			if fish == null:
				return [_bait_pose(delta), underwater_fov]
			return [_fish_pose(delta, fish), fish_focus_fov]
		Shot.ROD_FOCUS:
			return [_rod_pose(delta), rod_focus_fov]
		Shot.CATCH_CAMERA:
			return [_catch_pose(delta), catch_fov]
	return [surface_camera.global_transform, _surface_fov]


## Tension-driven switching between the fish and the rod during the fight.
func _update_fight_shot() -> void:
	if controller == null or controller.state != FishingController.State.REELING:
		return
	if not prefer_underwater and not fight_first_person:
		return
	if not _fight_fish_valid():
		return
	var t: float = controller.tension
	if controller.overload > 0.0:
		t = 1.0  # the line is about to snap: show the rod now
	# A jump is the moment to watch: no cut to the rod during a leap or just
	# after the landing (the tension jolt of a jump would otherwise send the
	# camera flying back to the jetty mid-air). The HUD still warns.
	if controller.is_fish_jumping:
		_jump_hold = jump_hold_time
	_jump_hold = maxf(0.0, _jump_hold - get_process_delta_time())
	if fight_first_person:
		# 0.9.2: the first-person view already shows the rod. From the
		# underwater view a dangerous tension cuts up to it, and back down
		# once the line is safe again (if that is how it got there).
		match shot:
			Shot.FISH_FOCUS, Shot.RETURN_TO_FISH:
				if _jump_hold <= 0.0 and t >= rod_tension_enter and (_shot_time >= min_shot_time or t >= rod_tension_urgent):
					_pov_for_danger = true
					set_shot(Shot.FIGHT_POV, 0.0)
			Shot.FIGHT_POV:
				if _pov_for_danger and _fight_underwater and t <= rod_tension_exit and _shot_time >= min_shot_time + 0.4:
					_pov_for_danger = false
					set_shot(Shot.FISH_FOCUS, 0.0)
		return
	match shot:
		Shot.FISH_FOCUS, Shot.RETURN_TO_FISH:
			if _jump_hold > 0.0:
				return
			if t >= rod_tension_enter and (_shot_time >= min_shot_time or t >= rod_tension_urgent):
				set_shot(Shot.ROD_FOCUS, fight_blend_time)
		Shot.ROD_FOCUS:
			# Stay until the camera has arrived and shown the rod for a moment.
			if t <= rod_tension_exit and _shot_time >= min_shot_time and _blend_t >= 1.0 and _arrived_time >= 0.4:
				set_shot(Shot.RETURN_TO_FISH, fight_blend_time * 1.3)


# ================================================================ shot poses
## Beside the bait, turning to show a fish that comes to look at it.
func _bait_pose(delta: float) -> Transform3D:
	var b: Vector3 = bait.get_bait_position()
	var fish: FishAgent = null
	if population != null and population.engaged != null and population.engaged.is_engaged() \
			and population.engaged.state != FishAgent.State.HOOKED:
		fish = population.engaged
	var desired_orbit: float
	var focus: Vector3 = b
	var dist: float = distance
	if fish != null:
		# A far fish is framed from behind the bait, so it swims toward us;
		# as it gets close the camera moves round to a three-quarter view so
		# its whole body shows.
		var from_fish: Vector3 = b - fish.global_position
		var closeness: float = 1.0 - clampf((from_fish.length() - 0.5) / 3.0, 0.0, 1.0)
		var along: float = atan2(from_fish.x, from_fish.z)
		var swing: float = lerpf(0.45, 1.1, closeness)
		desired_orbit = _closest_angle(along + swing, along - swing)
		focus = b + (fish.global_position - b).limit_length(0.6) * 0.5
		dist += fish.body_length * 1.1
	else:
		# Face open water, drifting slowly left and right.
		desired_orbit = sin(_time * 0.11) * 0.45
	var target := _orbit_point(b, desired_orbit, dist, height + sin(_time * 0.7) * 0.03, delta)
	return _smoothed_look(target, focus, delta, 2.5, 3.0)


## Close to the fish that bit or is hooked, from the side of the line, a
## little below it so the line and the surface show above. Leads the fish's
## movement and backs off when it swims fast, so it stays in frame.
func _fish_pose(delta: float, fish: FishAgent) -> Transform3D:
	var fish_pos: Vector3 = fish.global_position
	# While it leaps, follow the middle of the leap (under it), not the fish
	# in the air: the camera stays calm and looks up a little. Once it is
	# back under, the view eases back to the fish itself.
	var center: Vector3 = fish_pos
	if fish.is_jumping() and air_weight > 0.0:
		var aw: float = air_weight * air_weight * (3.0 - 2.0 * air_weight)
		center = fish_pos.lerp(fish.get_jump_ground_point(), aw)
	# Dead zone: small movements do not move the camera.
	if not _anchor_ok:
		_anchor = center
		_anchor_ok = true
	var zone: float = fish_dead_zone + fish.body_length * 0.5
	var off: Vector3 = center - _anchor
	if off.length() > zone:
		_anchor += off * (1.0 - zone / off.length())
	if _fish_prev_ok and delta > 0.0:
		_fish_vel = _fish_vel.lerp((_anchor - _fish_prev) / delta, 1.0 - exp(-fish_speed_smoothing * delta))
	_fish_prev = _anchor
	_fish_prev_ok = true
	var lead: Vector3 = (_fish_vel * fish_lead_time).limit_length(fish.body_length * 2.0 + 0.5)
	var away: Vector3 = population.away_from_shore() if population != null else Vector3.FORWARD
	var along: float = atan2(-away.x, -away.z)  # looking from the shore side
	var desired_orbit: float = _closest_angle(along + 1.2, along - 1.2)
	var fast: float = clampf(_fish_vel.length() / 1.5, 0.0, 1.0)
	var dist: float = 0.55 + fish.body_length * 1.5 + fast * (0.5 + fish.body_length)
	if jump_weight > 0.0:
		dist += (jump_back_off + fish.get_jump_apex()) * jump_weight
	var target := _orbit_point(_anchor + lead * 0.5, desired_orbit, dist, -0.08, delta)
	# Position keeps still inside the dead zone; the view itself follows the
	# fish (smoothed, spring-limited turning) so it stays in frame.
	var focus: Vector3 = center + lead * 0.6 + Vector3.UP * fish.body_length * 0.15
	if jump_weight > 0.0:
		# Rise gently to just above the water and tilt up toward the leap;
		# the fish may cross the frame, the camera does not chase it.
		var sw: float = jump_weight * jump_weight * (3.0 - 2.0 * jump_weight)
		target.y = lerpf(target.y, water_height + jump_rise, sw)
		var aw: float = air_weight * air_weight * (3.0 - 2.0 * air_weight)
		var up_to: float = minf(maxf(fish_pos.y, water_height + fish.get_jump_apex() * 0.5), water_height + 1.5)
		focus.y = lerpf(focus.y, up_to, jump_look_up * aw)
	# Off-centre fish: follow harder (the turn limit above also opens up).
	var urgency: float = smoothstep(0.4, 0.8, fish_frame_offset)
	# A leap is short: the rise must not lag behind it (the spring follower
	# still limits the acceleration, so this stays smooth).
	var pos_rate: float = lerpf(lerpf(3.5, 7.0, urgency), 9.0, jump_weight)
	return _smoothed_look(target, focus, delta, pos_rate, lerpf(7.0, 14.0, urgency))


## Up at the angler, looking down the bent rod and the tight line.
func _rod_pose(delta: float) -> Transform3D:
	var cam: Transform3D = surface_camera.global_transform
	var base: Vector3 = controller.rod.global_position if controller.rod != null else cam.origin
	var tip: Vector3 = controller.rod.get_tip_position() if controller.rod != null else cam.origin - cam.basis.z * 2.0
	var dir: Vector3 = tip - base
	dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 0.0001 else -cam.basis.z
	var side: Vector3 = dir.cross(Vector3.UP).normalized()
	# From the right of the rod and a little behind it: the whole bend and
	# the line leaving the tip are in view.
	var target: Vector3 = base.lerp(tip, 0.45) + side * 1.45 - dir * 0.55 + Vector3.UP * 0.3
	var line_end: Vector3 = controller.bobber.global_position if controller.bobber != null else tip + dir * 4.0
	var focus: Vector3 = base.lerp(tip, 0.7) + (line_end - tip).normalized() * 0.35
	return _smoothed_look(target, focus, delta, 4.0, 3.0)


## The landed fish, hanging from the line next to the jetty.
func _catch_pose(delta: float) -> Transform3D:
	var fish: FishAgent = _fight_fish if _fight_fish_valid() else null
	var center: Vector3 = fish.global_position if fish != null else controller.bobber.global_position
	var length: float = fish.body_length if fish != null else 0.3
	var view: Vector3 = population.catch_view_direction() if population != null else Vector3.BACK
	var target: Vector3 = center + view * (0.75 + length * 1.4) + Vector3.DOWN * length * 0.05
	target.y = maxf(target.y, water_height + 0.35)
	var focus: Vector3 = center + Vector3.UP * length * 0.12
	return _smoothed_look(target, focus, delta, 3.0, 5.0)


# ================================================================ helpers
func _orbit_point(center: Vector3, desired_orbit: float, dist: float, up: float, delta: float) -> Vector3:
	if not _pose_ready:
		# The bait shot used to keep circling round from where the dive came
		# from; with cuts it starts framed.
		_orbit = desired_orbit if shot != Shot.BAIT_FOCUS or instant_cuts else _orbit
	var diff: float = wrapf(desired_orbit - _orbit, -PI, PI)
	_orbit += clampf(diff, -orbit_speed * delta, orbit_speed * delta)
	var offset := Vector3(sin(_orbit), 0.0, cos(_orbit)) * dist
	return _keep_in_water(center + offset + Vector3.UP * up)


## Smoothly follows target / looks at focus (no snapping, no jitter).
func _smoothed_look(target: Vector3, focus: Vector3, delta: float, pos_rate: float, focus_rate: float) -> Transform3D:
	target = _keep_out_of_solids(target)
	if not _pose_ready:
		_pos = target
		_focus = focus
		_pose_ready = true
	_pos = _pos.lerp(target, 1.0 - exp(-pos_rate * delta))
	_focus = _focus.lerp(focus, 1.0 - exp(-focus_rate * delta))
	# Keep an underwater shot in the water (a shot aiming above it - rod,
	# catch, a fish jump - may rise through the surface).
	if _pos.y < water_height and target.y < water_height:
		_pos = _keep_in_water(_pos)
	var look_dir: Vector3 = _focus - _pos
	if look_dir.length_squared() < 0.0001:
		look_dir = Vector3.FORWARD
	return Transform3D(Basis.looking_at(look_dir, Vector3.UP), _pos)


## Keeps an underwater camera point inside the water: above the lake bed,
## below the surface and outside rocks and branches.
func _keep_in_water(p: Vector3) -> Vector3:
	if environment != null:
		for o in environment.get_obstacles():
			var c: Vector3 = o["center"]
			var r: float = float(o["radius"]) + 0.25
			var to: Vector3 = p - c
			if to.length_squared() < r * r and to.length_squared() > 0.000001:
				p = c + to.normalized() * r
		var floor_y: float = environment.get_height(p.x, p.z) + 0.25
		p.y = maxf(p.y, floor_y)
	p.y = minf(p.y, water_height - 0.15)
	return p


## Keeps a camera point out of solid things (jetty posts, planks...). Under
## water it is pushed sideways out of a post; above water it is lifted over.
func _keep_out_of_solids(p: Vector3) -> Vector3:
	for box in _solid_boxes:
		var grown: AABB = box.grow(0.25)
		if not grown.has_point(p):
			continue
		if p.y < water_height:
			# Smallest sideways way out (x or z).
			var out_x: float = (grown.position.x - p.x) if p.x - grown.position.x < grown.end.x - p.x else (grown.end.x - p.x)
			var out_z: float = (grown.position.z - p.z) if p.z - grown.position.z < grown.end.z - p.z else (grown.end.z - p.z)
			if absf(out_x) < absf(out_z):
				p.x += out_x
			else:
				p.z += out_z
		else:
			p.y = grown.end.y
	return p


## 0 = centred .. 1 = at the edge of the frame (more = outside / behind) for
## a fish seen from a camera transform with this vertical fov.
func _frame_offset(fish: FishAgent, cam: Transform3D, fov_deg: float) -> float:
	var worst: float = 0.0
	var tan_v: float = tan(deg_to_rad(fov_deg) * 0.5)
	var vp: Vector2 = get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(16, 9)
	var tan_h: float = tan_v * vp.x / maxf(vp.y, 1.0)
	for k in [-0.5, 0.5]:
		var local: Vector3 = cam.affine_inverse() * (fish.global_position + fish.heading * fish.body_length * k)
		var depth: float = -local.z
		if depth <= 0.05:
			return 2.0
		worst = maxf(worst, maxf(absf(local.x) / (depth * tan_h), absf(local.y) / (depth * tan_v)))
	return worst


## World boxes of every mesh under a node (each post and plank on its own).
static func _world_aabbs(node: Node3D) -> Array[AABB]:
	var boxes: Array[AABB] = []
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		boxes.append(mi.global_transform * mi.get_aabb())
	return boxes


## Of two orbit angles, the one nearer the camera's current angle (so the
## camera does not swing to the far side when a fish turns).
func _closest_angle(a: float, b: float) -> float:
	return a if absf(wrapf(a - _orbit, -PI, PI)) <= absf(wrapf(b - _orbit, -PI, PI)) else b


func _bite_fish() -> FishAgent:
	if population != null and population.engaged != null and population.engaged.visible:
		return population.engaged
	return null


func _fight_fish_valid() -> bool:
	return _fight_fish != null and is_instance_valid(_fight_fish)


## Switches fog, light, particles and sound when the camera crosses the surface.
func _update_look(delta: float) -> void:
	var cam_active: bool = underwater_camera != null and underwater_camera.current
	var below: bool = cam_active and underwater_camera.global_position.y < water_height - 0.02
	if below != is_underwater:
		is_underwater = below
		underwater_camera.environment = underwater_look if below else null
		# Underwater-only effects (layer 2) are hidden while the camera is above water.
		underwater_camera.set_cull_mask_value(2, below)
		underwater_camera.set_cull_mask_value(3, not below)  # surface ripples
		if day_lighting != null:
			day_lighting.set_underwater(below)
		elif sun != null:
			sun.light_color = underwater_sun_color if below else _sun_color
			sun.light_energy = underwater_sun_energy if below else _sun_energy
		if audio != null:
			audio.set_underwater(below)
		_flash_screen(Color(0.75, 0.9, 0.95, 0.45) if below else Color(0.85, 0.95, 1.0, 0.3))
		if below:
			_burst_bubbles(underwater_camera.global_position + (-underwater_camera.global_basis.z) * 0.6, 40)
		view_changed.emit(below)
	if _dust != null:
		_dust.emitting = is_underwater
		if is_underwater:
			_dust.global_position = underwater_camera.global_position
	if _vignette != null:
		_vignette.modulate.a = move_toward(_vignette.modulate.a, 1.0 if is_underwater else 0.0, delta * 3.0)


# ================================================================ events
func _on_fish_bit(_fish: FishData) -> void:
	if shot == Shot.BAIT_FOCUS and mode == Mode.UNDERWATER:
		_shake = 0.04
		_fov_kick = -9.0
		_burst_bubbles(bait.get_bait_position(), 30)
	if shot == Shot.BAIT_FOCUS and _bite_fish() != null:
		set_shot(Shot.FISH_FOCUS, 0.6)


func _on_fish_hooked(_fish: FishData) -> void:
	_fish_prev_ok = false
	_fish_vel = Vector3.ZERO
	_anchor_ok = false
	_fight_fish = null
	if population != null and population.is_active() and population.engaged != null:
		_fight_fish = population.engaged
	_catch_pending = _fight_fish != null
	_fight_underwater = false
	_pov_for_danger = false
	if fight_first_person:
		set_shot(Shot.FIGHT_POV, 0.0)
	elif _fight_fish != null and prefer_underwater:
		set_shot(Shot.FISH_FOCUS, fight_blend_time)
	else:
		rise()


func _on_fish_caught(_fish: FishData, _size: float) -> void:
	if _fight_fish_valid():
		set_shot(Shot.CATCH_CAMERA, 1.0)
		if audio != null:
			audio.play("splash")  # the fish leaves the water
	else:
		_finish_catch()


func _on_fish_escaped(_fish: FishData, _reason: String) -> void:
	_finish_catch()
	_fight_fish = null
	rise()


func _finish_catch() -> void:
	if _catch_pending:
		_catch_pending = false
		catch_sequence_finished.emit()


func _on_state_changed(state: FishingController.State) -> void:
	if state in [FishingController.State.IDLE, FishingController.State.CHARGING]:
		_finish_catch()
		_fight_fish = null
		_reset_eye()
		rise()


# ================================================================ first person (0.9.2)
## Where the eye looks during the fight: the fish (also in the air), or the
## line's water entry when there is no AI fish.
func _pov_target() -> Vector3:
	if _fight_fish_valid() and _fight_fish.visible:
		return _fight_fish.global_position
	if controller != null and controller.state == FishingController.State.REELING:
		return controller.get_line_entry_point()
	return bait.get_bait_position() if bait != null else Vector3.ZERO


## Yaw / pitch (radians, in the rig's frame) that put the target where the
## view wants it (a little above the middle).
func _eye_angles_to(target: Vector3) -> Vector2:
	var parent := surface_camera.get_parent() as Node3D
	var pb: Basis = parent.global_basis.orthonormalized() if parent != null else Basis.IDENTITY
	var local: Vector3 = pb.inverse() * (target - surface_camera.global_position)
	var flat: float = Vector2(local.x, local.z).length()
	var yaw: float = atan2(-local.x, -local.z)
	var pitch: float = atan2(local.y, maxf(flat, 0.001)) - deg_to_rad(pov_fish_above_center)
	return Vector2(yaw, pitch)


## Half the horizontal field of view (radians) at the current screen shape.
func _half_hfov() -> float:
	var vp := surface_camera.get_viewport() if surface_camera != null else null
	var size: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(16, 9)
	var aspect: float = size.x / maxf(size.y, 1.0)
	return atan(tan(deg_to_rad(surface_camera.fov) * 0.5) * aspect)


## Turns the eye (with the rod and hands on it) toward the fish. snap: put
## it in frame at once (a cut); otherwise only once the fish leaves the
## dead zone, at a limited speed, always level.
func _aim_eye_at_fish(snap: bool) -> void:
	if surface_camera == null:
		return
	var want: Vector2 = _eye_angles_to(_pov_target())
	if snap:
		_eye_yaw = want.x
		_eye_pitch = clampf(want.y, deg_to_rad(pov_pitch_limits.x), deg_to_rad(pov_pitch_limits.y))
		_eye_yaw_vel = 0.0
		_eye_pitch_vel = 0.0
	_apply_eye()


func _update_eye(delta: float) -> void:
	if surface_camera == null or delta <= 0.0:
		return
	var want: Vector2 = _eye_angles_to(_pov_target())
	var dead: float = minf(deg_to_rad(pov_dead_zone_degrees), _half_hfov() * 0.5)
	var dy: float = wrapf(want.x - _eye_yaw, -PI, PI)
	# Only the part outside the dead zone is turned toward.
	var yaw_err: float = signf(dy) * maxf(0.0, absf(dy) - dead)
	var pitch_goal: float = clampf(want.y, deg_to_rad(pov_pitch_limits.x), deg_to_rad(pov_pitch_limits.y))
	var dp: float = pitch_goal - _eye_pitch
	var pitch_err: float = signf(dp) * maxf(0.0, absf(dp) - deg_to_rad(pov_pitch_dead_zone))
	var max_speed: float = deg_to_rad(pov_turn_speed)
	var k: float = minf(1.0, pov_turn_response * delta)
	_eye_yaw_vel = lerpf(_eye_yaw_vel, clampf(yaw_err * pov_turn_response * 1.5, -max_speed, max_speed), k)
	_eye_pitch_vel = lerpf(_eye_pitch_vel, clampf(pitch_err * pov_turn_response * 1.5, -max_speed, max_speed), k)
	_eye_yaw += _eye_yaw_vel * delta
	_eye_pitch = clampf(_eye_pitch + _eye_pitch_vel * delta, deg_to_rad(pov_pitch_limits.x), deg_to_rad(pov_pitch_limits.y))
	_apply_eye()


func _apply_eye() -> void:
	surface_camera.rotation = Vector3(_eye_pitch, _eye_yaw, 0.0)


## Back to the casting view (the aim turns the rig, not the eye).
func _reset_eye() -> void:
	if surface_camera == null:
		return
	_eye_yaw = _eye_rest.y
	_eye_pitch = _eye_rest.x
	_eye_yaw_vel = 0.0
	_eye_pitch_vel = 0.0
	surface_camera.rotation = _eye_rest


# ================================================================ effects
func _build_effects() -> void:
	# Floating particles (suspended silt) around the underwater camera.
	_dust = CPUParticles3D.new()
	_dust.name = "SuspendedParticles"
	_dust.amount = 260
	_dust.lifetime = 9.0
	_dust.preprocess = 9.0
	_dust.local_coords = false
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(3.0, 1.6, 3.0)
	_dust.direction = Vector3(0.3, 0.2, 0.1)
	_dust.spread = 180.0
	_dust.initial_velocity_min = 0.01
	_dust.initial_velocity_max = 0.05
	_dust.gravity = Vector3(0.02, -0.01, 0.01)
	_dust.scale_amount_min = 0.4
	_dust.scale_amount_max = 1.3
	var dot := SphereMesh.new()
	dot.radius = 0.004
	dot.height = 0.008
	dot.radial_segments = 4
	dot.rings = 2
	var dust_mat := StandardMaterial3D.new()
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.albedo_color = Color(0.75, 0.85, 0.75, 0.45)
	dot.material = dust_mat
	_dust.mesh = dot
	_dust.layers = 2
	_dust.emitting = false
	add_child(_dust)

	_bubbles = CPUParticles3D.new()
	_bubbles.name = "Bubbles"
	_bubbles.amount = 48
	_bubbles.lifetime = 2.2
	_bubbles.one_shot = true
	_bubbles.explosiveness = 0.85
	_bubbles.local_coords = false
	_bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_bubbles.emission_sphere_radius = 0.15
	_bubbles.direction = Vector3.UP
	_bubbles.spread = 25.0
	_bubbles.initial_velocity_min = 0.3
	_bubbles.initial_velocity_max = 0.8
	_bubbles.gravity = Vector3(0.0, 0.6, 0.0)
	_bubbles.scale_amount_min = 0.4
	_bubbles.scale_amount_max = 1.4
	var bubble := SphereMesh.new()
	bubble.radius = 0.008
	bubble.height = 0.016
	bubble.radial_segments = 8
	bubble.rings = 4
	var bubble_mat := StandardMaterial3D.new()
	bubble_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bubble_mat.albedo_color = Color(0.85, 0.95, 1.0, 0.35)
	bubble_mat.roughness = 0.05
	bubble_mat.metallic_specular = 1.0
	bubble_mat.rim_enabled = true
	bubble.material = bubble_mat
	_bubbles.mesh = bubble
	_bubbles.layers = 2
	_bubbles.emitting = false
	add_child(_bubbles)

	_overlay = CanvasLayer.new()
	_overlay.name = "UnderwaterOverlay"
	_overlay.layer = 0
	add_child(_overlay)
	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vmat := ShaderMaterial.new()
	vmat.shader = load("res://assets/shaders/underwater_vignette.gdshader")
	_vignette.material = vmat
	_vignette.modulate.a = 0.0
	_overlay.add_child(_vignette)
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(1, 1, 1, 0)
	_overlay.add_child(_flash)


func _burst_bubbles(at: Vector3, amount: int) -> void:
	if _bubbles == null:
		return
	_bubbles.global_position = at
	_bubbles.amount = amount
	_bubbles.restart()
	_bubbles.emitting = true
	if audio != null:
		audio.play("bubbles")


func _flash_screen(color: Color) -> void:
	if _flash == null:
		return
	_flash.color = color
	var tween := _flash.create_tween()
	tween.tween_property(_flash, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)


# ================================================================ math
static func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


static func _bezier(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var u: float = 1.0 - t
	return p0 * u * u * u + p1 * 3.0 * u * u * t + p2 * 3.0 * u * t * t + p3 * t * t * t
