class_name FishPopulation
extends Node3D
## All the fish swimming in the lake, and the rules between them:
## - spawns each species (FishData.population fish of each),
## - several fish (any species) can be interested in one bait at once
##   (max_interested): one is AT the bait (`engaged`: inspects, nibbles,
##   may bite), the others WATCH from their own spots around it. Watchers
##   take over when the bait is free, may push a smaller / shyer fish away,
##   or dart in and snatch the bait; some lose interest and leave,
## - 0.7: decides interest and strikes by the bait's APPEAL SCORE
##   (BaitAppeal: bait, the player's presentation, species preferences,
##   time of day, crowd, size fit, minus distance and a near-dock penalty)
##   against each fish's caution threshold. Sequence (FishAgent states):
##   WANDER (IDLE/WANDERING) -> NOTICE (DETECTING) -> FOLLOW (APPROACHING)
##   -> INSPECT (INSPECTING) -> STRIKE (STRIKING) -> BITE (BITING) -> HOOKED,
## - only one fish can bite / be hooked; when it does, the others scatter,
##   look around a moment, or swim on,
## - cast distance sets the sizes: fish brought in for a cast get a size
##   rolled with FishingConfig.get_size_bias (long casts, bigger fish),
## - when the planned bite time passes with no fish interested, one is
##   brought nearer (it still decides by appeal); only much later
##   (forced_bite_after x ai_failsafe_time), as a safety net against AI
##   deadlocks, is a fish sent that always strikes,
## - tells the FishingController about nibbles and bites, and moves the
##   hooked fish while the player reels.

signal fish_noticed_bait(agent: FishAgent)
signal fish_ignored_bait(agent: FishAgent)
signal fish_approached_bait(agent: FishAgent)
signal fish_left_bait(agent: FishAgent, hesitated: bool)
signal fish_took_bait(agent: FishAgent)
## A special encounter (see SpecialEncounter) appeared.
signal special_encounter_started(encounter: SpecialEncounter, node: Node3D)
## A waiting fish pushed in (displaced the fish at the bait) or snatched it.
signal fish_competed(winner: FishAgent, loser: FishAgent, snatched: bool)
## A hooked fish leaping: kind = "exit" (breaks the surface), "land" (crashes
## back in) or "under" (back under water). For splashes, sounds, camera.
signal fish_breached(agent: FishAgent, position: Vector3, kind: String)

@export var controller: FishingController
@export var bait: FishingBait
@export var environment: UnderwaterEnvironment
## Every kind of fish living here (catchable or not).
@export var species: Array[FishData] = []
## Optional in-game clock: how many fish are around and how active they
## are follows FishData.activity_by_period.
@export var clock: GameClock
## 1.0: the fishing location (fish numbers, sizes, depth preferences,
## hotspots, clarity). Empty = the original lake rules. Set by the site.
@export var site: FishingSite
## Rare time-of-day events (none yet; see SpecialEncounter).
@export var special_encounters: Array[SpecialEncounter] = []
## Fish leaving because of the time of day only vanish this far from the
## bait (out of sight in the murky water).
@export var presence_hide_distance: float = 8.0
@export_group("Area")
@export var swim_area_min: Vector2 = Vector2(-14.0, -38.0)
@export var swim_area_max: Vector2 = Vector2(14.0, -2.0)
## Deep-water fish (FishData.prefers_deep_water) live beyond this z.
@export var deep_zone_z: float = -13.0
## 1.0: ...and not beyond this z (a river channel has a far bank too).
## -1000 = no far edge (the lake).
@export var deep_zone_far_z: float = -1000.0
@export var water_height: float = 0.0
@export_group("Liveliness")
## When the bait lands, fish farther than this may be moved closer (out of
## sight), so the underwater view is never empty.
@export var gather_distance: float = 14.0
@export_range(0.0, 1.0) var gather_chance: float = 0.55
## Distance range at which a sent fish starts its approach.
@export var summon_distance: Vector2 = Vector2(3.5, 5.5)
@export_group("Bait attraction")
## Most fish interested in one bait at the same time.
@export var max_interested: int = 4
## Watching fish wait this far from the bait (m, plus their body length).
@export var watch_distance: Vector2 = Vector2(0.55, 1.3)
## How long a watching fish waits before it may give up (s, random).
@export var watch_time: Vector2 = Vector2(6.0, 16.0)
## Each fish already interested makes others this much more curious
## (fish notice other fish feeding).
@export var crowd_curiosity: float = 0.18
## Chance that a watcher pushes away a fish at the bait that is clearly
## smaller or shyer than itself (per check).
@export_range(0.0, 1.0) var push_in_chance: float = 0.16
## After a bite: chance that the other interested fish dart off in fright
## (shy fish more often); the rest look around a moment or swim on.
@export_range(0.0, 1.0) var bite_scare_chance: float = 0.5
@export_range(0.0, 1.0) var bite_linger_chance: float = 0.35
## With no fish interested after the planned bite time, bring one nearer
## every this many seconds (it is not forced to bite).
@export var attract_interval: float = 6.0
## Fraction of FishingConfig.ai_failsafe_time after the planned bite time
## when a fish is sent that always bites (safety net only, 0.7: ~70 s).
@export_range(0.0, 1.0) var forced_bite_after: float = 0.75

@export_group("Performance (1.0.1)")
## Most fish created at once (all species together). With more species than
## that, every species' numbers are scaled down evenly (each keeps at least
## one). The low-quality profile (LocationEnvironment.is_low_quality) uses
## max_fish_low_quality.
@export var max_fish: int = 42
@export var max_fish_low_quality: int = 28
## Fish farther than this from the bait (and just swimming around) update
## their steering forces (edges, rocks, neighbours, school) only every
## far_steer_interval frames; near fish every frame.
@export var far_steer_distance: float = 9.0
@export var far_steer_interval: int = 4

