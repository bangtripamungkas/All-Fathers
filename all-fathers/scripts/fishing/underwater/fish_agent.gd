class_name FishAgent
extends Node3D
## One swimming fish: its behaviour states, steering and animation.
##
##   IDLE / WANDERING  - swims around on its own
##   DETECTING         - has noticed the bait, decides whether it cares
##   APPROACHING       - swims to the bait
##   INSPECTING        - hovers at the bait, may nudge it (nibble), then
##                       bites, backs off to look again, or leaves
##   BITING            - takes the bait (triggers the controller's bite)
##   ESCAPING          - swims away (lost interest, spooked, or broke free)
##   HOOKED            - fighting on the line while the player reels
##   CAUGHT            - landed; hidden until the population respawns it
##   WATCHING          - (0.6) interested, but another fish is at the bait:
##                       circles nearby at its own spot, waits its turn,
##                       may push in or snatch the bait, or lose interest
##   STRIKING          - (0.7) decided to attack: coils back a moment (tail
##                       flick), then darts at the bait mouth open; when
##                       its mouth reaches it -> BITING (holds the bait)
##
## 0.7 behaviour sequence (design names -> states):
##   WANDER  = IDLE / WANDERING    NOTICE = DETECTING   FOLLOW = APPROACHING
##   INSPECT = INSPECTING (may circle / hesitate / retreat, reacts to the
##             presentation every FishingConfig.inspect_check_interval)
##   STRIKE  = STRIKING            BITE   = BITING      HOOKED = HOOKED
##
## The FishPopulation creates agents and makes the decisions that involve
## other fish or the fishing controller (who gets the bait, bite timing).

enum State { IDLE, WANDERING, DETECTING, APPROACHING, INSPECTING, BITING, ESCAPING, HOOKED, CAUGHT, WATCHING, STRIKING }
const STATE_NAMES: Array[String] = ["Idle", "Wandering", "Detecting", "Approaching", "Inspecting",
		"Biting", "Escaping", "Hooked", "Caught", "Watching", "Striking"]

signal state_changed(agent: FishAgent, state: State)

var data: FishData
var population: FishPopulation
var model: FishModel
var state: State = State.WANDERING
## Size of this individual, in centimeters (also the size if it is caught).
var size_cm: float = 30.0
## Length of this individual, in meters.
var body_length: float = 0.3
var heading: Vector3 = Vector3.FORWARD
var speed: float = 0.0
var target_speed: float = 0.0
var target_point: Vector3
## Sent by the population to make sure a bite happens in time.
var forced: bool = false
var inspections: int = 0
var ignore_timer: float = 0.0
## True once its mouth has the bait.
var has_bait: bool = false

# Personality: every fish moves a little differently.
var speed_factor: float = 1.0
var boldness: float = 1.0
## 0 = smallest of its species, 1 = largest (see FishData size classes).
var size_ratio: float = 0.5
## Time-of-day activity of its species (set by the population; 1 = normal).
var activity: float = 1.0
## Hidden because few of its kind are around at this time of day.
var away: bool = false
## Swimming off to leave the lake area (time of day); hidden once out of sight.
var leaving: bool = false
var size_class: int = FishData.SizeClass.MEDIUM
## Individual plumpness (1 = normal); also makes it a little heavier.
var girth: float = 1.0
# Surface breach (a sub-phase of HOOKED, see start_jump).
var _jumping: bool = false
var _jump_t: float = 0.0
var _jump_phase: int = -1
var _jump_rise: float = 0.5
var _jump_air: float = 0.6
var _jump_dive: float = 0.6
var _jump_settle: float = 0.7
var _jump_g: float = 8.0
var _jump_p0: Vector3
var _jump_v0: Vector3
var _jump_exit: Vector3
var _jump_vexit: Vector3
var _jump_land: Vector3
var _jump_vland: Vector3
var _jump_end: Vector3
var _jump_dir: Vector3 = Vector3.FORWARD
var _jump_spin: float = 0.0
## Sent toward the bait by the population (a little more curious).
var attracted: bool = false
var _beat_scale: float = 1.0
var _turn_scale: float = 1.0
var perception: float = 1.0
var _noise_phase: float = 0.0
var _noise_rate: float = 0.3

var _state_time: float = 0.0
var _state_duration: float = 2.0
var _turn: float = 0.0
var _previous_speed: float = 0.0
var _accel_boost: float = 0.0
var _mouth_open: float = 0.0
var _retreat_time: float = 0.0
var _nudge_time: float = 0.0
var _nudges_left: int = 0
var _nudging: bool = false
var _escape_speed: float = 0.0
var _surge: Vector3 = Vector3.ZERO
var _thrash_phase: float = 0.0
# 0.9.1 fight motion: depth below the surface (dives on runs and sulks,
# rises when tired / nearly landed), head-shake while reeled in (0..1), and
# the run side last seen (a change = a turn burst).
var _fight_depth: float = 0.55
var _head_shake: float = 0.0
var _seen_run_side: float = 0.0
var _lift_from: Vector3
var _lift_t: float = 0.0
# WATCHING: its own spot around the bait, slowly circling.
var _slot_angle: float = 0.0
var _slot_radius: float = 1.0
var _slot_drift: float = 0.1
var _watch_timer: float = 0.0
var _watch_until: float = 10.0
## Seconds it stays to look around after another fish took the bait.
var _linger: float = 0.0
## Darting in to steal the bait.
var _snatching: bool = false
## Seconds to the next appeal check while inspecting.
var _react_timer: float = 0.5
## Sideways angle of a hesitation retreat (it circles while backing off).
var _circle_angle: float = 0.0


