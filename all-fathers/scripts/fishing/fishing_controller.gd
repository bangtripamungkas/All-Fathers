class_name FishingController
extends Node
## The fishing game logic: a small state machine.
##
##   IDLE -> CHARGING (hold) -> CASTING (release) -> WAITING -> BITE
##        -> REELING (hooked) -> RESULT (caught or escaped) -> IDLE
##
## Casting (0.6): aim left/right (set_aim_input) in IDLE and CHARGING. The
## power rises to 100%, then falls back; still holding at auto_cast_power
## casts by itself. The float lands at the aimed direction and distance,
## kept inside the fishing area.
##
## Reeling (0.6): the line has a real length in meters. REEL IN shortens it
## (raises tension), REEL OUT gives line (drops tension), and with the reel
## idle a pulling fish loads the line and takes some. The line snaps when
## the tension stays overloaded for break_time, or when more than
## max_line_length is out. Before a bite, REEL IN retrieves the float.
##
## It only moves the rod / float / fish shadow and emits signals.
## The UI and audio listen to the signals; nothing here knows about them.
##
## Bites come from one of two sources:
## - with `fish_ai` set (a FishPopulation), real swimming fish find the bait
##   and call ai_bite() / ai_nibble(). 0.7: they decide by the bait's appeal
##   score (BaitAppeal), which depends on how the player works the bait
##   (`presentation`: twitches, retrieves, pauses); the timer is only a
##   late safety net (FishingConfig.ai_failsafe_time),
## - without it, the original scripted bite: a fish shadow swims in and bites
##   after a random wait.
##
## Equipment (0.9): the loadout's rod and hook are copied at the cast
## (cast_rod / cast_hook). The rod changes the fight (load, lift, jolts,
## stamina drain, steering, safe line load), the hook the hook set (window,
## fit-based misses) and how well the fish stays on (hook throws, slack
## time). Their factors are worked out once at the hook (_apply_equipment),
## not per frame. Steering: aim input (A / D, < >) during REELING works
## against the side the fish swims to (steer_counter). Neutral gear (Basic
## Rod, Medium Hook on a tilapia) and no steering = the 0.8 fight.

enum State { IDLE, CHARGING, CASTING, WAITING, BITE, REELING, RESULT }

signal state_changed(state: State)
signal charge_changed(power: float)
signal cast_released(power: float)
signal cast_landed(distance: float)
signal fish_approaching(fish: FishData)
signal nibbled
signal fish_bit(fish: FishData)
signal fish_hooked(fish: FishData)
signal reel_updated(progress: float, tension: float)
signal fish_surged
## The hooked fish leapt out of the water (Surface Breach).
signal fish_jumped
signal fish_caught(fish: FishData, size_cm: float)
signal fish_escaped(fish: FishData, reason: String)
signal message(text: String)
## The charge reached 100% and starts falling (hold too long and it auto-casts).
signal overcharged
## REEL OUT started (true) or stopped (false).
signal reel_out_changed(active: bool)
## 0.8: the equipped bait changed (bait menu).
signal bait_changed(bait: BaitData)
## 0.9: the equipped rod or hook changed (Rod & Hook menu).
signal equipment_changed(rod: RodData, hook: HookData)
## 0.9.1: the hooked fish turned its run the other way (1 = now right).
signal fish_turned(side: float)
## 0.9.1: the fight went into a sulk (true) or a new active phase (false).
signal fight_phase_changed(sulking: bool)

@export var config: FishingConfig
## Fish that can bite at this spot.
@export var fish_pool: Array[FishData] = []
@export var rod: FishingRod
@export var bobber: FishingFloat
## A dark shape under the water that swims to the bait before a bite.
@export var fish_shadow: Node3D
## Node whose forward direction (-Z) is the casting direction (the camera rig).
@export var cast_reference: Node3D
@export var water_height: float = 0.0
## Debug/testing: if set, this fish always bites.
@export var debug_force_fish: FishData
## Optional underwater fish AI. Leave empty for the scripted bite.
@export var fish_ai: FishPopulation
## What the angler fishes with (0.6.1: the bait). Empty = the default
## loadout (data/equipment/default_loadout.tres).
@export var loadout: FishingLoadout
## Save landed fish to the persistent top-3 records (CatchRecords).
@export var save_records: bool = true
## Optional in-game clock: fish that are more active at this time of day
## bite more often (FishData.activity_by_period).
@export var clock: GameClock
## Casts always land inside this area of the lake (world x, z), so the bait
## never ends up on the shore.
@export var fishing_area_min: Vector2 = Vector2(-13.0, -36.0)
@export var fishing_area_max: Vector2 = Vector2(13.0, -2.0)
## Turn the angler's view (cast_reference) with the aim.
@export var aim_turns_view: bool = true
## 1.0: the fishing location (bite weights by place and depth, hotspots,
## size distribution, current). Set by the FishingSite; empty = the
## original single-lake rules.
@export var site: FishingSite

enum ReelMode { IDLE, IN, OUT }

var state: State = State.IDLE
var charge: float = 0.0
var cast_power: float = 0.0
var cast_distance: float = 0.0
var landing_point: Vector3
var current_fish: FishData
## Size of the fish on the line, if the fish AI knows it (0 = roll on catch).
var current_size_cm: float = 0.0
var reel_progress: float = 0.0
var tension: float = 0.0
var is_holding: bool = false
## Horizontal distance from the rod to where the float actually landed (m).
var landing_distance: float = 0.0
## How strong the fish on the line is (0..1, from its species and size).
var fish_strength: float = 0.0
## How hard the fish is pulling right now (0..1; ~1 during a run).
var fish_pull: float = 0.0
## 1 = fresh, falls while the line is tense; a tired fish pulls less.
var fish_stamina: float = 1.0
## Fish caught this session: [{ "fish": FishData, "size_cm": float, "size_class": int, "weight_g": float,
##   "girth": float, "bait_id": StringName, "rod_id": StringName, "hook_id": StringName,
##   "record_place": int (1..3 = made the top 3, 0 = not) }, ...]
var catches: Array[Dictionary] = []
## 1.0: the hotspot the bait was in when the fish bit ("" = none).
var current_hotspot_id: StringName = &""
## 1.0: where the float landed this cast (the current drifts it from here).
var _drift_anchor: Vector3
## Aim, in radians: negative = left, positive = right of straight ahead.
var aim_angle: float = 0.0
## -1 (left) .. 1 (right) while an aim control is held.
var aim_input: float = 0.0
## 0.9.2: where the rod is swept to during a fight, -1 (left) .. 1 (right).
## Follows aim_input (config.rod_sweep_speed) and comes back to 0 when it is
## let go. Steering power is read from this, and the rod is drawn from it.
var rod_sweep: float = 0.0
## 0.9.2: rod held up (1, reeling in) or lowered (-1, giving line).
var rod_lift: float = 0.0
## True while the charge is falling back after reaching 100%.
var charge_falling: bool = false
## True if the last cast went off by itself (held too long).
var auto_cast: bool = false
## Meters of line between the rod and the hooked fish.
var line_length: float = 0.0
## REEL OUT held.
var is_reeling_out: bool = false
## 0..1: how close an overloaded line is to snapping.
var overload: float = 0.0
## Plumpness of the fish on the line (from the fish AI; 1 = normal).
var current_girth: float = 1.0
## True while the float is being reeled back before a bite.
var is_retrieving: bool = false
## 0..1 of full retrieve speed right now (0.8: ramps up while REEL IN is held).
var retrieve_speed_ratio: float = 0.0
## How the bait is being worked this cast (0.7, see BaitAppeal).
var presentation := BaitPresentation.new()
## Why the last round ended without a catch: "missed_hook" (no press, or
## 0.9: the set did not take), "snap", "line_out", "slack", "thrown" (0.9:
## the fish shook the hook out) or "pulled_out" (bait reeled home).
var last_escape_kind: String = ""
## How the last fish was hooked: "action" (Space / click / tap), "down"
## (Down arrow / S / right mouse), "taut" (it hooked itself on a tight line).
var hook_set_by: String = ""
## Length of the hook-set window of the current bite (s).
var hook_window: float = 0.0
## 0.9: the rod and hook of the current cast (copied from the loadout).
var cast_rod: RodData
var cast_hook: HookData
## 0.9: chance the last hook set had to fail (0 = the hook fit the fish).
var last_hook_miss_chance: float = 0.0
## 0.9: how well the hook holds the fish on the line (1 = neutral; below 1
## sudden moves can throw it). Set at the hook.
var hook_hold: float = 1.0
## 0.9: 0..1, how much the player is steering against the fish right now.
var steer_counter: float = 0.0