var agents: Array[FishAgent] = []
## The fish at the bait (going for it, inspecting it, holding it, hooked).
var engaged: FishAgent
## Every fish interested in the bait right now (engaged one included).
var interested: Array[FishAgent] = []
## A caught fish hanging from the line during the catch shot.
var landed: FishAgent
## Counters, for testing and tuning.
var stats := {"noticed": 0, "ignored": 0, "approached": 0, "summoned": 0, "hesitated": 0, "left": 0, "nibbles": 0, "bites": 0,
		"watching": 0, "max_interested": 0, "species_together": 0, "pushed_in": 0, "snatched": 0, "gave_up": 0,
		"scattered": 0, "lingered": 0, "attracted": 0, "forced": 0, "natural_bites": 0, "resized": 0,
		"struck": 0, "eager_strikes": 0, "inspect_spooked": 0, "lost_interest": 0, "spooked_after_escape": 0}

var _rng := RandomNumberGenerator.new()
var _budget_scale: float = 1.0
## Schooling species share a target that moves around: {FishData: Vector3}.
var _school_targets: Dictionary = {}
var _school_timers: Dictionary = {}
var _summon_cooldown: float = 0.0
var _attract_cooldown: float = 0.0
var _bite_spot: Vector3
var _obstacles: Array = []
var _activity: Dictionary = {}       # FishData -> float
var _presence_timer: float = 0.0
var _encounter_timers: Dictionary = {}  # SpecialEncounter -> seconds to next check
var _encounter_nodes: Dictionary = {}   # SpecialEncounter -> Array of nodes


func _ready() -> void:
	_rng.randomize()
	if environment != null:
		_obstacles = environment.get_obstacles()
	# 1.0.1: fit every species into the fish budget (scaled evenly).
	_budget_scale = 1.0
	var budget: int = max_fish_low_quality if LocationEnvironment.is_low_quality() else max_fish
	for step in 40:
		if budget <= 0 or _spawn_total() <= budget:
			break
		_budget_scale *= 0.96
	for fish in species:
		# Enough individuals for the busiest time of day; extras stay away.
		for i in _spawn_count(fish):
			_spawn(fish)
	_refresh_activity()
	_update_presence(true)
	if clock != null:
		clock.period_changed.connect(_on_period_changed)
	if controller != null:
		controller.cast_landed.connect(_on_cast_landed)
		controller.fish_hooked.connect(_on_fish_hooked)
		controller.fish_surged.connect(_on_fish_surged)
		controller.fish_caught.connect(_on_fish_caught)
		controller.fish_escaped.connect(_on_fish_escaped)
		controller.state_changed.connect(_on_state_changed)


func _process(delta: float) -> void:
	_summon_cooldown = maxf(0.0, _summon_cooldown - delta)
	_attract_cooldown = maxf(0.0, _attract_cooldown - delta)
	_update_schools(delta)
	_presence_timer -= delta
	if _presence_timer <= 0.0:
		_presence_timer = 1.0
		_update_presence(false)
	_update_encounters(delta)
	_tidy_interest()
	if not is_active() or controller.state != FishingController.State.WAITING:
		return
	if engaged != null and not engaged.is_engaged():
		engaged = null
	var overdue: float = controller.get_wait_elapsed() - controller.get_planned_bite_time()
	if engaged == null and _summon_cooldown <= 0.0 and overdue >= controller.config.ai_failsafe_time * forced_bite_after:
		_summon()  # safety net: a fish that always bites
	elif interested.is_empty() and _attract_cooldown <= 0.0 and overdue >= 0.0:
		_attract()  # bring a fish nearer; it decides for itself


# ================================================================ queries
func bait_available() -> bool:
	return is_active() and controller.state == FishingController.State.WAITING \
			and bait != null and bait.is_in_water()


## The fish only go for the bait when the controller uses this population.
## (With FishingController.fish_ai empty they just swim around.)
func is_active() -> bool:
	return controller != null and controller.fish_ai == self


func bait_position() -> Vector3:
	return bait.get_bait_position() if bait != null else Vector3.ZERO


## Where the hooked fish is pulled to: below the float.
func hooked_anchor() -> Vector3:
	# 0.9.1: in the fight the fish is where the controller's line ends (the
	# float now sits where the line enters the water, between rod and fish).
	var p: Vector3
	if controller.state == FishingController.State.REELING:
		p = controller.get_fish_line_point()
	else:
		p = controller.bobber.global_position if controller.bobber != null else bait_position()
	return Vector3(p.x, water_height - 0.55, p.z)


## Where a landed fish hangs by its mouth: lifted on the line out of the
## water where the reeling ended (in front of the jetty, over open water).
## Long fish are lifted higher.
func catch_hang_point() -> Vector3:
	var p: Vector3 = controller._shore_point() if controller != null else bait_position()
	var length: float = landed.body_length if landed != null else 0.3
	return Vector3(p.x, water_height + clampf(0.55 + length * 0.55, 0.6, 1.45), p.z)


## Horizontal direction from a landed fish toward where it is shown from:
## from the lake side, a little to the right, with the jetty behind it.
func catch_view_direction() -> Vector3:
	var to_lake: Vector3 = catch_hang_point() - angler_position()
	to_lake.y = 0.0
	if to_lake.length_squared() < 0.001:
		return Vector3.FORWARD
	return to_lake.normalized().rotated(Vector3.UP, -0.5)


## The angler's eye position (the jetty camera).
func angler_position() -> Vector3:
	if controller != null and controller.cast_reference != null:
		return controller.cast_reference.global_position
	return Vector3(0.0, 2.0, 3.0)


## Horizontal direction pointing away from the angler.
func away_from_shore() -> Vector3:
	var origin: Vector3 = controller._cast_origin() if controller != null else Vector3.ZERO
	var d: Vector3
	if controller != null and controller.state == FishingController.State.REELING:
		d = controller.get_fish_line_point() - origin
	else:
		d = (controller.bobber.global_position if controller.bobber != null else bait_position()) - origin
	d.y = 0.0
	return d.normalized() if d.length_squared() > 0.001 else Vector3.FORWARD


func bottom_height(x: float, z: float) -> float:
	return environment.get_height(x, z) if environment != null else -3.0


func get_agents_in_state(state: FishAgent.State) -> Array[FishAgent]:
	var out: Array[FishAgent] = []
	for a in agents:
		if a.state == state:
			out.append(a)
	return out


# ================================================================ time of day
## Activity of a species right now (1 without a clock).
func activity_of(fish: FishData) -> float:
	return _activity.get(fish, 1.0)