func setup(fish: FishData, owner_population: FishPopulation, rng: RandomNumberGenerator) -> void:
	data = fish
	population = owner_population
	name = "%s_%d" % [String(fish.id), get_index()]
	_steer_wait = get_index() % 4  # far fish spread their updates over the frames
	_personality = rng.randf_range(0.82, 1.18)
	_boldness_base = rng.randf_range(0.6, 1.4)
	perception = rng.randf_range(0.75, 1.25)
	_noise_phase = rng.randf() * TAU
	_noise_rate = rng.randf_range(0.15, 0.45)
	girth = rng.randf_range(0.95, 1.06)
	if fish.model_scene != null:
		model = fish.model_scene.instantiate() as FishModel
		if model != null:
			model.autoplay = false
			model.driven = true
			add_child(model)
			_set_draw_distance(DRAW_DISTANCE)
	apply_size(fish.roll_size_cm(population.spawn_size_bias(fish) if population != null else PackedFloat32Array()))
	heading = Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized()
	speed = fish.cruise_speed * 0.5
	_set_state(State.WANDERING, 0.0)
	target_point = population.random_swim_point(self)


var _personality: float = 1.0
var _boldness_base: float = 1.0
# 1.0.1: cached steering forces for far fish (see _steer).
var _social: Vector3 = Vector3.ZERO
var _steer_wait: int = 0
## Fish models are not drawn beyond this distance (m) unless hooked or
## landed; the murky water hides them long before (1.0.1, performance).
const DRAW_DISTANCE := 32.0


## Gives this fish a new size (cm): body, model scale and proportions, and
## the size-dependent behaviour all follow. Used at spawn, and when the fish
## is brought in out of sight for a cast (sizes then follow cast distance).
func apply_size(new_size_cm: float) -> void:
	size_cm = new_size_cm
	body_length = size_cm / 100.0
	size_ratio = data.get_size_ratio(size_cm)
	size_class = data.get_size_class(size_cm)
	# Size shapes behaviour: big fish cruise a little faster with slower tail
	# beats, turn wider and are warier; small ones are quick and bold.
	speed_factor = _personality * lerpf(0.92, 1.1, size_ratio)
	boldness = _boldness_base * lerpf(1.15, 0.8, size_ratio)
	_beat_scale = lerpf(1.15, 0.85, size_ratio)
	_turn_scale = lerpf(1.12, 0.85, size_ratio)
	if model != null:
		# Not just scaled up: bigger fish get deeper, thicker bodies, a heavier
		# tail and bigger fins; each individual is a little plumper or slimmer.
		model.scale = data.get_body_scale(size_cm) * Vector3(girth, girth, 1.0)
		model.set_size_morph(data.get_size_morph(size_cm))


## Interested in the bait (going for it, at it, or waiting nearby).
func is_interested() -> bool:
	return state in [State.APPROACHING, State.INSPECTING, State.STRIKING, State.BITING, State.WATCHING]


func is_available() -> bool:
	return state in [State.IDLE, State.WANDERING, State.ESCAPING, State.DETECTING]


func is_engaged() -> bool:
	return state in [State.APPROACHING, State.INSPECTING, State.STRIKING, State.BITING, State.HOOKED]


func get_mouth_position() -> Vector3:
	if model != null:
		return model.get_mouth_position()
	return global_position + heading * body_length * 0.5


func state_name() -> String:
	return STATE_NAMES[state]


# ------------------------------------------------------------------ commands
## Swim toward the bait (called by the population once it may have it).
func approach() -> void:
	inspections = 0
	_retreat_time = 0.0
	_set_state(State.APPROACHING, 0.0)


## Interested, but another fish is at the bait: wait nearby at its own spot.
func watch(slot_angle: float, radius: float, duration: float) -> void:
	_slot_angle = slot_angle
	_slot_radius = radius
	_slot_drift = randf_range(0.06, 0.2) * (1.0 if randf() < 0.5 else -1.0)
	_watch_timer = randf_range(0.8, 1.8)
	_watch_until = duration
	_snatching = false
	_set_state(State.WATCHING, 0.0)


## Another fish took the bait: stay a moment to look, then go.
func linger(seconds: float) -> void:
	_linger = seconds
	if state != State.WATCHING:
		_set_state(State.WATCHING, 0.0)


## Darts in and grabs the bait (it pushed past the fish inspecting it):
## a strike with no coil.
func snatch() -> void:
	_snatching = true
	_accel_boost = 1.0
	inspections = 0
	_set_state(State.STRIKING, 0.0)


## Attack the bait: a short coil back, then the dart (STRIKING).
func strike() -> void:
	var coil: Vector2 = population.controller.config.strike_coil_time if population.controller != null else Vector2(0.2, 0.3)
	_snatching = false
	_set_state(State.STRIKING, randf_range(coil.x, coil.y))