var _timer: float = 0.0
var _wait_time: float = 0.0
var _nibble_times: Array[float] = []
var _approaching: bool = false
var _approach_from: Vector3
var _surge_timer: float = 0.0
var _slack_time: float = 0.0
## True while the hooked fish is out of the water / in a leap.
var is_fish_jumping: bool = false
## The bait on the hook for this cast (taken from the loadout when casting,
## kept with the hooked fish and its catch record).
var cast_bait: BaitData
## Seconds since the hook (this fight).
var fight_time: float = 0.0
var _jump_cooldown: float = 0.0
var _jump_left: float = 0.0
var _run_time: float = 0.0
var _peak_time: float = 0.0
var _start_line: float = 1.0
var _line_dir: Vector3 = Vector3.FORWARD
var _line_side: float = 0.0
var _run_side: float = 1.0
var _overload_time: float = 0.0
var _base_yaw: float = 0.0
## 0.9.2: the rest rod-tip point (on the water) when the fish was hooked.
## The fight is measured from it, so turning the view (the rod is held in
## front of the eye) never moves the fish or the line.
var _fight_origin: Vector3
var _fight_origin_ok: bool = false
var _press_started: float = -1.0
var _auto_hook_timer: float = -1.0
# 0.9 equipment factors for this fight (see _apply_equipment; 1 = neutral).
var _rod_load: float = 1.0
var _rod_lift: float = 1.0
var _rod_spike: float = 1.0
var _rod_build: float = 1.0
var _rod_drain: float = 1.0
var _steer_power: float = 1.0
var _steer_cost: float = 1.0
var _break_threshold: float = 0.97
var _break_time: float = 0.75
var _slack_limit: float = 4.0
var _throw_pending: bool = false
# 0.9.1 fight phases: active (runs come often) and sulking (a breather).
var _sulking: bool = false
var _run_side_vel: float = 0.0
var _phase_left: float = 0.0
## Neutral gear when the loadout has no rod / hook (all defaults).
var _neutral_rod := RodData.new()
var _neutral_hook := HookData.new()


func _ready() -> void:
	if config == null:
		config = FishingConfig.new()
	if cast_reference != null:
		_base_yaw = cast_reference.rotation.y
	_reset_gear()
	_set_state(State.IDLE)
	message.emit("Hold CAST to charge, release to cast.")


# ------------------------------------------------------------------ input
## The CAST / HOOK / REEL button (or Space) was pressed.
func press_action() -> void:
	is_holding = true
	match state:
		State.IDLE:
			charge = 0.0
			charge_falling = false
			_peak_time = 0.0
			_set_state(State.CHARGING)
		State.WAITING:
			# Hold to retrieve the float (the bait moves toward you); a short
			# tap is a twitch (see release_action).
			is_retrieving = true
			_press_started = _timer
		State.BITE:
			# Press events are edges: holding from before the bite never
			# counts, only a fresh press inside the window.
			_hook("action")


## The button (or Space) was released.
func release_action() -> void:
	is_holding = false
	is_retrieving = false
	if state == State.WAITING and _press_started >= 0.0 and _timer - _press_started <= config.twitch_max_hold:
		presentation.add_twitch()
	_press_started = -1.0
	if state == State.CHARGING:
		_cast()


## REEL OUT pressed (right mouse button, S / Down, or the REEL OUT button).
## While a fish is on, it gives line to ease the tension.
func press_reel_out() -> void:
	if is_reeling_out:
		return  # still held from before: not a fresh press
	if state == State.BITE:
		# Down / S / right mouse also sets the hook (pull the rod back). The
		# press is used up: it does not keep reeling out in the fight.
		_hook("down")
		return
	is_reeling_out = true
	reel_out_changed.emit(true)
	if state == State.WAITING:
		message.emit("No fish on the line yet - REEL IN to move the bait.")


func release_reel_out() -> void:
	if not is_reeling_out:
		return
	is_reeling_out = false
	reel_out_changed.emit(false)


## -1 (left) .. 1 (right): aim controls held. Aiming works before casting.
func set_aim_input(value: float) -> void:
	aim_input = clampf(value, -1.0, 1.0)


## What the reel is doing: REEL OUT wins if both are held.
func get_reel_mode() -> ReelMode:
	if is_reeling_out:
		return ReelMode.OUT
	if is_holding:
		return ReelMode.IN
	return ReelMode.IDLE


## A tap / click anywhere on the screen. Same as the button, except it
## never cancels a cast while waiting (so stray taps don't ruin the wait).
func screen_pressed() -> void:
	if state == State.WAITING:
		message.emit("Wait for the float to dip...")
		return
	press_action()


func screen_released() -> void:
	release_action()


## Called by the results screen's "Continue" button.
func continue_fishing() -> void:
	if state != State.RESULT:
		return
	_reset_gear()
	_set_state(State.IDLE)
	message.emit("Hold CAST to charge, release to cast.")


# ------------------------------------------------------------------ update
func _process(delta: float) -> void:
	if state in [State.IDLE, State.CHARGING]:
		_update_aim(delta)
	# 0.9.2: rod first, so this frame's steering uses the sweep that is drawn.
	_update_rod_sweep(delta)
	match state:
		State.CHARGING:
			_update_charge(delta)
		State.CASTING:
			_timer -= delta
			if _timer <= 0.0:
				_on_cast_landed()
		State.WAITING:
			_update_waiting(delta)
		State.BITE:
			_timer -= delta
			_move_shadow_to_bait(delta)
			if _auto_hook_timer >= 0.0:
				_auto_hook_timer -= delta
				if _auto_hook_timer < 0.0:
					message.emit("The tight line set the hook!")
					_hook("taut")
					return
			if _timer <= 0.0:
				_escape("Too slow! The fish stole the bait.", "missed_hook")
		State.REELING:
			_update_reeling(delta)


## 0.9.2: the rod follows the steering input in a fight and rests otherwise.
func _update_rod_sweep(delta: float) -> void:
	var fighting: bool = state == State.REELING
	var target: float = aim_input if fighting else 0.0
	var rate: float = config.rod_sweep_speed if absf(target) > absf(rod_sweep) and signf(target) != -signf(rod_sweep) else config.rod_return_speed
	if signf(target) == -signf(rod_sweep) and target != 0.0:
		rate = config.rod_sweep_speed + config.rod_return_speed  # swinging across
	rod_sweep = move_toward(rod_sweep, target, rate * delta)
	var lift_target: float = 0.0
	if fighting:
		match get_reel_mode():
			ReelMode.IN:
				lift_target = 1.0
			ReelMode.OUT:
				lift_target = -1.0
	rod_lift = move_toward(rod_lift, lift_target, 3.0 * delta)
	if rod != null and state != State.CHARGING:
		rod.set_sweep(rod_sweep, rod_lift, get_line_side_pull() if fighting else 0.0)