## How many of a species should be in the lake at this time of day.
func desired_count(fish: FishData) -> int:
	return roundi(population_of(fish) * clampf(activity_of(fish), 0.0, 1.5))


## 1.0: FishData.population x the location's multiplier (1.0.1: x the
## fish budget's scale).
func population_of(fish: FishData) -> float:
	var e: LocationFish = site.get_entry(fish) if site != null else null
	return fish.population * (e.population_multiplier if e != null else 1.0) * _budget_scale


## Fish of a species created at the start (enough for its busiest time).
func _spawn_count(fish: FishData) -> int:
	return maxi(1, ceili(population_of(fish) * minf(_peak_activity(fish), 1.5)))


func _spawn_total() -> int:
	var n: int = 0
	for fish in species:
		n += _spawn_count(fish)
	return n


func _peak_activity(fish: FishData) -> float:
	var peak: float = 1.0
	for a in fish.activity_by_period:
		peak = maxf(peak, a)
	return peak


## True if this fish is far from the bait and only swimming around: its
## steering forces may be updated less often (1.0.1).
func is_far_fish(agent: FishAgent) -> bool:
	if agent.state != FishAgent.State.WANDERING and agent.state != FishAgent.State.IDLE:
		return false
	return agent.global_position.distance_squared_to(bait_position()) > far_steer_distance * far_steer_distance


## 1.0: size class weights for a fish spawning here (empty = normal sizes).
func spawn_size_bias(fish: FishData) -> PackedFloat32Array:
	return site.get_spawn_size_bias(fish) if site != null else PackedFloat32Array()


## How many of a species are in the lake now (visible, not landed).
func present_count(fish: FishData) -> int:
	var n := 0
	for a in agents:
		if a.data == fish and a.visible and a.state != FishAgent.State.CAUGHT:
			n += 1
	return n


func _on_period_changed(_period: int) -> void:
	_refresh_activity()
	_update_presence(false)
	for e in special_encounters:
		_encounter_timers[e] = 0.0  # check right away in a new period


func _refresh_activity() -> void:
	var period: int = clock.get_period() if clock != null else -1
	for fish in species:
		_activity[fish] = fish.get_activity(period) if period >= 0 else 1.0
		if site != null:
			_activity[fish] *= site.get_activity_multiplier(fish, period)
	for a in agents:
		a.activity = activity_of(a.data)


## Fish arrive or leave to match the time of day. Leaving fish only vanish
## when far from the bait; arriving fish appear far away and swim in.
func _update_presence(immediate: bool) -> void:
	var b: Vector3 = bait_position()
	if site != null:
		# 1.0: fish in a hotspot that suits them are a little livelier.
		for a in agents:
			a.activity = activity_of(a.data) * site.get_local_activity(a.data, a.global_position)
	for fish in species:
		var want: int = desired_count(fish)
		var have: int = present_count(fish)
		if have > want:
			var candidates: Array[FishAgent] = []
			for a in agents:
				if a.data == fish and a.visible and a.is_available() and a != engaged and not interested.has(a):
					candidates.append(a)
			candidates.sort_custom(func(x: FishAgent, y: FishAgent) -> bool:
				return x.global_position.distance_to(b) > y.global_position.distance_to(b))
			for a in candidates:
				if have <= want:
					break
				if immediate or a.global_position.distance_to(b) > presence_hide_distance:
					a.away = true
					a.leaving = false
					a.put_away()
					have -= 1
				elif not a.leaving:
					# Swim off first; it vanishes once out of sight.
					a.leaving = true
					a.ignore_timer = 120.0
					a.target_point = random_swim_point(a)
					if a.state == FishAgent.State.IDLE:
						a._set_state(FishAgent.State.WANDERING, 0.0)
		elif have < want:
			for a in agents:
				if have >= want:
					break
				if a.data == fish and a.leaving and a.visible:
					a.leaving = false  # changed its mind: stays
					a.ignore_timer = 0.0
			for a in agents:
				if have >= want:
					break
				if a.data == fish and a.away and not a.visible:
					a.away = false
					if immediate:
						a.visible = true
					else:
						_respawn(a)
					have += 1


func _update_encounters(delta: float) -> void:
	if clock == null or special_encounters.is_empty():
		return
	var period: int = clock.get_period()
	for e in special_encounters:
		if e == null or e.scene == null or not e.is_active_in(period):
			continue
		_encounter_timers[e] = float(_encounter_timers.get(e, 0.0)) - delta
		if _encounter_timers[e] > 0.0:
			continue
		_encounter_timers[e] = e.check_interval
		var active: Array = (_encounter_nodes.get(e, []) as Array).filter(func(n: Variant) -> bool: return is_instance_valid(n))
		_encounter_nodes[e] = active
		if active.size() >= e.max_active or _rng.randf() >= e.chance:
			continue
		var node := e.scene.instantiate() as Node3D
		if node == null:
			continue
		add_child(node)
		var spot := Vector3(_rng.randf_range(swim_area_min.x, swim_area_max.x), 0.0, _rng.randf_range(swim_area_min.y, swim_area_max.y))
		spot.y = (bottom_height(spot.x, spot.z) + water_height) * 0.5
		node.global_position = spot
		active.append(node)
		special_encounter_started.emit(e, node)


## A random point the fish likes to swim to (deep fish stay deep; when the
## bait is in the water, fish drift around its area).
func random_swim_point(agent: FishAgent) -> Vector3:
	if agent.leaving:
		# Heading away from the bait, out of sight.
		var b := bait_position()
		var far := Vector3.ZERO
		for i in 12:
			far = Vector3(_rng.randf_range(swim_area_min.x, swim_area_max.x), 0.0, _rng.randf_range(swim_area_min.y, swim_area_max.y))
			if Vector2(far.x - b.x, far.z - b.z).length() > presence_hide_distance + 4.0:
				break
		far.y = _random_height(agent, far)
		return clamp_to_area(far, agent)
	if agent.data.schooling >= 0.5:
		var t: Vector3 = _school_target(agent.data)
		return clamp_to_area(t + Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.2, 0.2),
				_rng.randf_range(-0.5, 0.5)), agent)
	var x: float
	var z: float
	if bait_available() and _rng.randf() < 0.5 and _zone_ok(agent, bait_position().z):
		var b := bait_position()
		var a: float = _rng.randf() * TAU
		var r: float = _rng.randf_range(2.0, 9.0)
		x = b.x + cos(a) * r
		z = b.z + sin(a) * r
	else:
		var xz: Vector2 = _area_point(agent.data)
		x = xz.x
		z = xz.y
	var p := Vector3(x, 0.0, z)
	p.y = _random_height(agent, p)
	return clamp_to_area(p, agent)