## Lose interest or get scared and swim off. spooked = fast getaway.
func leave(spooked: bool, cooldown: float = -1.0) -> void:
	has_bait = false
	forced = false
	attracted = false
	_snatching = false
	_linger = 0.0
	ignore_timer = cooldown if cooldown >= 0.0 else data.ignore_cooldown * randf_range(0.7, 1.3)
	var away: Vector3 = global_position - population.bait_position()
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = -heading
	away = away.normalized()
	# Near the edge of the lake the straight-away spot can be clamped right
	# next to the fish: try a few directions and keep the farthest.
	var best_d: float = -1.0
	for i in 6:
		var dir: Vector3 = away.rotated(Vector3.UP, randf_range(-0.7, 0.7) + (i / 2) * 0.9 * (1 if i % 2 == 0 else -1))
		var spot: Vector3 = population.clamp_to_area(global_position + dir * randf_range(6.0, 11.0), self)
		var d: float = spot.distance_to(global_position)
		if d > best_d:
			best_d = d
			target_point = spot
		if d > 4.0:
			break
	_escape_speed = data.burst_speed if spooked else data.cruise_speed * 1.1
	if spooked:
		_accel_boost = 1.0
	_set_state(State.ESCAPING, 0.0)


func hook() -> void:
	has_bait = true
	_fight_depth = clampf(population.water_height - global_position.y, 0.3, 2.5)
	_head_shake = 0.0
	_seen_run_side = 0.0
	_set_state(State.HOOKED, 0.0)


## A sudden run while hooked.
## Adds to a surge still in progress (e.g. the swim back after a jump)
## instead of replacing it, which made the fish snap to a new spot.
func surge() -> void:
	# 0.9.1: a burst in the direction it fights (away and to its run side),
	# often diving; stronger fish lunge farther, a sulking fish only twitches.
	var c: FishingController = population.controller
	var away: Vector3 = population.away_from_shore()
	var dir := Vector3(randf_range(-1.0, 1.0), randf_range(-0.3, 0.1), randf_range(-1.0, -0.2))
	var reach: float = 1.5
	if c != null:
		var side: Vector3 = c.get_line_side_vector()
		dir = away * randf_range(0.3, 0.9) + side * c.get_run_side() * randf_range(0.4, 1.2) \
				+ Vector3(0.0, randf_range(-0.4, 0.05), 0.0)
		reach = lerpf(1.4, 2.4, c.fish_strength) * (0.45 if c.is_fish_sulking() else 1.0)
	var lunge: Vector3 = dir.normalized() * body_length * reach
	_surge = (_surge + lunge).limit_length(maxf(_surge.length(), lunge.length()))
	_accel_boost = 1.0


## Landed: lifted out of the water, it hangs from the line by its mouth
## (the catch shot) until the population puts it away.
func caught() -> void:
	forced = false
	has_bait = true
	_lift_from = global_position
	_lift_t = 0.0
	_set_state(State.CAUGHT, 0.0)


## Removes a landed fish from the lake (after the catch shot).
func put_away() -> void:
	has_bait = false
	visible = false


func respawn(at: Vector3) -> void:
	global_position = at
	visible = true
	speed = data.cruise_speed * 0.5
	ignore_timer = data.ignore_cooldown
	target_point = population.random_swim_point(self)
	_set_state(State.WANDERING, 0.0)


## Instantly move (used to bring fish closer to where the bait landed).
func teleport(at: Vector3, face: Vector3) -> void:
	global_position = at
	face.y = 0.0
	if face.length_squared() > 0.001:
		heading = face.normalized()
	target_point = population.random_swim_point(self)