## 0.9.2: how hard the line pulls the rod tip sideways (-1 left .. 1 right
## of the rod), from where the fish is against where the rod points.
func get_line_side_pull() -> float:
	if state != State.REELING or rod == null:
		return 0.0
	var tip: Vector3 = rod.get_tip_position()
	var to_fish: Vector3 = get_line_entry_point() - tip
	to_fish.y = 0.0
	var fwd: Vector3 = -rod.global_basis.z
	fwd.y = 0.0
	if to_fish.length_squared() < 0.0001 or fwd.length_squared() < 0.0001:
		return 0.0
	var side: float = fwd.normalized().cross(to_fish.normalized()).y  # + = fish to the left
	return clampf(-side * 2.0, -1.0, 1.0) * clampf(tension * 1.3, 0.2, 1.0)


func _update_aim(delta: float) -> void:
	if aim_input != 0.0:
		var limit: float = deg_to_rad(config.max_aim_degrees)
		aim_angle = clampf(aim_angle + aim_input * deg_to_rad(config.aim_speed_degrees) * delta, -limit, limit)
	if aim_turns_view and cast_reference != null:
		cast_reference.rotation.y = _base_yaw - aim_angle


## Power rises to 100%, stays a moment, then falls; holding until it is back
## down at auto_cast_power casts by itself.
func _update_charge(delta: float) -> void:
	if not charge_falling:
		charge = minf(1.0, charge + delta / maxf(config.max_charge_time, 0.01))
		if charge >= 1.0:
			_peak_time += delta
			if _peak_time >= config.overcharge_peak_hold:
				charge_falling = true
				overcharged.emit()
	else:
		charge -= (1.0 - config.auto_cast_power) * delta / maxf(config.overcharge_fall_time, 0.01)
		if charge <= config.auto_cast_power:
			charge = config.auto_cast_power
			charge_changed.emit(charge)
			auto_cast = true
			is_holding = false
			_cast()
			message.emit("Held too long - the line flew off at %d%%!" % roundi(config.auto_cast_power * 100.0))
			return
	charge_changed.emit(charge)
	if rod != null:
		rod.set_charge(charge)


func _update_waiting(delta: float) -> void:
	_timer += delta
	var moved := false
	if is_retrieving and bobber != null:
		var held: float = maxf(0.0, _timer - _press_started - config.twitch_max_hold) if _press_started >= 0.0 else 0.0
		retrieve_speed_ratio = lerpf(config.retrieve_slow_factor, 1.0,
				clampf(held / maxf(config.retrieve_ramp_time, 0.01), 0.0, 1.0))
		_retrieve(delta)
		if state != State.WAITING:
			return
		moved = true
	else:
		retrieve_speed_ratio = 0.0
		if rod != null:
			rod.set_reeling(false)
		_drift(delta)
	presentation.update(delta, moved, config.presentation_memory, config.twitch_decay, retrieve_speed_ratio)
	if fish_ai != null:
		# Real fish decide when to bite. Safety net in case none does.
		if _timer >= _wait_time + config.ai_failsafe_time:
			_bite()
		return
	var approach_start: float = _wait_time - config.approach_time
	if not _approaching and _timer >= approach_start:
		_start_approach()
	if _approaching and fish_shadow != null:
		var t: float = clampf((_timer - approach_start) / maxf(config.approach_time, 0.01), 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - t, 2.0)
		var wobble := Vector3(sin(_timer * 5.0), 0.0, cos(_timer * 4.0)) * 0.15 * (1.0 - t)
		_place_shadow(_approach_from.lerp(_shadow_target(), eased) + wobble)
	while not _nibble_times.is_empty() and _timer >= _nibble_times[0]:
		_nibble_times.pop_front()
		if bobber != null:
			bobber.nibble()
		nibbled.emit()
	if _timer >= _wait_time:
		_bite()


func _update_reeling(delta: float) -> void:
	# The fish alternates between resting (reel in now!) and running. A run
	# with the reel idle loads the line (the reel is locked) and takes some
	# line; reeling in against it spikes the tension; REEL OUT gives line and
	# drops the tension. Stronger fish (species + size) run longer and harder.
	var d: float = fish_strength
	fight_time += delta
	_update_jump(delta)
	_update_fight_phase(delta)
	_run_time = maxf(0.0, _run_time - delta)
	var style: FishData = current_fish
	var resting_pull: float = lerpf(0.15, 0.35, d) * (config.sulk_pull_factor if _sulking else 1.0) * style.holding_pull
	var pull_target: float = (1.0 if _run_time > 0.0 else resting_pull) * lerpf(config.tired_pull, 1.0, fish_stamina)
	fish_pull = move_toward(fish_pull, pull_target, delta * 6.0)
	var run: float = smoothstep(0.35, 1.0, fish_pull)
	# A short line is stiff, a long one stretches and softens tension changes.
	var stretch: float = clampf(line_length / maxf(config.max_line_length, 1.0), 0.0, 1.0)
	var stiffness: float = lerpf(config.line_stiffness.x, config.line_stiffness.y, stretch)
	var mode: ReelMode = get_reel_mode()
	# 0.9 rod: strength (_rod_load, _rod_lift) and flexibility (_rod_spike:
	# the extra shock of reeling against a run, _rod_build) - all 1 = neutral.
	var run_shock: float = 1.0 + (config.run_tension_multiplier - 1.0) * _rod_spike
	match mode:
		ReelMode.IN:
			line_length -= config.reel_in_speed * lerpf(1.0, 0.6, d) * _rod_lift * lerpf(1.0, config.run_reel_factor, run) * delta
			tension += config.tension_rise * lerpf(0.8, 1.4, d) * _rod_load * lerpf(1.0, run_shock, run) * stiffness * delta
			_slack_time = 0.0
		ReelMode.OUT:
			line_length += (config.reel_out_speed + config.run_line_take * run) * delta
			tension = move_toward(tension, 0.0, config.tension_fall * config.reel_out_relief * delta)
		ReelMode.IDLE:
			line_length += (config.rest_drift + config.run_line_take * run * lerpf(0.5, 1.5, d)) * delta
			var load: float = fish_pull * lerpf(config.idle_pull_tension.x, config.idle_pull_tension.y, d) * _rod_load
			if tension < load:
				tension = move_toward(tension, load, config.idle_load_speed * lerpf(0.6, 1.3, d) * fish_pull * stiffness * _rod_build * delta)
			else:
				tension = move_toward(tension, load, config.tension_fall * (1.0 - 0.3 * run) * delta)
	# Slack: the reel is idle and nothing pulls on the line - the hook can
	# work loose. (Reeling out, the fish is taking line: it stays hooked.)
	if mode == ReelMode.IDLE and tension < config.slack_tension and not is_fish_jumping:
		_slack_time += delta
	elif mode != ReelMode.IN:
		_slack_time = maxf(0.0, _slack_time - delta)
	fish_stamina = maxf(0.0, fish_stamina - config.stamina_drain * tension * _rod_drain / maxf(style.fight_stamina, 0.1) * delta)
	fish_stamina = minf(1.0, fish_stamina + get_stamina_recovery() * delta)
	# A running fish also swims sideways (0.9.1: strong fish faster).
	_run_side_vel = 0.0
	if run > 0.05:
		_run_side_vel = _run_side * run * config.run_side_speed * lerpf(config.run_side_strength.x, config.run_side_strength.y, d) * style.run_speed
		_line_side += _run_side_vel * delta
		# 0.9.1: a run can change direction at any moment.
		if _run_time > 0.0 and randf() < config.run_turn_rate * lerpf(0.6, 1.3, d) * style.turn_frequency * delta:
			_run_side = -_run_side
			fish_turned.emit(_run_side)
	else:
		_line_side = move_toward(_line_side, 0.0, 0.3 * delta)
	_update_steering(delta)
	var side_limit: float = line_length * lerpf(config.run_side_limit.x, config.run_side_limit.y, d)
	_line_side = clampf(_line_side, -side_limit, side_limit)
	_surge_timer -= delta
	if _surge_timer <= 0.0:
		# Giving line softens a sudden pull; so does a flexible rod (0.9).
		var give: float = 0.4 if mode == ReelMode.OUT else 1.0
		var phase_surge: float = config.sulk_surge_factor if _sulking else 1.0
		tension += config.surge_strength * lerpf(0.4, 1.0, d) * randf_range(0.7, 1.2) * give * _rod_spike * phase_surge * style.surge_power
		line_length += 0.4 * d
		# 0.9: a hook that holds poorly can be thrown on a hard surge.
		if run > 0.3 or tension > config.tension_safe_max:
			_throw_pending = _throw_pending or _roll_hook_throw(config.hook_throw_surge)
		_surge_timer = randf_range(config.surge_interval_min, config.surge_interval_max) * lerpf(1.15, 0.85, d)
		var phase_run: float = config.sulk_run_factor if _sulking else config.active_run_factor
		if randf() < minf(1.0, lerpf(config.run_chance.x, config.run_chance.y, d) * phase_run * style.run_frequency):
			_run_time = randf_range(config.run_duration.x, config.run_duration.y) * lerpf(0.8, 1.4, d) \
					* lerpf(0.6, 1.0, fish_stamina) * style.run_length
			_run_side = _pick_run_side()
		if rod != null:
			rod.twitch(0.6)
		fish_surged.emit()
	tension = clampf(tension, 0.0, 1.0)
	line_length = maxf(line_length, 0.0)
	# Overload: the line holds a moment at the limit, then snaps. 0.9: the
	# rod's max line load modifier moves the limit and the hold time.
	if tension >= _break_threshold:
		_overload_time += delta
	else:
		_overload_time = maxf(0.0, _overload_time - delta * 1.5)
	overload = clampf(_overload_time / maxf(_break_time, 0.01), 0.0, 1.0)
	reel_progress = clampf(1.0 - (line_length - config.catch_distance) / maxf(_start_line - config.catch_distance, 0.1), 0.0, 1.0)

	if rod != null:
		rod.set_bend(0.25 + tension * 0.75)
		rod.set_reeling(mode != ReelMode.IDLE, -1.0 if mode == ReelMode.OUT else 1.0)
	if bobber != null:
		bobber.drag_to(get_line_entry_point())
	reel_updated.emit(reel_progress, tension)

	if _overload_time >= _break_time:
		_escape("Snap! The line broke - too much tension.", "snap")
	elif line_length > config.max_line_length:
		_escape("Snap! The fish ran off with all your line.", "line_out")
	elif _throw_pending:
		_escape("It shook its head and threw the hook!", "thrown")
	elif line_length <= config.catch_distance and not is_fish_jumping:
		_catch()
	elif _slack_time >= _slack_limit:
		_escape("The line went slack and the fish swam away.", "slack")