func clamp_to_area(p: Vector3, agent: FishAgent) -> Vector3:
	p.x = clampf(p.x, swim_area_min.x, swim_area_max.x)
	p.z = clampf(p.z, swim_area_min.y, swim_area_max.y)
	if agent.data.prefers_deep_water and engaged != agent:
		p.z = minf(p.z, deep_zone_z + 4.0)
		p.z = maxf(p.z, deep_zone_far_z - 4.0)
	var lo: float = bottom_height(p.x, p.z) + agent.data.swim_height.x
	var hi: float = minf(bottom_height(p.x, p.z) + agent.data.swim_height.y, water_height - 0.3)
	p.y = clampf(p.y, lo, maxf(lo, hi))
	return p


# ================================================================ steering help
## Pushes away from the area edges, the bottom, the surface and rocks.
func avoidance(agent: FishAgent) -> Vector3:
	var p := agent.global_position
	var push := Vector3.ZERO
	var margin := 2.5
	if p.x < swim_area_min.x + margin:
		push.x += (swim_area_min.x + margin - p.x) / margin
	if p.x > swim_area_max.x - margin:
		push.x -= (p.x - (swim_area_max.x - margin)) / margin
	if p.z < swim_area_min.y + margin:
		push.z += (swim_area_min.y + margin - p.z) / margin
	if p.z > swim_area_max.y - margin:
		push.z -= (p.z - (swim_area_max.y - margin)) / margin
	if agent.data.prefers_deep_water and agent.state in [FishAgent.State.WANDERING, FishAgent.State.IDLE] \
			and p.z > deep_zone_z + 2.0:
		push.z -= 0.6
	elif agent.data.prefers_deep_water and agent.state in [FishAgent.State.WANDERING, FishAgent.State.IDLE] \
			and p.z < deep_zone_far_z - 2.0:
		push.z += 0.6
	var bottom := bottom_height(p.x, p.z)
	var engaged_state := agent.state in [FishAgent.State.APPROACHING, FishAgent.State.INSPECTING, FishAgent.State.STRIKING,
			FishAgent.State.BITING, FishAgent.State.WATCHING]
	if not engaged_state:
		var lo: float = bottom + agent.data.swim_height.x
		var hi: float = minf(bottom + agent.data.swim_height.y, water_height - 0.35)
		if p.y < lo:
			push.y += clampf((lo - p.y) * 2.0, 0.0, 1.0)
		elif p.y > hi:
			push.y -= clampf((p.y - hi) * 2.0, 0.0, 1.0)
	# Look ahead for the bottom.
	var ahead := p + agent.heading * maxf(agent.body_length * 2.0, 0.6)
	if ahead.y < bottom_height(ahead.x, ahead.z) + 0.2:
		push.y += 0.8
	for o in _obstacles:
		var c: Vector3 = o["center"]
		var to: Vector3 = p - c
		var d: float = to.length() - float(o["radius"]) - agent.body_length * 0.5
		if d < 0.8:
			to.y = maxf(to.y, 0.0)
			push += to.normalized() * (0.8 - d) / 0.8 * 1.5
	return push


func separation(agent: FishAgent) -> Vector3:
	var push := Vector3.ZERO
	for other in agents:
		if other == agent or not other.visible:
			continue
		var to: Vector3 = agent.global_position - other.global_position
		var min_d: float = (agent.body_length + other.body_length) * 0.6
		var d2: float = to.length_squared()
		if d2 >= min_d * min_d:
			continue
		var d: float = sqrt(d2)
		if d > 0.0001:
			push += to / d * (min_d - d) / min_d
	return push


## Alignment + cohesion with nearby fish of the same kind.
func schooling_force(agent: FishAgent) -> Vector3:
	var center := Vector3.ZERO
	var heading := Vector3.ZERO
	var count := 0
	var radius: float = lerpf(1.5, 4.0, agent.data.schooling)
	for other in agents:
		if other == agent or other.data != agent.data or not other.visible:
			continue
		if other.global_position.distance_squared_to(agent.global_position) < radius * radius:
			center += other.global_position
			heading += other.heading
			count += 1
	if count == 0:
		return Vector3.ZERO
	center /= count
	var cohesion := (center - agent.global_position) / radius
	return heading.normalized() * 0.8 + cohesion * 1.2


func keep_inside(agent: FishAgent) -> void:
	var p := agent.global_position
	p.x = clampf(p.x, swim_area_min.x - 1.0, swim_area_max.x + 1.0)
	p.z = clampf(p.z, swim_area_min.y - 1.0, swim_area_max.y + 1.0)
	p.y = clampf(p.y, bottom_height(p.x, p.z) + 0.06 + agent.body_length * 0.1, water_height - 0.12)
	agent.global_position = p


# ================================================================ decisions
func notice(agent: FishAgent) -> void:
	stats["noticed"] += 1
	fish_noticed_bait.emit(agent)


## After DETECTING (NOTICE): does the fish care about the bait? It follows
## when the appeal score at its distance reaches follow_ratio x its caution
## threshold. If another fish is already at it, it waits nearby (WATCHING).
func decide_interest(agent: FishAgent) -> void:
	var allowed: bool = agent.data.catchable and (controller.debug_force_fish == null
			or controller.debug_force_fish == agent.data)
	if allowed and interested.size() < max_interested and wants_bait(agent, controller.config.follow_ratio):
		if engaged == null:
			claim_bait(agent)
			agent.approach()
		else:
			start_watching(agent)
		return
	stats["ignored"] += 1
	fish_ignored_bait.emit(agent)
	agent.ignore_timer = agent.data.ignore_cooldown * _rng.randf_range(0.6, 1.4)
	agent.target_point = random_swim_point(agent)
	agent._set_state(FishAgent.State.WANDERING, 0.0)