# ------------------------------------------------------------------ update
func _process(delta: float) -> void:
	if population == null:
		return
	if state == State.CAUGHT:
		if visible:
			_update_caught(delta)
		return
	if not visible:
		return  # not in the lake right now
	_state_time += delta
	ignore_timer = maxf(0.0, ignore_timer - delta)
	var goal: Vector3 = heading
	var mouth_target: float = 0.08 + 0.06 * sin(_state_time * 3.0)  # breathing

	match state:
		State.IDLE:
			target_speed = data.cruise_speed * 0.12
			goal = heading.rotated(Vector3.UP, sin(_state_time * 0.7 + _noise_phase) * 0.6)
			if _state_time > _state_duration:
				target_point = population.random_swim_point(self)
				_set_state(State.WANDERING, 0.0)
			_check_bait()
		State.WANDERING:
			var to_target: Vector3 = target_point - global_position
			goal = to_target
			# Sluggish when inactive at this time of day, lively when active.
			target_speed = data.cruise_speed * speed_factor * lerpf(0.65, 1.15, clampf(activity / 1.5, 0.0, 1.0))
			if to_target.length() < maxf(body_length * 2.0, 0.6):
				if randf() < clampf(0.45 * (1.6 - activity), 0.1, 0.8) and data.schooling < 0.5:
					_set_state(State.IDLE, randf_range(1.0, 4.0))
				else:
					target_point = population.random_swim_point(self)
			_check_bait()
		State.DETECTING:
			# Slow down and turn to look at the bait, then decide.
			goal = population.bait_position() - global_position
			target_speed = data.cruise_speed * 0.15
			if not population.bait_available():
				_set_state(State.WANDERING, 0.0)
			elif _state_time > _state_duration:
				population.decide_interest(self)
		State.APPROACHING:
			if not population.bait_available():
				leave(false)
			else:
				var spot := _inspect_point()
				if _retreat_time > 0.0:
					# Hesitating: backs off at an angle, circling the bait.
					_retreat_time -= delta
					spot -= _bait_direction().rotated(Vector3.UP, _circle_angle) * (body_length * 1.5 + 0.4)
				var to_spot: Vector3 = spot - global_position
				var dist: float = to_spot.length()
				goal = to_spot if dist > body_length * 0.6 else population.bait_position() - global_position
				# Swims to food with purpose, slowing down for the last meter.
				# 0.8: a moving bait (retrieved lure) is chased harder by fish
				# that like movement, and can be inspected from just behind.
				var bait_moving: bool = population.is_bait_moving()
				var chase: float = 1.0 + (clampf(data.moving_bait_interest - 0.5, 0.0, 1.0) * 0.6 if bait_moving else 0.0)
				target_speed = clampf(dist * 0.9, data.cruise_speed * 0.12, data.cruise_speed * 1.8 * speed_factor * chase)
				mouth_target = 0.15
				if _state_time > 25.0:
					population.release_bait(self)
					leave(false)
				var reach: float = maxf(0.06, body_length * 0.25)
				if bait_moving:
					reach = maxf(reach, body_length * 0.6 + 0.15)
				if _retreat_time <= 0.0 and dist < reach:
					_nudges_left = randi_range(0, 2)
					_nudge_time = randf_range(0.6, 1.2)
					_react_timer = randf_range(0.3, 0.6)
					_set_state(State.INSPECTING, randf_range(data.inspect_time.x, data.inspect_time.y))
		State.INSPECTING:
			_update_inspecting(delta)
			goal = population.bait_position() - global_position
			mouth_target = 0.25 + 0.15 * sin(_state_time * 4.0)
		State.STRIKING:
			var strike_out: Array = _update_striking(delta)
			if state != State.STRIKING:
				return
			goal = strike_out[0]
			target_speed = strike_out[1]
			mouth_target = strike_out[2]
		State.BITING:
			var mouth := get_mouth_position()
			var bait := population.bait_position()
			if has_bait:
				# Holding the bait: pull away slowly, waiting to be hooked.
				goal = -_bait_direction() + Vector3(0.0, -0.2, 0.0)
				target_speed = data.cruise_speed * 0.35
				mouth_target = 0.2
			else:
				goal = bait - global_position
				target_speed = data.burst_speed * (0.9 if _snatching else 0.55)
				mouth_target = 1.0
				if mouth.distance_to(bait) < maxf(0.035, body_length * 0.1):
					has_bait = population.report_bite(self)
					if not has_bait:
						leave(true)
		State.ESCAPING:
			goal = target_point - global_position
			target_speed = _escape_speed
			_escape_speed = move_toward(_escape_speed, data.cruise_speed * speed_factor, delta * 0.4)
			if (goal.length() < 1.0 and _state_time > 2.0) or _state_time > 8.0:
				target_point = population.random_swim_point(self)
				_set_state(State.WANDERING, 0.0)
		State.WATCHING:
			var watched := _update_watching(delta)
			goal = watched[0]
			target_speed = watched[1]
			mouth_target = 0.12
		State.HOOKED:
			_update_hooked(delta)
			return

	_steer(delta, goal)
	_animate(delta, mouth_target)


func _check_bait() -> void:
	if ignore_timer > 0.0 or not population.bait_available():
		return
	var range_m: float = data.detection_radius * perception * population.detection_scale()
	if global_position.distance_to(population.bait_position()) < range_m:
		population.notice(self)
		_set_state(State.DETECTING, randf_range(0.4, 1.1))


## Waits near the bait at its own spot: [goal direction, speed].
func _update_watching(delta: float) -> Array:
	if _linger > 0.0:
		_linger -= delta
		if _linger <= 0.0:
			population.stop_watching(self)
			leave(false)
			return [heading, speed]
	elif not population.bait_available():
		population.stop_watching(self)
		leave(false)
		return [heading, speed]
	_slot_angle += _slot_drift * delta
	var spot: Vector3 = population.watch_point(self, _slot_angle, _slot_radius)
	var to_spot: Vector3 = spot - global_position
	var dist: float = to_spot.length()
	var goal: Vector3 = to_spot
	var spd: float = clampf(dist * 0.8, data.cruise_speed * 0.1, data.cruise_speed * 1.3 * speed_factor)
	if dist < 0.35:
		# At its spot: hover and keep an eye on the bait.
		goal = population.watch_focus() - global_position
		spd = data.cruise_speed * 0.08
	if _linger <= 0.0:
		_watch_timer -= delta
		if _watch_timer <= 0.0:
			_watch_timer = randf_range(1.2, 2.6)
			population.decide_watcher(self, _state_time >= _watch_until)
	return [goal, spd]


func get_slot_angle() -> float:
	return _slot_angle


## STRIKING: [goal direction, speed, mouth]. Coil (a short back-off with a
## tail flick) for _state_duration, then a dart at the bait; the bite
## happens when the mouth reaches it.
func _update_striking(delta: float) -> Array:
	if not population.bait_available():
		population.release_bait(self)
		leave(true)
		return [heading, speed, 0.1]
	var bait := population.bait_position()
	if _state_time < _state_duration:
		var coil_spot: Vector3 = _inspect_point() - _bait_direction() * body_length * 0.35
		global_position += (coil_spot - global_position) * minf(1.0, delta * 6.0)
		_accel_boost = 1.0  # visible tail flick
		return [bait - global_position, 0.02, 0.35]
	if _state_time > _state_duration + 3.0:
		population.release_bait(self)
		leave(true)  # missed it (bait moved away): darts off
		return [heading, speed, 0.1]
	if get_mouth_position().distance_to(bait) < maxf(0.035, body_length * 0.1):
		has_bait = population.report_bite(self)
		if has_bait:
			_set_state(State.BITING, 0.0)
		else:
			leave(true)
		return [heading, speed, 1.0]
	_accel_boost = 1.0
	return [bait - global_position, data.burst_speed * (0.9 if _snatching else 0.75), 1.0]