## 0.9.1: the fight alternates active phases (runs come more often) and
## short sulks (fewer, weaker runs and surges: a chance to gain line).
## Strong fish sulk less; a tired fish sulks longer. The run rate averages
## out to about the 0.9 one (active_run_factor balances sulk_run_factor).
func _update_fight_phase(delta: float) -> void:
	_phase_left -= delta
	if _phase_left > 0.0:
		return
	_sulking = not _sulking
	var d: float = fish_strength
	if _sulking:
		_phase_left = randf_range(config.fight_sulk_time.x, config.fight_sulk_time.y) * lerpf(1.2, 0.7, d) * lerpf(1.5, 1.0, fish_stamina) \
				* (current_fish.sulk_length if current_fish != null else 1.0)
		_run_time = minf(_run_time, 0.2)
	else:
		_phase_left = randf_range(config.fight_active_time.x, config.fight_active_time.y) * lerpf(0.9, 1.25, d)
	fight_phase_changed.emit(_sulking)


## 0.9.2: side for a new run. Sometimes a second burst the same way;
## otherwise a fresh pick that favours open water (the side the fish is not
## already out on), so runs are neither a coin flip nor a strict left-right.
func _pick_run_side() -> float:
	if randf() < config.run_repeat_chance:
		return _run_side
	var limit: float = maxf(line_length * config.run_side_limit.y, 0.5)
	var p_right: float = 0.5 - config.run_open_water_bias * clampf(_line_side / limit, -1.0, 1.0) * 1.6
	return 1.0 if randf() < clampf(p_right, 0.1, 0.9) else -1.0


## True while the hooked fish is sulking (a quiet phase of the fight).
func is_fish_sulking() -> bool:
	return state == State.REELING and _sulking


## Side the fish runs (or last ran) to: 1 = right, -1 = left.
func get_run_side() -> float:
	return _run_side


## Horizontal unit vector to the angler's right, across the line.
func get_line_side_vector() -> Vector3:
	return _line_dir.cross(Vector3.UP).normalized()


## 0.9.1: where the line meets the water. With a real (AI) fish on, the
## line runs straight from the rod tip to its mouth, so the float sits where
## that line crosses the surface; the line under water then angles toward
## the fish. Without one (scripted bite, or a fish in the air) it is above
## the fish.
func get_line_entry_point() -> Vector3:
	var agent := _hooked_agent()
	if agent == null or rod == null:
		return get_fish_line_point()
	var tip: Vector3 = rod.get_tip_position()
	var mouth: Vector3 = agent.get_mouth_position()
	if tip.y <= water_height + 0.01 or mouth.y >= water_height - 0.01:
		return Vector3(mouth.x, water_height, mouth.z)
	var t: float = (tip.y - water_height) / (tip.y - mouth.y)
	var p: Vector3 = tip.lerp(mouth, t)
	p.y = water_height
	return p


## Stamina the hooked fish gets back per second right now (0.7): only on a
## slack line (tension below stamina_slack_tension), more the slacker it is
## and the more extra line it has been given since the hook. Not while it
## leaps. A tight (working) line drains it instead (stamina_drain).
func get_stamina_recovery() -> float:
	if state != State.REELING or is_fish_jumping or tension >= config.stamina_slack_tension:
		return 0.0
	var slack: float = 1.0 - tension / maxf(config.stamina_slack_tension, 0.001)
	var extra: float = clampf((line_length - _start_line) / maxf(_start_line, 0.1), 0.0, 1.0)
	return config.stamina_recovery * slack * (1.0 + config.stamina_line_recovery * extra)


# ------------------------------------------------------ steering (0.9)
## Steering against the fish: aim input (A / D, < >) opposite to the side
## it swims to. Without input nothing here changes the fight.
func _update_steering(delta: float) -> void:
	steer_counter = 0.0
	var side: float = get_fish_side_direction()
	# 0.9.2: the rod's sweep (driven by the steering input) is what steers.
	if side == 0.0 or absf(rod_sweep) < 0.02:
		return
	steer_counter = clampf(-rod_sweep * side, 0.0, 1.0)
	if steer_counter <= 0.0:
		return
	var p: float = _steer_power * steer_counter
	# 0.9.1: a steered fish may cut back the other way (strong fish more
	# often), so steering slows a run down but never simply stops it.
	if _run_time > 0.0 and randf() < config.steer_turn_chance * steer_counter * lerpf(0.5, 1.5, fish_strength) * delta:
		_run_side = -_run_side
		fish_turned.emit(_run_side)
		return
	if _run_time > 0.0:
		# Against a run, steering brakes its sideways speed (never fully).
		_line_side -= _run_side_vel * clampf(config.steer_run_brake * p, 0.0, 0.85) * delta
	else:
		_line_side = move_toward(_line_side, 0.0, config.steer_side_speed * p * delta)
	if _run_time > 0.0:
		_run_time = maxf(0.0, _run_time - config.steer_run_cut * p * delta)
	fish_stamina = maxf(0.0, fish_stamina - config.steer_stamina_drain * p * delta)
	tension += config.steer_tension * steer_counter * _steer_cost * delta