## 0.8: the player is retrieving the bait right now.
func is_bait_moving() -> bool:
	return controller != null and controller.presentation.is_moving()


## The appeal score breakdown (BaitAppeal.evaluate) for this fish now.
## distance < 0: its real distance to the bait (mouth to bait).
func appeal_of(agent: FishAgent, distance: float = -1.0) -> Dictionary:
	if distance < 0.0:
		distance = agent.get_mouth_position().distance_to(bait_position())
	var others: int = interested.size() - (1 if interested.has(agent) else 0)
	var ctx := {
		"distance": distance,
		"activity": agent.activity,
		"crowd": others,
		"size_fit": size_fit(agent),
		"attracted": agent.attracted,
		"dock_distance": controller.landing_distance,
	}
	var out: Dictionary = BaitAppeal.evaluate(controller.get_current_bait(), agent.data, controller.presentation, ctx, controller.config)
	if site != null:
		# 1.0: a hotspot that suits this species adds a few points.
		var pts: float = site.get_appeal_points(agent.data, bait_position())
		out["location"] = pts
		out["total"] = float(out["total"]) + pts
	return out


## This fish's caution threshold (points it needs to strike).
func threshold_of(agent: FishAgent) -> float:
	var t: float = BaitAppeal.threshold(agent.data, agent.boldness, controller.config)
	return t + site.get_caution_offset() if site != null else t


## Appeal score minus the threshold x ratio (no randomness).
func appeal_margin(agent: FishAgent, ratio: float = 1.0, distance: float = -1.0) -> float:
	return float(appeal_of(agent, distance)["total"]) - threshold_of(agent) * ratio


## One decision with a little randomness (appeal_noise): does the score
## reach ratio x the threshold?
func wants_bait(agent: FishAgent, ratio: float = 1.0, distance: float = -1.0) -> bool:
	var noise: float = controller.config.appeal_noise
	return appeal_margin(agent, ratio, distance) + _rng.randf_range(-noise, noise) >= 0.0


## A lively bait (twitched or moving) is noticed from farther away.
func detection_scale() -> float:
	if controller == null:
		return 1.0
	var s: float = 1.0 + controller.config.motion_detection_bonus * controller.presentation.liveliness()
	return s * site.get_detection_factor() if site != null else s


## How well this fish's size class suits the cast distance (long casts suit
## big fish): FishingConfig.get_size_bias, normalised, 0.5..1.6.
func size_fit(agent: FishAgent) -> float:
	var bias: PackedFloat32Array = controller.config.get_size_bias(controller.get_cast_reach())
	var mean: float = 0.0
	for b in bias:
		mean += b
	mean /= maxf(bias.size(), 1)
	return clampf(bias[agent.size_class] / maxf(mean, 0.001), 0.5, 1.6)


func claim_bait(agent: FishAgent) -> bool:
	if engaged != null and engaged != agent:
		return false
	engaged = agent
	_add_interested(agent)
	stats["approached"] += 1
	fish_approached_bait.emit(agent)
	if controller != null:
		controller.ai_fish_approaching(agent.data)
	return true


func release_bait(agent: FishAgent) -> void:
	interested.erase(agent)
	if engaged == agent:
		engaged = null
		if bait != null and bait.holder == agent:
			bait.holder = null


## The hooked fish (null if none): the one the controller and camera follow.
func get_hooked() -> FishAgent:
	return engaged if engaged != null and engaged.state == FishAgent.State.HOOKED else null


# ================================================================ several fish at one bait
## An interested fish waits nearby because another fish is at the bait. It
## picks its own spot around the bait, away from the other watchers, on the
## side it came from.
func start_watching(agent: FishAgent) -> void:
	_add_interested(agent)
	var b := bait_position()
	var from := agent.global_position - b
	var angle: float = atan2(from.z, from.x)
	for i in 8:
		var clash := false
		for other in interested:
			if other != agent and other.state == FishAgent.State.WATCHING \
					and absf(wrapf(other.get_slot_angle() - angle, -PI, PI)) < 0.9:
				clash = true
				break
		if not clash:
			break
		angle += 0.9 * (1.0 if i % 2 == 0 else -1.0) * float(i + 1)
	var radius: float = _rng.randf_range(watch_distance.x, watch_distance.y) + agent.body_length * 0.8
	agent.watch(angle, radius, _rng.randf_range(watch_time.x, watch_time.y))
	stats["watching"] += 1
	if controller != null and engaged != null:
		controller.ai_message("A %s is circling too..." % agent.data.display_name if agent.data != engaged.data \
				else "Another %s is watching your bait..." % agent.data.display_name)


func stop_watching(agent: FishAgent) -> void:
	interested.erase(agent)


## Where a watcher hovers: its slot around the bait (or around where the
## bite happened, while it looks around after one).
func watch_point(agent: FishAgent, angle: float, radius: float) -> Vector3:
	var c: Vector3 = watch_focus()
	var p := c + Vector3(cos(angle), 0.0, sin(angle)) * radius
	p.y = c.y + sin(angle * 2.0 + agent._noise_phase) * 0.15
	p.x = clampf(p.x, swim_area_min.x, swim_area_max.x)
	p.z = clampf(p.z, swim_area_min.y, swim_area_max.y)
	p.y = clampf(p.y, bottom_height(p.x, p.z) + 0.15 + agent.body_length * 0.1, water_height - 0.3)
	return p


## What the watchers look at.
func watch_focus() -> Vector3:
	if bait_available():
		return bait_position()
	return _bite_spot