func _update_inspecting(delta: float) -> void:
	if not population.bait_available():
		leave(true)
		return
	var spot := _inspect_point()
	# Hover in place with small hesitant movements.
	var sway := sin(_state_time * 1.7 + _noise_phase) * 0.03
	if _nudging:
		spot = population.bait_position() - _bait_direction() * body_length * 0.45
	spot += _bait_direction() * sway
	var to_spot: Vector3 = spot - global_position
	global_position += to_spot * minf(1.0, delta * (5.0 if _nudging else 2.0))
	target_speed = 0.02
	_nudge_time -= delta
	if _nudge_time <= 0.0:
		if _nudging:
			_nudging = false
			_nudge_time = randf_range(0.6, 1.2)
		elif _nudges_left > 0:
			_nudges_left -= 1
			_nudging = true
			_nudge_time = 0.25
			population.report_nibble(self)
	# Reacts to the presentation while it looks (0.7).
	_react_timer -= delta
	if _react_timer <= 0.0 and not _nudging:
		_react_timer = population.controller.config.inspect_check_interval if population.controller != null else 0.5
		match population.react_during_inspection(self):
			"strike":
				strike()
				return
			"spook":
				leave(true)
				return
	if _state_time > _state_duration and not _nudging:
		match population.decide_after_inspection(self):
			"strike", "bite":
				strike()
			"hesitate":
				inspections += 1
				_retreat_time = randf_range(0.8, 1.6)
				_circle_angle = randf_range(0.5, 1.3) * (1.0 if randf() < 0.5 else -1.0)
				_set_state(State.APPROACHING, 0.0)
			_:
				population.release_bait(self)
				leave(false)


# ------------------------------------------------------------- surface breach
## Leap out of the water (only while hooked). Returns the phase durations
## {"rise", "air", "dive"} in seconds, or {} if it cannot jump now. The fish
## stays HOOKED the whole time (is_jumping() tells the jump apart).
## 0.9.2: across (optional) turns the leap toward that direction by its
## length (0..1), e.g. across the angler's view. A fish already close under
## the surface leaps sooner and a little lower. The leap itself never frees
## the fish: the line and hook rules decide that.
func start_jump(apex_height: float, gravity: float = 8.0, across: Vector3 = Vector3.ZERO) -> Dictionary:
	if state != State.HOOKED or _jumping or not visible:
		return {}
	var water: float = population.water_height if population != null else 0.0
	var p0: Vector3 = global_position
	var depth: float = maxf(water - p0.y, 0.05)
	var dir := Vector3(heading.x, 0.0, heading.z)
	if dir.length_squared() < 0.0001:
		dir = population.away_from_shore() if population != null else Vector3.FORWARD
	dir = dir.normalized()
	var spread: float = 0.7
	across.y = 0.0
	if across.length_squared() > 0.0001:
		var mixed: Vector3 = dir.lerp(across.normalized(), clampf(across.length(), 0.0, 1.0))
		if mixed.length_squared() > 0.01:
			dir = mixed.normalized()
			spread = 0.35
	dir = dir.rotated(Vector3.UP, randf_range(-spread, spread))
	var shallow: bool = depth < 0.4
	if shallow:
		apex_height *= 0.8
	_jump_g = maxf(gravity, 1.0)
	var vy: float = sqrt(2.0 * _jump_g * maxf(apex_height, 0.05))
	var vh: float = 0.7 + body_length * 1.1
	_jump_rise = clampf(0.3 + depth * 0.3, 0.28 if shallow else 0.35, 0.9)
	_jump_air = 2.0 * vy / _jump_g
	_jump_dive = 0.6
	_jump_settle = 0.7
	_jump_p0 = p0
	_jump_v0 = heading * maxf(speed, 0.2)
	_jump_exit = Vector3(p0.x, water, p0.z) + dir * (depth * 0.5 + body_length * 0.3)
	_jump_vexit = dir * vh + Vector3.UP * vy
	_jump_land = _jump_exit + dir * vh * _jump_air
	_jump_vland = dir * vh + Vector3.DOWN * vy
	_jump_end = _jump_land + dir * 0.45 + Vector3.DOWN * (0.45 + body_length * 0.6)
	_jump_dir = dir
	_jump_spin = randf_range(-1.0, 1.0)
	_jump_t = 0.0
	_jump_phase = 0
	_jumping = true
	return {"rise": _jump_rise, "air": _jump_air, "dive": _jump_dive}


func is_jumping() -> bool:
	return _jumping


## Height of the current leap above the water (m), 0 when not jumping.
func get_jump_apex() -> float:
	return (_jump_vexit.y * _jump_vexit.y) / (2.0 * _jump_g) if _jumping else 0.0


## 0 rising to the surface, 1 in the air, 2 diving back, 3 settling.
func get_jump_phase() -> int:
	return _jump_phase if _jumping else -1


## Under the jump, at the depth it started from (what the camera follows).
func get_jump_ground_point() -> Vector3:
	var mid: Vector3 = (_jump_exit + _jump_land) * 0.5
	return Vector3(mid.x, _jump_p0.y, mid.z)