## Which side the hooked fish is swimming to: 1 = right, -1 = left, 0 = in
## line (nothing to steer against). A run counts by its direction; a resting
## fish only once it is steer_min_side meters off the line.
func get_fish_side_direction() -> float:
	if state != State.REELING:
		return 0.0
	if _run_time > 0.0:
		return _run_side
	if absf(_line_side) >= config.steer_min_side:
		return signf(_line_side)
	return 0.0


## Where to steer right now (-1 = left, 1 = right, 0 = no need): opposite
## to the fish (for the HUD).
func get_steer_direction() -> float:
	return -get_fish_side_direction()


# ---------------------------------------------------------------- jumping
## Decides when the hooked fish leaps (AI fish only): species jump_tendency x
## size class x stamina left x tension x personality, after a short time and
## with a cooldown. Never during a run's start, never right after a jump.
func _update_jump(delta: float) -> void:
	if is_fish_jumping:
		_jump_left -= delta
		var agent := _hooked_agent()
		if _jump_left <= 0.0 or agent == null or not agent.is_jumping():
			is_fish_jumping = false
			_jump_cooldown = config.jump_cooldown
		return
	_jump_cooldown = maxf(0.0, _jump_cooldown - delta)
	if _jump_cooldown > 0.0 or fight_time < config.jump_min_fight_time:
		return
	if randf() < get_jump_chance() * delta:
		force_jump()


## Chance per second that the hooked fish jumps right now.
func get_jump_chance() -> float:
	var agent := _hooked_agent()
	if agent == null or current_fish == null:
		return 0.0
	var cls: int = current_fish.get_size_class(current_size_cm)
	var size_f: float = config.jump_size_factor[cls] if cls < config.jump_size_factor.size() else 1.0
	var stamina_f: float = lerpf(0.25, 1.2, fish_stamina)
	var tension_f: float = lerpf(0.6, 1.6, smoothstep(0.3, 0.85, tension))
	var personality_f: float = clampf(agent.boldness, 0.6, 1.5)
	return config.jump_rate * current_fish.jump_tendency * size_f * stamina_f * tension_f * personality_f


## Makes the hooked fish leap now (if it can). Returns true if it jumped.
func force_jump() -> bool:
	var agent := _hooked_agent()
	if agent == null or state != State.REELING or is_fish_jumping:
		return false
	# 0.9.2: mostly across the view (the way it runs), so it reads in first person.
	var across: Vector3 = get_line_side_vector() * _run_side * config.jump_across_view
	var times: Dictionary = agent.start_jump(current_fish.get_jump_height(current_size_cm), config.jump_gravity, across)
	if times.is_empty():
		return false
	is_fish_jumping = true
	_jump_left = times["rise"] + times["air"] + times["dive"] + 1.0
	fish_jumped.emit()
	return true


## Breach events from the fish (FishPopulation.report_breach): the head
## shake when it breaks the surface and the crash back in jolt the line.
func on_fish_breach(kind: String, size_ratio: float) -> void:
	if state != State.REELING:
		return
	var d: float = fish_strength
	match kind:
		"exit":
			tension = clampf(tension + config.jump_breach_tension * lerpf(0.6, 1.2, d) * lerpf(0.8, 1.15, size_ratio) * _rod_spike, 0.0, 1.0)
			# The head shake can throw a poorly holding hook (handled in the
			# next fight update, not inside the fish AI's callback).
			_throw_pending = _throw_pending or _roll_hook_throw(config.hook_throw_breach)
			if rod != null:
				rod.twitch(1.0)
		"land":
			tension = clampf(tension + config.jump_landing_tension * lerpf(0.6, 1.2, d) * _rod_spike, 0.0, 1.0)
			if rod != null:
				rod.twitch(0.7)


func _hooked_agent() -> FishAgent:
	if fish_ai == null or not fish_ai.is_active():
		return null
	return fish_ai.get_hooked()


## Where the line enters the water (the hooked fish is below it): along the
## cast direction at line_length, pushed sideways by runs, inside the area.
func get_fish_line_point() -> Vector3:
	var origin := _cast_origin()
	var side: Vector3 = _line_dir.cross(Vector3.UP).normalized()
	var wobble: float = sin(Time.get_ticks_msec() * 0.008) * 0.25 * clampf(line_length / 10.0, 0.0, 1.0)
	return _clamp_to_area(origin + _line_dir * line_length + side * (_line_side + wobble))


## Before a bite: the float comes back toward you while REEL IN is held.
func _retrieve(delta: float) -> void:
	var origin := _cast_origin()
	var pos: Vector3 = bobber.global_position
	var to_origin := Vector3(origin.x - pos.x, 0.0, origin.z - pos.z)
	var dist: float = to_origin.length()
	if dist <= config.retrieve_end_distance:
		message.emit("You reeled the line back in.")
		last_escape_kind = "pulled_out"
		_reset_gear()
		_set_state(State.IDLE)
		return
	var speed: float = config.retrieve_speed * clampf(retrieve_speed_ratio if retrieve_speed_ratio > 0.0 else 1.0, 0.0, 1.0)
	var step: float = minf(speed * delta, dist - config.retrieve_end_distance + 0.01)
	var new_pos: Vector3 = pos + to_origin / maxf(dist, 0.001) * step
	new_pos.y = water_height
	bobber.slide_to(new_pos)
	landing_point = new_pos
	landing_distance = Vector2(new_pos.x - origin.x, new_pos.z - origin.z).length()
	if rod != null:
		rod.set_reeling(true)


# ------------------------------------------------------------------ steps
func _cast() -> void:
	cast_bait = get_equipped_bait()
	cast_rod = get_equipped_rod()
	cast_hook = get_equipped_hook()
	last_escape_kind = ""
	hook_set_by = ""
	cast_power = maxf(charge, config.min_cast_power)
	cast_distance = estimate_cast_distance(charge)
	var forward := _cast_forward()
	var right := forward.cross(Vector3.UP).normalized()
	var origin := _cast_origin()
	landing_point = _clamp_to_area(origin + forward * cast_distance + right * randf_range(-config.cast_spread, config.cast_spread))
	landing_point.y = water_height
	landing_distance = Vector2(landing_point.x - origin.x, landing_point.z - origin.z).length()
	_drift_anchor = landing_point
	current_hotspot_id = &""
	charge_falling = false

	current_fish = choose_fish(get_cast_reach())
	current_size_cm = 0.0
	current_girth = 1.0
	_wait_time = randf_range(config.bite_wait_min, maxf(config.bite_wait_max, config.bite_wait_min))
	_nibble_times.clear()
	var nibble_count: int = randi_range(0, config.max_nibbles)
	for i in nibble_count:
		var earliest: float = maxf(0.3, _wait_time - config.approach_time * 0.8)
		_nibble_times.append(randf_range(earliest, maxf(earliest, _wait_time - 0.35)))
	_nibble_times.sort()
	_approaching = false
	_timer = config.cast_flight_time

	if rod != null:
		rod.play_cast()
	if bobber != null:
		bobber.fly(rod.get_tip_position() if rod != null else origin, landing_point,
				config.cast_flight_time, 1.5 + cast_distance * 0.25)
	_set_state(State.CASTING)
	cast_released.emit(cast_power)


func _on_cast_landed() -> void:
	if bobber != null:
		bobber.land()
	_timer = 0.0
	presentation.reset()
	_press_started = -1.0
	_set_state(State.WAITING)
	cast_landed.emit(cast_distance)
	message.emit("Cast %.1f m. Waiting for a bite..." % landing_distance)


func _start_approach() -> void:
	_approaching = true
	if fish_shadow != null:
		var angle: float = randf() * TAU
		_approach_from = _shadow_target() + Vector3(cos(angle), 0.0, sin(angle)) * randf_range(4.0, 6.0)
		var size: float = clampf(current_fish.model_length_cm / 45.0, 0.7, 2.6)
		fish_shadow.scale = Vector3.ONE * size
		_place_shadow(_approach_from)
		fish_shadow.visible = true
	fish_approaching.emit(current_fish)