## A watcher's regular check: take a free bait, push in, snatch it, or give up.
func decide_watcher(agent: FishAgent, tired: bool) -> void:
	if not bait_available():
		return
	if engaged == null or not engaged.is_engaged():
		engaged = null
		if claim_bait(agent):
			agent.approach()
		return
	var front := engaged
	if front.state in [FishAgent.State.STRIKING, FishAgent.State.BITING, FishAgent.State.HOOKED]:
		return
	var eager: float = agent.boldness * clampf(agent.activity, 0.4, 1.5)
	# Sudden strike: darts past a fish dithering at the bait and takes it
	# (rare; only when the bait clearly beats its own threshold).
	var noise: float = controller.config.appeal_noise
	if controller.is_bite_allowed() and front.state == FishAgent.State.INSPECTING \
			and _rng.randf() < agent.data.snatch_chance * eager * size_fit(agent) \
			and appeal_margin(agent, 1.0, 0.0) + _rng.randf_range(-noise, noise) >= controller.config.eager_strike_margin:
		_displace(front, agent)
		engaged = agent
		stats["snatched"] += 1
		fish_competed.emit(agent, front, true)
		agent.snatch()
		return
	# Push in: a clearly bigger or bolder fish chases a smaller one away.
	var stronger: bool = agent.body_length > front.body_length * 1.2 or agent.boldness > front.boldness + 0.3
	if stronger and _rng.randf() < push_in_chance * eager:
		_displace(front, agent)
		engaged = agent
		stats["pushed_in"] += 1
		fish_competed.emit(agent, front, false)
		agent.approach()
		return
	# Gives up when tired of waiting, or when the bait stops appealing.
	var bored: bool = not wants_bait(agent, controller.config.follow_ratio, 0.0)
	if tired or (bored and _rng.randf() < 0.5) or _rng.randf() < (1.4 - clampf(agent.boldness, 0.0, 1.4)) * 0.05:
		stats["gave_up"] += 1
		if bored:
			stats["lost_interest"] += 1
		stop_watching(agent)
		agent.leave(false)


## The fish at the bait gives way: it backs off to watch, or swims away.
func _displace(front: FishAgent, by: FishAgent) -> void:
	if bait != null and bait.holder == front:
		bait.holder = null
	front.has_bait = false
	if engaged == front:
		engaged = null
	if _rng.randf() < 0.55 and interested.size() <= max_interested:
		var away := front.global_position - by.global_position
		front.watch(atan2(away.z, away.x), _rng.randf_range(watch_distance.x, watch_distance.y) + front.body_length,
				_rng.randf_range(watch_time.x, watch_time.y) * 0.6)
	else:
		interested.erase(front)
		front.leave(true, front.data.ignore_cooldown * 0.5)
	if controller != null:
		controller.ai_message("A bigger fish chased the %s off!" % front.data.display_name if by.body_length > front.body_length \
				else "A %s darted in!" % by.data.display_name)


## One fish bit: the others react - dart off, look around a moment, or swim on.
func _scatter_others(biter: FishAgent) -> void:
	_bite_spot = bait_position()
	for agent in interested.duplicate():
		if agent == biter:
			continue
		interested.erase(agent)
		var shy: float = clampf(1.3 - agent.boldness, 0.2, 1.0)
		var r: float = _rng.randf()
		if r < bite_scare_chance * shy:
			stats["scattered"] += 1
			agent.leave(true, _rng.randf_range(10.0, 20.0))
		elif r < bite_scare_chance * shy + bite_linger_chance:
			stats["lingered"] += 1
			agent.linger(_rng.randf_range(1.2, 3.0))
		else:
			agent.leave(false)
	# Fish close by that were not interested may startle at the splash.
	for agent in agents:
		if agent == biter or not agent.visible or agent.is_interested() or not agent.is_available():
			continue
		if agent.global_position.distance_to(_bite_spot) < 2.5 and _rng.randf() < 0.5:
			agent.leave(true, 8.0)


func _add_interested(agent: FishAgent) -> void:
	if not interested.has(agent):
		interested.append(agent)
	stats["max_interested"] = maxi(stats["max_interested"], interested.size())
	var kinds := {}
	for a in interested:
		kinds[a.data] = true
	if kinds.size() > 1:
		stats["species_together"] += 1


## Drops fish from the interested list once they are no longer interested.
func _tidy_interest() -> void:
	for a in interested.duplicate():
		if not is_instance_valid(a) or not a.visible or not (a.is_interested() or a.state == FishAgent.State.HOOKED):
			interested.erase(a)


## After INSPECTING: "strike", "hesitate" (back off, circle, look again) or
## "leave". It strikes when the appeal score reaches its threshold (with a
## little noise); close misses hesitate, poor baits are left.
func decide_after_inspection(agent: FishAgent) -> String:
	var bite_allowed: bool = controller.is_bite_allowed()
	var result := "leave"
	var noise: float = controller.config.appeal_noise
	var margin: float = appeal_margin(agent) + _rng.randf_range(-noise, noise)
	if agent.forced and bite_allowed:
		result = "strike"
	elif margin >= 0.0 and bite_allowed:
		result = "strike"
	elif agent.inspections < agent.data.max_inspections and (margin >= 0.0
			or (margin >= -controller.config.hesitate_margin and _rng.randf() < maxf(agent.data.hesitation_chance, 0.35))):
		result = "hesitate"  # close: it wants another look (the player can help)
	if result == "strike":
		stats["struck"] += 1
	elif result == "hesitate":
		stats["hesitated"] += 1
		fish_left_bait.emit(agent, true)
	else:
		stats["left"] += 1
		fish_left_bait.emit(agent, false)
		if controller != null:
			controller.ai_message("The %s lost interest..." % agent.data.display_name)
	return result


## While INSPECTING, every inspect_check_interval: the fish reacts to how the
## bait is worked right now. "strike" (very tempting), "spook" (the bait
## did something unnatural) or "" (keep looking).
func react_during_inspection(agent: FishAgent) -> String:
	var cfg := controller.config
	var margin: float = appeal_margin(agent)
	if margin <= -cfg.inspect_spook_margin and not agent.forced:
		stats["inspect_spooked"] += 1
		release_bait(agent)
		fish_left_bait.emit(agent, false)
		controller.ai_message("The %s got spooked!" % agent.data.display_name)
		return "spook"
	if controller.is_bite_allowed() and margin >= cfg.eager_strike_margin and _rng.randf() < cfg.eager_strike_chance:
		stats["eager_strikes"] += 1
		stats["struck"] += 1
		return "strike"
	return ""