func _update_jump(delta: float) -> void:
	_jump_t += delta
	var t: float = _jump_t
	var pos: Vector3
	var vel: Vector3
	var tail_f: float = data.tail_beat_frequency * _beat_scale
	if t < _jump_rise:
		_jump_phase = 0
		var u: float = t / _jump_rise
		pos = _hermite(_jump_p0, _jump_v0 * _jump_rise, _jump_exit, _jump_vexit * _jump_rise, u)
		vel = _hermite_d(_jump_p0, _jump_v0 * _jump_rise, _jump_exit, _jump_vexit * _jump_rise, u) / _jump_rise
		if model != null:
			model.advance(delta, tail_f * 3.2, 1.15, 0.0, 3.0, 0.3)
	elif t < _jump_rise + _jump_air:
		if _jump_phase == 0:
			population.report_breach(self, _jump_exit, "exit")
		_jump_phase = 1
		var ta: float = t - _jump_rise
		pos = _jump_exit + _jump_vexit * ta + Vector3.DOWN * 0.5 * _jump_g * ta * ta
		vel = _jump_vexit + Vector3.DOWN * _jump_g * ta
		if model != null:
			# Head shakes and tail thrashes in the air.
			model.advance(delta, tail_f * 2.4, 1.25, sin(_jump_t * 14.0) * 0.8, 4.0, 0.65)
	elif t < _jump_rise + _jump_air + _jump_dive:
		if _jump_phase == 1:
			population.report_breach(self, _jump_land, "land")
		_jump_phase = 2
		var u2: float = (t - _jump_rise - _jump_air) / _jump_dive
		var v_end: Vector3 = _jump_dir * 0.6 + Vector3.DOWN * 0.3
		pos = _hermite(_jump_land, _jump_vland * _jump_dive, _jump_end, v_end * _jump_dive, u2)
		vel = _hermite_d(_jump_land, _jump_vland * _jump_dive, _jump_end, v_end * _jump_dive, u2) / _jump_dive
		if model != null:
			model.advance(delta, tail_f * 2.0, 0.9, 0.0, 2.5, 0.3)
	else:
		# Settle: ease from the end of the dive back into the normal fight.
		if _jump_phase == 2:
			population.report_breach(self, _jump_end, "under")
			# The leap carried it away from where the line holds it: let it
			# swim back gently (the surge fades at a set speed) instead of
			# being pulled straight back.
			_surge = global_position - _hooked_rest_point()
		_jump_phase = 3
		var u3: float = clampf((t - _jump_rise - _jump_air - _jump_dive) / _jump_settle, 0.0, 1.0)
		_update_hooked_motion(delta, 1.0)
		if u3 >= 1.0:
			_jumping = false
		return
	var previous := global_position
	global_position = pos
	speed = (pos - previous).length() / maxf(delta, 0.0001)
	if vel.length_squared() > 0.0001:
		heading = vel.normalized()
		var side: Vector3 = _jump_dir.cross(Vector3.UP).normalized()
		var up: Vector3 = side.cross(heading).normalized()
		if up.length_squared() < 0.5:
			up = Vector3.UP
		var twist: float = _jump_spin * 0.5 * sin(clampf(t / (_jump_rise + _jump_air), 0.0, 1.0) * PI)
		global_basis = Basis.looking_at(heading, up, true).rotated(heading, twist)


static func _hermite(p0: Vector3, m0: Vector3, p1: Vector3, m1: Vector3, u: float) -> Vector3:
	var u2: float = u * u
	var u3: float = u2 * u
	return p0 * (2.0 * u3 - 3.0 * u2 + 1.0) + m0 * (u3 - 2.0 * u2 + u) + p1 * (-2.0 * u3 + 3.0 * u2) + m1 * (u3 - u2)


static func _hermite_d(p0: Vector3, m0: Vector3, p1: Vector3, m1: Vector3, u: float) -> Vector3:
	var u2: float = u * u
	return p0 * (6.0 * u2 - 6.0 * u) + m0 * (3.0 * u2 - 4.0 * u + 1.0) + p1 * (-6.0 * u2 + 6.0 * u) + m1 * (3.0 * u2 - 2.0 * u)


func _update_hooked(delta: float) -> void:
	if _jumping:
		_update_jump(delta)
		return
	_update_hooked_motion(delta, 1.0)


## Where the line holds the hooked fish now (before surges): at the end of
## the controller's line, ahead of it in the direction of a run, pulling
## away while it is reeled in, at its fight depth.
func _hooked_rest_point() -> Vector3:
	var c: FishingController = population.controller
	var pull: float = c.fish_pull if c != null else 0.5
	var run: float = smoothstep(0.35, 1.0, pull)
	var away: Vector3 = population.away_from_shore()
	var side: Vector3 = c.get_line_side_vector() if c != null else away.cross(Vector3.UP)
	var anchor: Vector3 = population.hooked_anchor()
	anchor += away * body_length * (1.2 * run + 0.4 * _head_shake)
	if c != null and c.is_fish_running():
		anchor += side * c.get_run_side() * body_length * lerpf(0.8, 1.6, size_ratio) * run
	anchor.y = population.water_height - _fight_depth
	var sulk: float = 0.4 if c != null and c.is_fish_sulking() else 1.0
	return anchor + side * sin(_thrash_phase * 0.6) * body_length * lerpf(0.5, 1.0, pull) * sulk