func _bite() -> void:
	var taut: bool = is_retrieving  # REEL IN held: the line is tight
	if current_size_cm <= 0.0 and current_fish != null:
		# Scripted bites: the size is rolled now (longer casts, bigger fish).
		# 0.9: before the hook set, which depends on how the hook fits it.
		current_size_cm = current_fish.roll_size_cm(get_fish_size_bias(current_fish))
	current_hotspot_id = site.get_hotspot_id_at(_bait_point()) if site != null else &""
	hook_window = get_hook_window(current_fish)
	_timer = hook_window
	hook_set_by = ""
	_auto_hook_timer = -1.0
	if taut and config.taut_line_auto_hook and randf() < config.taut_auto_hook_chance:
		_auto_hook_timer = config.taut_auto_hook_delay
	if bobber != null:
		bobber.plunge()
	if rod != null:
		rod.twitch(1.0)
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(150)
	_set_state(State.BITE)
	fish_bit.emit(current_fish)
	message.emit("Something is biting!")


## Seconds the player has to set the hook: shorter for difficult fish,
## never below min_bite_window, x the hook's set efficiency (0.9), plus a
## bonus on touch screens.
func get_hook_window(fish: FishData) -> float:
	var difficulty: float = fish.difficulty if fish != null else 0.3
	var w: float = maxf(config.min_bite_window, config.bite_window * lerpf(1.0, 0.6, difficulty))
	w *= clampf(get_current_hook().hook_set_efficiency, 0.5, 1.6)
	if OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
		w += config.hook_window_touch_bonus
	return w


func _hook(by: String = "action") -> void:
	if state != State.BITE:
		return
	hook_set_by = by
	_auto_hook_timer = -1.0
	if current_size_cm <= 0.0:
		current_size_cm = current_fish.roll_size_cm(get_fish_size_bias(current_fish))
	# 0.9: the press always counts, but a hook that does not fit the fish
	# can fail to take hold (more so when the press came late).
	var lateness: float = clampf(1.0 - _timer / maxf(hook_window, 0.01), 0.0, 1.0)
	last_hook_miss_chance = get_hook_miss_chance(current_size_cm, lateness)
	if last_hook_miss_chance > 0.0 and randf() < last_hook_miss_chance:
		var hook := get_current_hook()
		var too_big: bool = current_size_cm < hook.fish_size_affinity.x
		hook_set_by = ""
		_escape("The hook didn't catch - %s" % ("too big for its mouth." if too_big else "it skidded off."), "missed_hook")
		return
	fish_strength = current_fish.get_fight_strength(current_size_cm)
	if site != null:
		# 1.0: in running water a hooked fish pulls a little harder.
		var loc := site.get_location()
		fish_strength = minf(0.97, fish_strength + loc.water_current_strength * loc.current_fight_bonus)
	fish_stamina = 1.0
	fish_pull = 0.0
	_run_time = 0.0
	reel_progress = 0.0
	fight_time = 0.0
	is_fish_jumping = false
	_jump_cooldown = 0.0
	tension = 0.25
	_slack_time = 0.0
	_overload_time = 0.0
	overload = 0.0
	_line_side = 0.0
	is_retrieving = false
	# The line runs from the rod to where the float is now.
	_fight_origin_ok = false
	_fight_origin = _cast_origin()
	_fight_origin_ok = true
	var origin := _cast_origin()
	var at: Vector3 = bobber.global_position if bobber != null else landing_point
	var flat := Vector3(at.x - origin.x, 0.0, at.z - origin.z)
	_line_dir = flat.normalized() if flat.length_squared() > 0.01 else _cast_forward()
	line_length = maxf(flat.length(), config.catch_distance + 0.5)
	_start_line = line_length
	_surge_timer = randf_range(0.3, 0.8)
	_sulking = false
	_phase_left = randf_range(config.fight_active_time.x, config.fight_active_time.y)
	_apply_equipment()
	if fish_shadow != null:
		fish_shadow.visible = false
	rod_sweep = 0.0
	rod_lift = 0.0
	if rod != null:
		rod.set_fight(true, true)  # up in front of the eye, same frame as the cut
	_set_state(State.REELING)
	fish_hooked.emit(current_fish)
	message.emit("Hooked! REEL IN while it rests - REEL OUT when the tension is high.")


func _catch() -> void:
	var size: float = current_size_cm if current_size_cm > 0.0 else current_fish.roll_size_cm()
	current_size_cm = size
	var weight: float = current_fish.get_weight_g(size, current_girth)
	var bait := get_current_bait()
	var bait_id: StringName = bait.id if bait != null else &""
	var rod_id: StringName = get_current_rod().id
	var hook_id: StringName = get_current_hook().id
	var place: int = 0
	var location_id: StringName = site.get_location_id() if site != null else &""
	if save_records:
		place = CatchRecords.submit(CatchRecords.make_entry(current_fish, size, weight, bait_id,
				clock.minutes if clock != null else -1.0, rod_id, hook_id, location_id, current_hotspot_id))
	catches.append({"fish": current_fish, "size_cm": size, "size_class": current_fish.get_size_class(size),
			"weight_g": weight, "girth": current_girth, "bait_id": bait_id, "rod_id": rod_id, "hook_id": hook_id,
			"location_id": location_id, "hotspot_id": current_hotspot_id, "record_place": place})
	_end_round()
	_set_state(State.RESULT)
	fish_caught.emit(current_fish, size)
	message.emit("You caught a %s!" % current_fish.display_name)


func _escape(reason: String, kind: String = "") -> void:
	last_escape_kind = kind
	_end_round()
	_set_state(State.RESULT)
	fish_escaped.emit(current_fish, reason)
	message.emit(reason)


func _end_round() -> void:
	is_holding = false
	is_retrieving = false
	if fish_shadow != null:
		fish_shadow.visible = false
	if rod != null:
		rod.set_bend(0.0)
		rod.set_reeling(false)
		rod.set_fight(false)
	if bobber != null:
		bobber.hang_from(rod)


# --------------------------------------------------------------- fight / HUD queries
## Distance a cast with this charge (0..1) flies, in meters.
func estimate_cast_distance(power: float) -> float:
	return lerpf(config.min_cast_distance, config.max_cast_distance, maxf(power, config.min_cast_power))


## Where a cast with this charge lands, without the random spread (the aim
## marker and ruler use this; casts near the lake edge are kept inside).
func estimate_landing_point(power: float) -> Vector3:
	var p := _clamp_to_area(_cast_origin() + _cast_forward() * estimate_cast_distance(power))
	p.y = water_height
	return p


## Horizontal distance to estimate_landing_point (m).
func estimate_landing_distance(power: float) -> float:
	var o := _cast_origin()
	var p := estimate_landing_point(power)
	return Vector2(p.x - o.x, p.z - o.z).length()


## 0..1: how far the float landed, between the shortest and longest cast.
## Long casts meet bigger fish (FishingConfig "Encounters").
func get_cast_reach() -> float:
	return config.get_reach(landing_distance)


## The charge shown on the meter (the real value; never below the tap minimum).
func get_display_power() -> float:
	return maxf(charge, config.min_cast_power)


## 0..1: how much of the reel's line is out.
func get_line_ratio() -> float:
	return clampf(line_length / maxf(config.max_line_length, 1.0), 0.0, 1.0)


## True when so much line is out that the HUD warns about it.
func is_line_too_long() -> bool:
	return state == State.REELING and get_line_ratio() >= config.line_warning_ratio


## 0 = safe, 1 = warning, 2 = critical (close to breaking).
func get_tension_zone() -> int:
	if tension >= config.tension_critical_min:
		return 2
	if tension > config.tension_safe_max:
		return 1
	return 0