func report_nibble(agent: FishAgent) -> void:
	if controller != null and controller.state == FishingController.State.WAITING:
		stats["nibbles"] += 1
		controller.ai_nibble()


## The fish's mouth reached the bait. Returns true if the bite counts.
func report_breach(agent: FishAgent, position: Vector3, kind: String) -> void:
	stats["jumps"] = stats.get("jumps", 0) + (1 if kind == "exit" else 0)
	fish_breached.emit(agent, position, kind)
	if controller != null:
		controller.on_fish_breach(kind, agent.size_ratio)


func report_bite(agent: FishAgent) -> bool:
	if engaged != null and engaged != agent:
		release_bait(agent)
		return false  # only the fish at the bait can take it
	if controller == null or not controller.ai_bite(agent.data, agent.size_cm, agent.girth):
		release_bait(agent)
		return false
	engaged = agent
	stats["bites"] += 1
	if not agent.forced:
		stats["natural_bites"] += 1
	if bait != null:
		bait.holder = agent
	_scatter_others(agent)
	fish_took_bait.emit(agent)
	return true


# ================================================================ events
func _on_cast_landed(_distance: float) -> void:
	interested.clear()
	if not is_active():
		return
	var p: Vector3 = controller.landing_point
	var bait_is_deep: bool = _in_deep_zone(p.z, 3.0)
	var gather: float = gather_chance + (site.get_gather_bonus(p) if site != null else 0.0)
	for agent in agents:
		if not agent.visible or agent.is_engaged():
			continue
		var d: float = Vector2(agent.global_position.x - p.x, agent.global_position.z - p.z).length()
		if d < 1.6:
			agent.leave(true, 3.0)  # the splash scares fish right below it
			continue
		if agent.data.prefers_deep_water and not bait_is_deep:
			continue
		if d > gather_distance and _rng.randf() < gather:
			# Brought in out of sight: its size follows the cast distance
			# (1.0: and the location / hotspot).
			agent.apply_size(agent.data.roll_size_cm(controller.get_fish_size_bias(agent.data)))
			stats["resized"] += 1
			_place_near(agent, p, _rng.randf_range(5.0, 11.0))
	# Bring one school of small fish past the bait, for life on screen.
	for fish in species:
		if fish.schooling < 0.5:
			continue
		var school: Array[FishAgent] = []
		for agent in agents:
			if agent.data == fish and agent.visible:
				school.append(agent)
		if school.is_empty():
			continue
		var a: float = _rng.randf() * TAU
		var center := p + Vector3(cos(a), 0.0, sin(a)) * _rng.randf_range(3.0, 6.0)
		var face := (p - center).rotated(Vector3.UP, _rng.randf_range(-1.2, 1.2))
		_school_targets[fish] = clamp_to_area(center + face.normalized() * 2.0, school[0])
		_school_timers[fish] = _rng.randf_range(5.0, 9.0)
		for agent in school:
			var spot := center + Vector3(_rng.randf_range(-0.6, 0.6), 0.0, _rng.randf_range(-0.6, 0.6))
			spot.y = _random_height(agent, spot)
			agent.teleport(clamp_to_area(spot, agent), face)
		break


func _on_fish_hooked(_fish: FishData) -> void:
	if engaged != null:
		engaged.hook()
		_scatter_others(engaged)


func _on_fish_surged() -> void:
	if engaged != null and engaged.state == FishAgent.State.HOOKED:
		engaged.surge()


func _on_fish_caught(_fish: FishData, _size: float) -> void:
	if engaged != null:
		var agent := engaged
		engaged = null
		agent.caught()
		landed = agent
		if bait != null:
			bait.holder = agent  # the hook stays in its mouth while it hangs
		if controller.rod != null:
			controller.rod.set_bend(clampf(0.15 + agent.body_length * 0.35, 0.15, 0.65))


## The landed fish is taken off the line (results closed): it leaves the
## lake and a new one swims in later.
func _put_away_landed() -> void:
	if landed == null:
		return
	var agent := landed
	landed = null
	if bait != null and bait.holder == agent:
		bait.holder = null
	agent.put_away()
	get_tree().create_timer(8.0).timeout.connect(_respawn.bind(agent))


## A fish that got away (missed hook set or lost in the fight) is spooked:
## it darts off and ignores the bait for a while (FishingConfig "Hook set").
func _on_fish_escaped(_fish: FishData, _reason: String) -> void:
	if engaged != null:
		var agent := engaged
		release_bait(agent)
		var cfg := controller.config
		var spook: float = cfg.missed_hook_spook_time if controller.last_escape_kind == "missed_hook" else cfg.fight_escape_spook_time
		stats["spooked_after_escape"] += 1
		agent.leave(true, spook)


func _on_state_changed(state: FishingController.State) -> void:
	if state != FishingController.State.RESULT:
		_put_away_landed()
	if state in [FishingController.State.IDLE, FishingController.State.CHARGING] and engaged != null:
		# The bait was pulled out of the water: the fish darts off.
		var agent := engaged
		release_bait(agent)
		if agent.state != FishAgent.State.CAUGHT:
			agent.leave(true, 6.0)
	if state == FishingController.State.CASTING:
		_summon_cooldown = 0.0
		for agent in agents:
			agent.forced = false


# ================================================================ helpers
func _spawn(fish: FishData) -> FishAgent:
	var agent := FishAgent.new()
	add_child(agent)
	agent.setup(fish, self, _rng)
	var xz: Vector2 = _area_point(fish)
	var x: float = xz.x
	var z: float = xz.y
	if fish.schooling >= 0.5:
		# Schools start together around their shared target.
		var c: Vector3 = _school_target(fish)
		x = c.x + _rng.randf_range(-0.8, 0.8)
		z = c.z + _rng.randf_range(-0.8, 0.8)
	var p := Vector3(x, 0.0, z)
	p.y = _random_height(agent, p)
	agent.global_position = clamp_to_area(p, agent)
	agents.append(agent)
	return agent