## The normal hooked fight; follow: 0..1, how fully it snaps back to the
## line (eases in after a jump).
func _update_hooked_motion(delta: float, follow: float) -> void:
	# Pulls harder during runs (FishingController.fish_pull); big fish thrash
	# slower but sweep wider. 0.9.1: it follows the fight's phases (runs,
	# turns, sulks), dives and rises, shakes its head against REEL IN and
	# turns its head when the rod steers it.
	var c: FishingController = population.controller
	var pull: float = c.fish_pull if c != null else 0.5
	var run: float = smoothstep(0.35, 1.0, pull)
	var running: bool = c != null and c.is_fish_running()
	var sulking: bool = c != null and c.is_fish_sulking()
	var strength: float = c.fish_strength if c != null else 0.5
	var reeling_in: bool = c != null and c.get_reel_mode() == FishingController.ReelMode.IN
	_head_shake = move_toward(_head_shake, 1.0 if reeling_in and not sulking else 0.0, delta * (3.0 if reeling_in else 1.5))
	# A turn mid-run: a sideways burst the other way.
	if c != null and running and c.get_run_side() != _seen_run_side:
		if _seen_run_side != 0.0:
			_surge += c.get_line_side_vector() * c.get_run_side() * body_length * lerpf(0.8, 1.6, strength)
			_accel_boost = 1.0
		_seen_run_side = c.get_run_side()
	# Depth: runs and sulks go deep, a tired fish and the last meters come up.
	var depth: float = lerpf(0.45, 0.8, size_ratio)
	depth += lerpf(0.4, 1.3, strength) * run
	if sulking:
		depth += 0.35 + 0.4 * strength
	if c != null:
		depth = lerpf(depth, 0.3, smoothstep(0.45, 0.1, c.fish_stamina))
		depth = lerpf(depth, 0.3, smoothstep(0.75, 1.0, c.reel_progress))
	var floor_depth: float = population.water_height - population.bottom_height(global_position.x, global_position.z) - body_length * 0.4
	depth = clampf(depth, 0.12 + body_length * 0.15, maxf(floor_depth, 0.3))
	_fight_depth = move_toward(_fight_depth, depth, delta * lerpf(0.5, 1.2, run))
	var pace: float = 0.55 if sulking else 1.0 + _head_shake * 0.5
	_thrash_phase += delta * lerpf(8.0, 5.0, size_ratio) * lerpf(0.7, 1.4, pull) * pace
	_surge = _surge.move_toward(Vector3.ZERO, delta * body_length * 1.2)
	var target: Vector3 = _hooked_rest_point() + _surge
	target.y = minf(target.y, -0.12 - body_length * 0.15)
	var previous := global_position
	var rate: float = lerpf(3.0 if sulking else 5.0, 9.0, clampf(_accel_boost, 0.0, 1.0))
	global_position = global_position.lerp(target, (1.0 - exp(-rate * delta)) * maxf(follow, 0.15))
	# Face away from the angler (into a run, or round toward the rod when it
	# is steered), thrashing side to side, nose down when diving.
	var away: Vector3 = population.away_from_shore()
	var desired: Vector3 = away
	if c != null:
		var side: Vector3 = c.get_line_side_vector()
		if running:
			desired += side * c.get_run_side() * 1.3 * run
		if c.steer_counter > 0.0:
			desired += side * c.get_steer_direction() * 0.9 * c.steer_counter
	var wobble: float = sin(_thrash_phase) * lerpf(0.5, 0.85, _head_shake) * (0.5 if sulking else 1.0)
	desired = desired.normalized().rotated(Vector3.UP, wobble)
	desired.y = clampf((target.y - global_position.y) * 0.8, -0.5, 0.4) - 0.1
	heading = heading.slerp(desired.normalized(), minf(1.0, delta * 6.0)).normalized()
	speed = (global_position - previous).length() / maxf(delta, 0.0001)
	_accel_boost = maxf(0.0, _accel_boost - delta * 1.5)
	_apply_orientation(delta, wobble * 0.8)
	if model != null:
		var beat: float = lerpf(1.6, 2.8, pull) * (0.6 if sulking else 1.0) * (1.0 + _head_shake * 0.35 + _accel_boost * 0.5)
		model.advance(delta, data.tail_beat_frequency * _beat_scale * beat, lerpf(0.8, 1.2, pull) * (0.7 if sulking else 1.0),
				sin(_thrash_phase) * 0.6, 3.0, 0.7)


## Hanging from the line, head up, flank toward the angler, still kicking.
func _update_caught(delta: float) -> void:
	_state_time += delta
	_thrash_phase += delta * lerpf(6.0, 2.0, clampf(_state_time / 4.0, 0.0, 1.0))
	var hang: Vector3 = population.catch_hang_point()
	var to_cam: Vector3 = population.catch_view_direction()
	var swing: float = sin(_state_time * 2.1) * 0.25 + sin(_thrash_phase) * 0.12
	var side: Vector3 = to_cam.rotated(Vector3.UP, swing)
	var up_axis: Vector3 = (Vector3.UP + side.cross(Vector3.UP) * sin(_state_time * 1.7) * 0.15).normalized()
	var x_axis: Vector3 = side - up_axis * side.dot(up_axis)
	x_axis = x_axis.normalized()
	global_basis = Basis(x_axis, up_axis.cross(x_axis), up_axis)
	# Lift: from where it was in the water up to the hanging point.
	_lift_t = minf(1.0, _lift_t + delta / 1.1)
	var e: float = _lift_t * _lift_t * (3.0 - 2.0 * _lift_t)
	var mouth_offset: Vector3 = get_mouth_position() - global_position
	var hang_center: Vector3 = hang - mouth_offset
	var pos: Vector3 = _lift_from.lerp(hang_center, e) + Vector3.UP * sin(PI * e) * 0.25
	global_position = pos if _lift_t < 1.0 else global_position.lerp(hang_center, 1.0 - exp(-8.0 * delta))
	if model != null:
		var kick: float = lerpf(1.0, 0.35, clampf(_state_time / 3.0, 0.0, 1.0))
		model.advance(delta, data.tail_beat_frequency * 2.0 * kick + 1.0, kick, sin(_thrash_phase) * 0.8 * kick, 2.5, 0.6)