## True while the hooked fish is making a run.
func is_fish_running() -> bool:
	return state == State.REELING and _run_time > 0.0


## How close a slack line is to letting the fish go (0..1).
func get_slack_ratio() -> float:
	return clampf(_slack_time / maxf(_slack_limit, 0.01), 0.0, 1.0) if state == State.REELING else 0.0


## Meters of line out to the fish (or to the float before a bite).
func get_line_out() -> float:
	if state == State.REELING:
		return line_length
	return landing_distance


# --------------------------------------------------------------- fish AI hooks
## True once the minimum wait has passed (fish may bite from now on).
func is_bite_allowed() -> bool:
	return state == State.WAITING and _timer >= config.bite_wait_min


## True once the planned (random) bite time has passed.
func is_bite_due() -> bool:
	return state == State.WAITING and _timer >= _wait_time


## Seconds after landing when a bite was planned (the fish AI starts to
## help a little after this; see FishPopulation).
func get_planned_bite_time() -> float:
	return _wait_time


## Seconds since the float landed.
func get_wait_elapsed() -> float:
	return _timer if state == State.WAITING else 0.0


func ai_fish_approaching(fish: FishData) -> void:
	if state == State.WAITING:
		fish_approaching.emit(fish)
		var article: String = "An" if fish.display_name.substr(0, 1).to_upper() in ["A", "E", "I", "O", "U"] else "A"
		message.emit("%s %s is coming to look at your bait..." % [article, fish.display_name])


func ai_nibble() -> void:
	if state != State.WAITING:
		return
	if bobber != null:
		bobber.nibble()
	nibbled.emit()
	message.emit("Nibble... wait for it!")


## A fish took the bait. Returns false if a bite is not possible right now.
func ai_bite(fish: FishData, size_cm: float, girth: float = 1.0) -> bool:
	if state != State.WAITING or fish == null:
		return false
	current_fish = fish
	current_size_cm = size_cm
	current_girth = girth
	_bite()
	return true


func ai_message(text: String) -> void:
	if state == State.WAITING:
		message.emit(text)


## Picks which fish bites, by weight. reach: how far the cast landed (0..1,
## see get_cast_reach); long casts favour deep-water fish.
func choose_fish(reach: float) -> FishData:
	if debug_force_fish != null:
		return debug_force_fish
	var total: float = 0.0
	for fish in fish_pool:
		total += get_bite_weight(fish, reach)
	var roll: float = randf() * total
	for fish in fish_pool:
		roll -= get_bite_weight(fish, reach)
		if roll <= 0.0 and get_bite_weight(fish, reach) > 0.0:
			return fish
	return fish_pool.back() if not fish_pool.is_empty() else null


## How likely this fish is to be the one that bites (cast reach and time of
## day; 1.0: the location's weights, the water depth and hotspots where the
## bait is).
func get_bite_weight(fish: FishData, reach: float) -> float:
	var w: float = fish.get_spawn_weight(reach)
	if site != null:
		w = site.get_base_bite_weight(fish, reach) * site.get_place_factor(fish, _bait_point())
	if clock != null:
		w *= fish.get_activity(clock.get_period())
		if site != null:
			w *= site.get_activity_multiplier(fish, clock.get_period())
	return w * get_bait_attraction(fish)


## 1.0: size class weights for a fish met now: the cast-distance bias x the
## location's sizes for it x the hotspot the bait is in.
func get_fish_size_bias(fish: FishData) -> PackedFloat32Array:
	var bias: PackedFloat32Array = config.get_size_bias(get_cast_reach())
	return site.get_size_bias(fish, _bait_point(), bias) if site != null else bias


## Where the bait is in the water (the float), else where the cast landed.
func _bait_point() -> Vector3:
	if bobber != null and state in [State.WAITING, State.BITE]:
		return bobber.get_rest_position()
	return landing_point


## 1.0: running water drifts a resting float downstream, up to
## current_drift_max from where it landed (a natural drift; the bait still
## counts as resting).
func _drift(delta: float) -> void:
	if site == null or bobber == null or state != State.WAITING:
		return
	var loc := site.get_location()
	var v: Vector2 = loc.get_current_velocity() * loc.current_drift_speed
	if v.length_squared() < 0.000001:
		return
	var pos: Vector3 = bobber.get_rest_position()
	var next := pos + Vector3(v.x, 0.0, v.y) * delta
	var off := Vector2(next.x - _drift_anchor.x, next.z - _drift_anchor.z)
	if off.length() > loc.current_drift_max:
		return  # the line holds it there
	next = _clamp_to_area(next)
	next.y = water_height
	bobber.slide_to(next)
	landing_point = next
	var origin := _cast_origin()
	landing_distance = Vector2(next.x - origin.x, next.z - origin.z).length()


## The bait currently on the rod (the loadout's, or the default earthworm).
func get_equipped_bait() -> BaitData:
	if loadout == null:
		loadout = load("res://data/equipment/default_loadout.tres") as FishingLoadout
	return loadout.bait if loadout != null else null


## Baits the player can choose from (0.8): the loadout's list, always
## including the equipped bait.
func get_available_baits() -> Array[BaitData]:
	get_equipped_bait()
	var list: Array[BaitData] = []
	if loadout != null:
		for b in loadout.available_baits:
			if b != null and not list.has(b):
				list.append(b)
		if loadout.bait != null and not list.has(loadout.bait):
			list.push_front(loadout.bait)
	return list


## Bait can only be changed on the dock, between casts (0.8).
func can_change_bait() -> bool:
	return can_change_equipment()


## Equip a bait for the next cast. Refused (false) while a cast or a fight
## is on: the bait in the water stays the one recorded with the catch.
func select_bait(bait: BaitData) -> bool:
	if bait == null or not can_change_bait():
		return false
	get_equipped_bait()
	if loadout == null:
		loadout = FishingLoadout.new()
	if loadout.bait == bait:
		return true
	loadout.bait = bait
	cast_bait = null  # before the next cast, "current" = the new bait
	bait_changed.emit(bait)
	message.emit("%s on the hook. %s" % [bait.display_name, bait.technique_hint])
	return true


# ------------------------------------------------------- rod & hook (0.9)
## The rod on the dock (the loadout's). Null = none (neutral stats).
func get_equipped_rod() -> RodData:
	get_equipped_bait()  # makes sure the loadout is loaded
	return loadout.rod if loadout != null else null


func get_equipped_hook() -> HookData:
	get_equipped_bait()
	return loadout.hook if loadout != null else null


## The rod of the current cast (before the first cast: the equipped one).
## Never null: no rod = a neutral one.
func get_current_rod() -> RodData:
	if cast_rod != null:
		return cast_rod
	var r := get_equipped_rod()
	return r if r != null else _neutral_rod


## The hook of the current cast; never null (no hook = a neutral one).
func get_current_hook() -> HookData:
	if cast_hook != null:
		return cast_hook
	var h := get_equipped_hook()
	return h if h != null else _neutral_hook


func get_available_rods() -> Array[RodData]:
	get_equipped_bait()
	var list: Array[RodData] = []
	if loadout != null:
		for r in loadout.available_rods:
			if r != null and not list.has(r):
				list.append(r)
		if loadout.rod != null and not list.has(loadout.rod):
			list.push_front(loadout.rod)
	return list


func get_available_hooks() -> Array[HookData]:
	get_equipped_bait()
	var list: Array[HookData] = []
	if loadout != null:
		for h in loadout.available_hooks:
			if h != null and not list.has(h):
				list.append(h)
		if loadout.hook != null and not list.has(loadout.hook):
			list.push_front(loadout.hook)
	return list


## Rod and hook (like the bait) only change on the dock, between casts:
## never while casting, waiting, at a bite, in a fight or on the results.
func can_change_equipment() -> bool:
	return state == State.IDLE