## No fish interested after the planned bite time: bring one (of a species
## chosen like a bite would be) nearer. It is not forced: it notices the
## bait and decides like any other fish.
func _attract() -> void:
	_attract_cooldown = attract_interval
	var fish: FishData = controller.choose_fish(controller.get_cast_reach())
	if fish == null:
		return
	var b := bait_position()
	var best: FishAgent
	var best_d: float = INF
	for agent in agents:
		if agent.data != fish or not agent.is_available() or not agent.visible or agent.ignore_timer > 0.0:
			continue
		var d: float = agent.global_position.distance_to(b)
		if d < best_d:
			best_d = d
			best = agent
	if best == null:
		return
	if best_d > summon_distance.y + 2.0:
		best.apply_size(fish.roll_size_cm(controller.get_fish_size_bias(fish)))
		stats["resized"] += 1
		_place_near(best, b, _rng.randf_range(summon_distance.y, summon_distance.y + 2.5), true)
	best.attracted = true
	best.target_point = clamp_to_area(b + (best.global_position - b).normalized() * 0.8, best)
	best._set_state(FishAgent.State.WANDERING, 0.0)
	stats["attracted"] += 1


## Safety net: a fish is sent that will bite (only when nothing else has
## worked for a long time - see forced_bite_after).
func _summon() -> void:
	var fish: FishData = controller.choose_fish(controller.get_cast_reach())
	if fish == null:
		return
	var b := bait_position()
	var best: FishAgent
	var best_d: float = INF
	for agent in agents:
		if agent.data != fish or not agent.is_available() or not agent.visible:
			continue
		var d: float = agent.global_position.distance_to(b)
		if d < best_d:
			best_d = d
			best = agent
	if best == null:
		_summon_cooldown = 2.0
		return
	if best_d > summon_distance.y + 1.0:
		_place_near(best, b, _rng.randf_range(summon_distance.x, summon_distance.y), true)
	best.forced = true
	best.ignore_timer = 0.0
	stats["summoned"] += 1
	stats["forced"] += 1
	_summon_cooldown = 3.0
	if claim_bait(best):
		best.approach()


## Moves a fish to a spot at `distance` from a point (in front of the angler
## if front is true, so it swims into view), facing the point.
func _place_near(agent: FishAgent, point: Vector3, distance: float, front: bool = false) -> void:
	var a: float = _rng.randf() * TAU
	if front:
		a = atan2(-1.0, 0.0) + _rng.randf_range(-1.0, 1.0)  # toward -Z (open water)
	var spot := point + Vector3(cos(a), 0.0, sin(a)) * distance
	spot.y = _random_height(agent, spot)
	agent.teleport(clamp_to_area(spot, agent), point - spot)


func _random_height(agent: FishAgent, p: Vector3) -> float:
	var bottom := bottom_height(p.x, p.z)
	var lo: float = bottom + agent.data.swim_height.x
	var hi: float = minf(bottom + agent.data.swim_height.y, water_height - 0.4)
	return _rng.randf_range(lo, maxf(lo, hi))


func _school_target(fish: FishData) -> Vector3:
	if not _school_targets.has(fish):
		_pick_school_target(fish)
	return _school_targets[fish]


func _pick_school_target(fish: FishData) -> void:
	var p := Vector3(_rng.randf_range(swim_area_min.x + 2.0, swim_area_max.x - 2.0), 0.0,
			_rng.randf_range(swim_area_min.y + 2.0, swim_area_max.y - 2.0))
	if bait_available() and _rng.randf() < 0.6:
		var b := bait_position()
		var a: float = _rng.randf() * TAU
		p = b + Vector3(cos(a), 0.0, sin(a)) * _rng.randf_range(2.5, 7.0)
	var bottom := bottom_height(p.x, p.z)
	p.y = _rng.randf_range(bottom + fish.swim_height.x, minf(bottom + fish.swim_height.y, water_height - 0.5))
	_school_targets[fish] = p
	_school_timers[fish] = _rng.randf_range(5.0, 9.0)


## Moves each school's shared target now and then; members follow.
func _update_schools(delta: float) -> void:
	for fish in _school_timers.keys():
		_school_timers[fish] -= delta
		if _school_timers[fish] > 0.0:
			continue
		_pick_school_target(fish)
		for agent in agents:
			if agent.data == fish and agent.state in [FishAgent.State.WANDERING, FishAgent.State.IDLE]:
				agent.target_point = random_swim_point(agent)
				if agent.state == FishAgent.State.IDLE:
					agent._set_state(FishAgent.State.WANDERING, 0.0)


func _zone_ok(agent: FishAgent, z: float) -> bool:
	return not agent.data.prefers_deep_water or _in_deep_zone(z, 3.0)


func _in_deep_zone(z: float, margin: float) -> bool:
	return z < deep_zone_z + margin and z > deep_zone_far_z - margin


## A random spot (world x, z) in the swim area for a fish of this kind:
## deep-water fish in the deep zone; 1.0: sometimes in a hotspot that suits
## it, and mostly in water of the depth it likes here (location).
func _area_point(fish: FishData) -> Vector2:
	if site != null:
		var hot: Variant = site.pick_swim_spot(fish, _rng)
		if hot != null:
			var h: Vector2 = hot
			return Vector2(clampf(h.x, swim_area_min.x, swim_area_max.x), clampf(h.y, swim_area_min.y, swim_area_max.y))
	var zmin: float = swim_area_min.y
	var zmax: float = swim_area_max.y
	if fish.prefers_deep_water:
		zmin = maxf(swim_area_min.y, deep_zone_far_z)
		zmax = minf(deep_zone_z, swim_area_max.y)
	var p := Vector2.ZERO
	for i in 8:
		p = Vector2(_rng.randf_range(swim_area_min.x, swim_area_max.x), _rng.randf_range(zmin, zmax))
		if site == null or site.accepts_depth(fish, p.x, p.y, _rng):
			break
	return p


func _respawn(agent: FishAgent) -> void:
	if not is_instance_valid(agent):
		return
	if present_count(agent.data) >= desired_count(agent.data):
		agent.away = true  # enough of its kind around at this time of day
		agent.state = FishAgent.State.WANDERING
		return
	agent.away = false
	var b := bait_position()
	var spot := Vector3.ZERO
	for i in 10:
		spot = random_swim_point(agent)
		if spot.distance_to(b) > 12.0:
			break
	agent.respawn(spot)