# ------------------------------------------------------------------ steering
func _steer(delta: float, goal: Vector3) -> void:
	var desired := goal.normalized() if goal.length_squared() > 0.0001 else heading
	# Wander noise: a lazy, personal drift so no two fish move the same way.
	var drift: float = sin(Time.get_ticks_msec() * 0.001 * _noise_rate + _noise_phase) * 0.35
	if state in [State.WANDERING, State.IDLE, State.ESCAPING]:
		desired = desired.rotated(Vector3.UP, drift * 0.5)
	# 1.0.1: a fish far from the bait, just swimming around, refreshes these
	# forces (edges, rocks, neighbours, school) every few frames only.
	_steer_wait -= 1
	if _steer_wait <= 0 or not population.is_far_fish(self):
		_social = population.avoidance(self) * 1.8 + population.separation(self) * 1.4
		if data.schooling > 0.0 and state in [State.WANDERING, State.IDLE, State.ESCAPING]:
			_social += population.schooling_force(self) * data.schooling * 1.6
		_steer_wait = population.far_steer_interval
	desired += _social
	desired.y = clampf(desired.y, -0.45, 0.45)
	if desired.length_squared() < 0.0001:
		desired = heading
	desired = desired.normalized()

	var cruise: float = maxf(data.cruise_speed, 0.01)
	var turn_rate: float = deg_to_rad(data.turn_rate_degrees) * _turn_scale * (0.5 + 0.5 * clampf(speed / cruise, 0.0, 2.0))
	var angle: float = heading.angle_to(desired)
	var max_step: float = turn_rate * delta
	var new_heading: Vector3 = heading
	if angle > 0.0001:
		new_heading = heading.slerp(desired, minf(1.0, max_step / angle)).normalized()
	var flat_old := Vector2(heading.x, heading.z)
	var flat_new := Vector2(new_heading.x, new_heading.z)
	var yaw_step: float = flat_old.angle_to(flat_new) if flat_old.length() > 0.01 and flat_new.length() > 0.01 else 0.0
	heading = new_heading

	var accel: float = data.acceleration * speed_factor
	if target_speed < speed:
		accel *= 1.5
	_previous_speed = speed
	speed = move_toward(speed, target_speed, accel * delta)
	global_position += heading * speed * delta
	population.keep_inside(self)
	_apply_orientation(delta, clampf(yaw_step / maxf(turn_rate * delta, 0.0001), -1.0, 1.0))


func _apply_orientation(delta: float, turn_input: float) -> void:
	_turn = lerpf(_turn, turn_input, 1.0 - exp(-6.0 * delta))
	var level := heading
	if absf(level.y) > 0.95:
		level = Vector3(heading.x, signf(heading.y) * 0.95, heading.z).normalized()
	var b := Basis.looking_at(level, Vector3.UP, true)
	# Lean into turns a little.
	b = b.rotated(level, -_turn * 0.25)
	global_basis = b


func _animate(delta: float, mouth_target: float) -> void:
	if model == null:
		return
	var cruise: float = maxf(data.cruise_speed, 0.01)
	var ratio: float = speed / cruise
	var accel: float = (speed - _previous_speed) / maxf(delta, 0.0001)
	_accel_boost = maxf(_accel_boost - delta * 1.5, clampf(accel / maxf(data.acceleration, 0.01), 0.0, 1.0))
	var frequency: float = data.tail_beat_frequency * _beat_scale * (0.3 + 0.7 * clampf(ratio, 0.0, 2.5)) * (1.0 + _accel_boost * 0.6)
	var amplitude: float = clampf(0.2 + 0.45 * ratio + _accel_boost * 0.5, 0.15, 1.2)
	# Hovering fish scull with their pectoral fins.
	var fin_speed: float = 1.0 + (1.0 - clampf(ratio, 0.0, 1.0)) * 1.6
	_mouth_open = lerpf(_mouth_open, mouth_target, 1.0 - exp(-8.0 * delta))
	model.advance(delta, frequency, amplitude, _turn, fin_speed, _mouth_open)


# ------------------------------------------------------------------ helpers
func _set_state(new_state: State, duration: float) -> void:
	if (new_state == State.HOOKED or new_state == State.CAUGHT) != (state == State.HOOKED or state == State.CAUGHT):
		_set_draw_distance(0.0 if new_state == State.HOOKED or new_state == State.CAUGHT else DRAW_DISTANCE)
	state = new_state
	if new_state != State.HOOKED:
		_jumping = false
	_state_time = 0.0
	_state_duration = duration
	if new_state != State.INSPECTING:
		_nudging = false
	state_changed.emit(self, new_state)


## Model draw distance (0 = no limit).
func _set_draw_distance(distance: float) -> void:
	if model == null:
		return
	for child in model.get_children():
		var g := child as GeometryInstance3D
		if g != null:
			g.visibility_range_end = distance
			g.visibility_range_end_margin = 3.0 if distance > 0.0 else 0.0
			g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED


## Direction from the fish toward the bait (mostly horizontal).
func _bait_direction() -> Vector3:
	var d: Vector3 = population.bait_position() - global_position
	d.y *= 0.3
	return d.normalized() if d.length_squared() > 0.0001 else heading


## Where the fish hovers to look at the bait: mouth a few cm from it.
func _inspect_point() -> Vector3:
	return population.bait_position() - _bait_direction() * (body_length * 0.5 + 0.06)