func select_rod(new_rod: RodData) -> bool:
	if new_rod == null or not can_change_equipment():
		return false
	get_equipped_bait()
	if loadout == null:
		loadout = FishingLoadout.new()
	if loadout.rod != new_rod:
		loadout.rod = new_rod
		cast_rod = null
		equipment_changed.emit(loadout.rod, loadout.hook)
		message.emit("%s ready. %s" % [new_rod.display_name, new_rod.summary])
	return true


func select_hook(new_hook: HookData) -> bool:
	if new_hook == null or not can_change_equipment():
		return false
	get_equipped_bait()
	if loadout == null:
		loadout = FishingLoadout.new()
	if loadout.hook != new_hook:
		loadout.hook = new_hook
		cast_hook = null
		equipment_changed.emit(loadout.rod, loadout.hook)
		message.emit("%s tied on. %s" % [new_hook.display_name, new_hook.summary])
	return true


## Chance (0..1) that setting the hook now fails, for a fish this long and
## a press this late in the window (0 = at once, 1 = at the last moment).
## 0 when the hook fits the fish: then a press inside the window always hooks.
func get_hook_miss_chance(size_cm: float, lateness: float = 0.0) -> float:
	var hook := get_current_hook()
	var misfit: float = 1.0 - hook.get_set_fit(size_cm)
	if misfit <= 0.0:
		return 0.0
	var chance: float = config.hook_miss_poor_fit * misfit * (1.0 + config.hook_miss_late * clampf(lateness, 0.0, 1.0))
	return clampf(chance / maxf(hook.hook_set_efficiency, 0.1), 0.0, config.hook_miss_max)


## Tension at which the line starts to overload with this rod.
func get_break_threshold() -> float:
	var m: float = get_current_rod().max_line_load_modifier
	return clampf(config.break_threshold + config.rod_load_threshold * (m - 1.0), config.tension_critical_min + 0.02, 0.995)


## Seconds an overloaded line holds with this rod before it snaps.
func get_break_time() -> float:
	return config.break_time * maxf(get_current_rod().max_line_load_modifier, 0.2)


## Works out the rod and hook factors for the fish just hooked (once per
## fight, so the per-frame fight update stays cheap).
func _apply_equipment() -> void:
	var r := get_current_rod()
	var d: float = fish_strength
	var ds: float = r.rod_strength - 0.5
	var df: float = r.rod_flexibility - 0.5
	_rod_load = maxf(0.2, 1.0 - config.rod_strength_load * ds * lerpf(0.5, 1.0, d))
	_rod_lift = maxf(0.2, 1.0 + config.rod_strength_lift * ds * d)
	_rod_spike = maxf(0.2, 1.0 - config.rod_flex_spike * df)
	_rod_build = maxf(0.2, 1.0 - config.rod_flex_build * df)
	_rod_drain = maxf(0.2, 1.0 - config.rod_flex_drain * df)
	_steer_power = lerpf(config.steer_power_range.x, config.steer_power_range.y, r.control_efficiency)
	_steer_cost = lerpf(1.3, 0.7, r.control_efficiency)
	_break_threshold = get_break_threshold()
	_break_time = get_break_time()
	hook_hold = get_current_hook().get_hold(current_size_cm)
	_slack_limit = config.escape_after_slack * clampf(hook_hold, config.hook_slack_hold_range.x, config.hook_slack_hold_range.y)
	_throw_pending = false
	steer_counter = 0.0


## Rolls whether a sudden move throws the hook (only when hook_hold < 1).
func _roll_hook_throw(base_chance: float) -> bool:
	if hook_hold >= 1.0 or state != State.REELING:
		return false
	var chance: float = base_chance * (1.0 - hook_hold) * lerpf(0.6, 1.4, tension) * _rod_spike * lerpf(0.7, 1.3, fish_strength)
	return randf() < chance


## For the HUD and tests: the rod factors of the current fight.
func get_rod_factors() -> Dictionary:
	return {"load": _rod_load, "lift": _rod_lift, "spike": _rod_spike, "build": _rod_build, "drain": _rod_drain,
			"steer": _steer_power, "break_threshold": _break_threshold, "break_time": _break_time,
			"slack_limit": _slack_limit, "hold": hook_hold}


## The bait of the current cast (before the first cast: the equipped one).
func get_current_bait() -> BaitData:
	return cast_bait if cast_bait != null else get_equipped_bait()


## How much the current bait appeals to a species (1 = neutral).
func get_bait_attraction(fish: FishData) -> float:
	var bait := get_current_bait()
	return bait.get_attraction(fish) if bait != null else 1.0


# ----------------------------------------------------------------- helpers
func _set_state(new_state: State) -> void:
	state = new_state
	# A hold only carries over into charging and reeling (press-and-hold to
	# hook and immediately reel). Anything else starts with the button "up".
	if new_state in [State.IDLE, State.CASTING, State.RESULT]:
		is_holding = false
	if new_state != State.WAITING:
		is_retrieving = false
	state_changed.emit(new_state)


func _reset_gear() -> void:
	charge = 0.0
	charge_falling = false
	reel_progress = 0.0
	tension = 0.0
	fish_pull = 0.0
	_run_time = 0.0
	line_length = 0.0
	overload = 0.0
	_overload_time = 0.0
	is_retrieving = false
	_approaching = false
	if fish_shadow != null:
		fish_shadow.visible = false
	if rod != null:
		rod.reset()
	if bobber != null:
		bobber.hang_from(rod)


## Straight ahead from the angler, turned by the aim.
func _cast_forward() -> Vector3:
	var forward := Vector3.FORWARD
	if cast_reference != null:
		var parent_basis: Basis = (cast_reference.get_parent() as Node3D).global_basis if cast_reference.get_parent() is Node3D else Basis.IDENTITY
		forward = parent_basis * (Basis(Vector3.UP, _base_yaw) * Vector3.FORWARD)
	forward.y = 0.0
	return forward.normalized().rotated(Vector3.UP, -aim_angle)


## Keeps a point on the water inside the fishing area.
func _clamp_to_area(p: Vector3) -> Vector3:
	p.x = clampf(p.x, fishing_area_min.x, fishing_area_max.x)
	p.z = clampf(p.z, fishing_area_min.y, fishing_area_max.y)
	return p


## The point on the water directly below the rod tip.
## Where casts start (rod tip at the water line): HUD distances measure from here.
func get_cast_origin() -> Vector3:
	return _cast_origin()


func _cast_origin() -> Vector3:
	if _fight_origin_ok and state in [State.REELING, State.RESULT]:
		return _fight_origin
	var origin := Vector3.ZERO
	if rod != null:
		origin = rod.get_rest_tip_position()
	elif cast_reference != null:
		origin = cast_reference.global_position
	origin.y = water_height
	return origin


## Where a hooked fish ends up: just in front of the rod, along the line.
func _shore_point() -> Vector3:
	var dir: Vector3 = _line_dir if state in [State.REELING, State.RESULT] else _cast_forward()
	return _cast_origin() + dir * config.catch_distance


func _shadow_target() -> Vector3:
	return landing_point + Vector3(0.0, -0.3, 0.0)


func _place_shadow(pos: Vector3) -> void:
	if fish_shadow == null:
		return
	var previous: Vector3 = fish_shadow.global_position
	fish_shadow.global_position = pos
	var dir: Vector3 = pos - previous
	dir.y = 0.0
	if dir.length_squared() > 0.000001:
		fish_shadow.global_rotation.y = atan2(dir.x, dir.z)


func _move_shadow_to_bait(delta: float) -> void:
	if fish_shadow != null and fish_shadow.visible:
		var target := _shadow_target() + Vector3(sin(_timer * 30.0) * 0.05, 0.0, 0.0)
		_place_shadow(fish_shadow.global_position.lerp(target, minf(1.0, delta * 10.0)))
