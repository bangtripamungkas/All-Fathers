class_name FishActivityIndicators
extends Node3D
## Subtle signs of fish near the bait, so the player can sense what is going
## on without markers over every fish:
## - soft dark fish shapes just under the surface (seen from above only),
##   clearer for fish that are close to the bait, shallow, or interested,
## - small surface ripples when a fish comes up to the bait or competes,
## - little bubble trails from fish at the bait (under water),
## - water plants bending aside as fish swim past (aquatic_plant shader).
## Only near the bait while it is in the water or a fish is on the line.
## Cheap: a small pool of flat meshes, a few one-shot particle systems.

@export var population: FishPopulation
@export var controller: FishingController
## Most fish shadows drawn at once.
@export var max_shadows: int = 8
## Shadows and ripples only for fish this close to the bait (m).
@export var radius: float = 9.0
## Strongest shadow (0..1) - kept faint on purpose.
@export_range(0.0, 1.0) var shadow_strength: float = 0.34
## Fish deeper than this leave no shadow (m below the surface).
@export var shadow_max_depth: float = 2.6
## Seconds between ripples from one fish at the bait.
@export var ripple_interval: Vector2 = Vector2(1.4, 3.0)
## Seconds between bubble trails (all fish together).
@export var bubble_interval: float = 0.8
## Visual layers: 3 (bit 4) = seen from above the water, 2 (bit 2) = below.
@export_flags_3d_render var surface_layer: int = 4
@export_flags_3d_render var underwater_layer: int = 2
## Optional: plays the splash sound when a hooked fish leaps.
@export var audio: FishingAudio
## Droplets per splash (for the biggest fish; small fish use fewer).
@export var splash_droplets: int = 28
## 0.9.2: seconds between wake rings over a hooked fish that is running
## close under the surface (how a run reads from the jetty: the water is
## too murky to see the fish itself much deeper).
@export var wake_interval: float = 0.3
## No wake from a hooked fish deeper than this (m).
@export var wake_max_depth: float = 1.6
var _wake_timer: float = 0.0

var _shadows: Array[MeshInstance3D] = []
var _bubbles: Array[CPUParticles3D] = []
var _next_bubble: int = 0
var _bubble_timer: float = 0.0
var _ripple_timers: Dictionary = {}  # FishAgent -> seconds until it may ripple again
## For tests: how many of each sign were made, and shadows shown last frame.
var counts := {"ripples": 0, "bubbles": 0, "stirs": 0, "splashes": 0}
var _drops: Array[CPUParticles3D] = []
const CROWN_SHADER: Shader = preload("res://assets/shaders/splash_crown.gdshader")
var _crowns: Array[MeshInstance3D] = []
var _next_splash: int = 0
var shadows_shown: int = 0


func _ready() -> void:
	top_level = true
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/fish_shadow_soft.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.0, 1.0)
	plane.material = mat
	for i in max_shadows:
		var mi := MeshInstance3D.new()
		mi.mesh = plane
		mi.layers = surface_layer
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_shadows.append(mi)
	var bubble := SphereMesh.new()
	bubble.radius = 0.006
	bubble.height = 0.012
	bubble.radial_segments = 6
	bubble.rings = 3
	var bubble_mat := StandardMaterial3D.new()
	bubble_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bubble_mat.albedo_color = Color(0.85, 0.95, 1.0, 0.4)
	bubble_mat.roughness = 0.05
	bubble_mat.rim_enabled = true
	bubble.material = bubble_mat
	for i in 3:
		var p := CPUParticles3D.new()
		p.amount = 7
		p.lifetime = 1.8
		p.one_shot = true
		p.explosiveness = 0.3
		p.local_coords = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.03
		p.direction = Vector3.UP
		p.spread = 12.0
		p.initial_velocity_min = 0.15
		p.initial_velocity_max = 0.35
		p.gravity = Vector3(0.0, 0.35, 0.0)
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.3
		p.mesh = bubble
		p.layers = underwater_layer
		p.emitting = false
		add_child(p)
		_bubbles.append(p)
	_build_splash_pool()
	if population != null:
		population.fish_competed.connect(_on_fish_competed)
		population.fish_breached.connect(_on_fish_breached)
	if controller != null:
		controller.nibbled.connect(_on_nibbled)
		controller.fish_jumped.connect(_on_fish_jump_started)


func _process(delta: float) -> void:
	if population == null or controller == null:
		return
	var st: int = controller.state
	var active: bool = st in [FishingController.State.WAITING, FishingController.State.BITE, FishingController.State.REELING]
	var center: Vector3 = population.bait_position() if active else Vector3.ZERO
	var water: float = population.water_height
	# Pick the fish worth hinting at: near the bait, nearest first.
	var near: Array = []
	if active:
		for a in population.agents:
			if not a.visible or a.state == FishAgent.State.CAUGHT:
				continue
			var d: float = Vector2(a.global_position.x - center.x, a.global_position.z - center.z).length()
			if d < radius:
				near.append([d, a])
		near.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	shadows_shown = 0
	for i in _shadows.size():
		var mi: MeshInstance3D = _shadows[i]
		if i >= near.size():
			mi.visible = false
			continue
		var a: FishAgent = near[i][1]
		var depth: float = water - a.global_position.y
		var depth_fade: float = 1.0 - smoothstep(0.25, shadow_max_depth, depth)
		var close: float = 1.0 - smoothstep(radius * 0.45, radius, float(near[i][0]))
		var interest: float = 1.25 if (a.is_interested() or a.state == FishAgent.State.HOOKED) else 1.0
		var strength: float = clampf(shadow_strength * depth_fade * close * interest, 0.0, 0.6)
		mi.visible = strength > 0.02
		if not mi.visible:
			continue
		shadows_shown += 1
		# Deeper = bigger and blurrier.
		var spread: float = 1.0 + depth * 0.35
		var flat := Vector3(a.heading.x, 0.0, a.heading.z)
		if flat.length_squared() < 0.0001:
			flat = Vector3.FORWARD
		var basis := Basis.looking_at(flat.normalized(), Vector3.UP)
		var scaled := Basis(basis.x * a.body_length * 0.45 * spread, basis.y, basis.z * a.body_length * 1.05 * spread)
		mi.global_transform = Transform3D(scaled, Vector3(a.global_position.x, water + 0.012, a.global_position.z))
		mi.set_instance_shader_parameter(&"strength", strength)
		mi.set_instance_shader_parameter(&"softness", clampf(0.45 + depth * 0.2, 0.45, 0.95))
	_update_ripples_and_bubbles(delta, near, center, water)
	_update_plant_stir(near)
	if st == FishingController.State.REELING:
		_update_fight_wake(delta, water)


## 0.9.2: rings on the surface over a hooked fish running close under it.
func _update_fight_wake(delta: float, water: float) -> void:
	_wake_timer -= delta
	if _wake_timer > 0.0:
		return
	var a: FishAgent = population.get_hooked()
	if a == null or not a.visible or a.is_jumping():
		return
	var depth: float = water - a.global_position.y
	var rush: float = clampf(controller.fish_pull, 0.0, 1.0)
	if depth > wake_max_depth or rush < 0.45:
		return
	var shallow: float = 1.0 - depth / wake_max_depth
	_wake_timer = wake_interval * lerpf(1.6, 0.8, rush) * randf_range(0.8, 1.25)
	_ripple(Vector3(a.global_position.x, water, a.global_position.z), (0.35 + a.body_length * 1.2) * lerpf(0.6, 1.1, shallow), 0.9)
	counts["wakes"] = int(counts.get("wakes", 0)) + 1


## 0.9.2: the water bulges where a hooked fish is coming up to leap.
func _on_fish_jump_started() -> void:
	var a: FishAgent = population.get_hooked() if population != null else null
	if a == null:
		return
	var water: float = population.water_height
	_ripple(Vector3(a.global_position.x, water, a.global_position.z), 0.4 + a.body_length * 1.5, 0.7)


func _update_ripples_and_bubbles(delta: float, near: Array, center: Vector3, water: float) -> void:
	for k in _ripple_timers.keys():
		_ripple_timers[k] = float(_ripple_timers[k]) - delta
	_bubble_timer -= delta
	for entry in near:
		var a: FishAgent = entry[1]
		if not (a.state in [FishAgent.State.APPROACHING, FishAgent.State.INSPECTING, FishAgent.State.STRIKING, FishAgent.State.BITING, FishAgent.State.WATCHING]):
			continue
		var depth: float = water - a.global_position.y
		var d_bait: float = a.global_position.distance_to(center)
		# Ripples: a fish close under the surface, at or right next to the bait.
		if d_bait < 1.3 and depth < 1.8 and float(_ripple_timers.get(a, 0.0)) <= 0.0:
			_ripple_timers[a] = randf_range(ripple_interval.x, ripple_interval.y)
			_ripple(Vector3(a.global_position.x, water, a.global_position.z), lerpf(0.55, 0.3, depth / 1.8), 0.8)
		# Bubbles: fish working at the bait now and then breathe out a trail.
		if _bubble_timer <= 0.0 and d_bait < 1.0 and a.state in [FishAgent.State.INSPECTING, FishAgent.State.STRIKING, FishAgent.State.BITING]:
			_bubble_timer = bubble_interval * randf_range(0.8, 1.6)
			_emit_bubbles(a.get_mouth_position())


func _update_plant_stir(near: Array) -> void:
	# The three liveliest fish near the bait push the plants aside.
	var picks: Array = []
	for entry in near:
		var a: FishAgent = entry[1]
		var lively: float = clampf(a.speed / maxf(a.data.cruise_speed, 0.01), 0.3, 2.0)
		picks.append([lively * (1.5 if a.is_interested() else 1.0), a])
	picks.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	for i in 3:
		var v := Vector4(0.0, -100.0, 0.0, 0.0)
		if i < picks.size():
			var a: FishAgent = picks[i][1]
			var p: Vector3 = a.global_position
			v = Vector4(p.x, p.y, p.z, clampf(float(picks[i][0]) * 0.6, 0.0, 1.0) * clampf(a.body_length * 2.5, 0.4, 1.5))
			counts["stirs"] += 1
		RenderingServer.global_shader_parameter_set(StringName("fish_stir_%d" % i), v)


func _ripple(at: Vector3, size: float, duration: float) -> void:
	if controller.bobber != null:
		controller.bobber.spawn_ripple(at, size, duration)
		counts["ripples"] += 1


func _emit_bubbles(at: Vector3) -> void:
	var p: CPUParticles3D = _bubbles[_next_bubble]
	_next_bubble = (_next_bubble + 1) % _bubbles.size()
	p.global_position = at
	p.restart()
	p.emitting = true
	counts["bubbles"] += 1


## Competition at the bait: a swirl on the surface and a burst of bubbles.
func _on_fish_competed(winner: FishAgent, _loser: FishAgent, _snatched: bool) -> void:
	var w: Vector3 = winner.global_position
	_ripple(Vector3(w.x, population.water_height, w.z), 0.9, 0.9)
	_emit_bubbles(winner.get_mouth_position())


func _on_nibbled() -> void:
	if population.engaged != null and population.engaged.visible:
		_emit_bubbles(population.engaged.get_mouth_position())


# ------------------------------------------------------------------ splashes
## Two pooled splashes: droplets (one-shot CPU particles, shared mesh) and a
## short white crown (an open cylinder that widens and fades). Cheap enough
## for phones: nothing runs between splashes.
func _build_splash_pool() -> void:
	var drop := SphereMesh.new()
	drop.radius = 0.018
	drop.height = 0.036
	drop.radial_segments = 6
	drop.rings = 3
	var drop_mat := StandardMaterial3D.new()
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.albedo_color = Color(0.9, 0.97, 1.0, 0.75)
	drop.material = drop_mat
	var crown := CylinderMesh.new()
	crown.top_radius = 1.0
	crown.bottom_radius = 0.7
	crown.height = 1.0
	crown.radial_segments = 18
	crown.rings = 1
	crown.cap_top = false
	crown.cap_bottom = false
	for i in 2:
		var p := CPUParticles3D.new()
		p.amount = splash_droplets
		p.lifetime = 1.0
		p.one_shot = true
		p.explosiveness = 0.9
		p.local_coords = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		p.emission_ring_axis = Vector3.UP
		p.emission_ring_radius = 0.15
		p.emission_ring_inner_radius = 0.05
		p.emission_ring_height = 0.0
		p.direction = Vector3.UP
		p.spread = 32.0
		p.initial_velocity_min = 1.4
		p.initial_velocity_max = 3.2
		p.gravity = Vector3(0.0, -9.0, 0.0)
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.4
		p.mesh = drop
		p.emitting = false
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		_drops.append(p)
		var c := MeshInstance3D.new()
		c.mesh = crown
		var mat := ShaderMaterial.new()
		mat.shader = CROWN_SHADER
		mat.set_shader_parameter("water_height", population.water_height if population != null else 0.0)
		c.material_override = mat
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.visible = false
		add_child(c)
		_crowns.append(c)


## A splash where something breaks the water. size: about the fish length (m).
func splash(at: Vector3, size: float) -> void:
	var water: float = population.water_height if population != null else 0.0
	var spot := Vector3(at.x, water, at.z)
	var k: int = _next_splash
	_next_splash = (_next_splash + 1) % _drops.size()
	var s: float = clampf(size, 0.08, 2.0)
	var p: CPUParticles3D = _drops[k]
	p.global_position = spot
	p.amount = clampi(int(splash_droplets * lerpf(0.4, 1.0, clampf(s / 1.2, 0.0, 1.0))), 6, splash_droplets)
	p.emission_ring_radius = 0.06 + s * 0.18
	p.initial_velocity_min = 0.9 + s * 0.6
	p.initial_velocity_max = 1.8 + s * 1.6
	p.scale_amount_min = 0.4 + s * 0.3
	p.scale_amount_max = 0.9 + s * 0.6
	p.restart()
	p.emitting = true
	var c: MeshInstance3D = _crowns[k]
	var mat: ShaderMaterial = c.material_override
	mat.set_shader_parameter("water_height", water)
	mat.set_shader_parameter("seed", randf() * 100.0)
	c.global_position = spot + Vector3.UP * 0.02
	c.scale = Vector3(0.08 + s * 0.1, 0.01, 0.08 + s * 0.1)
	c.visible = true
	mat.set_shader_parameter("alpha", 0.7)
	var tw := c.create_tween().set_parallel(true)
	var top: float = 0.12 + s * 0.3
	tw.tween_property(c, "scale", Vector3(0.25 + s * 0.4, top, 0.25 + s * 0.4), 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "position:y", spot.y + top * 0.5, 0.35)
	tw.tween_property(mat, "shader_parameter/alpha", 0.0, 0.6).set_delay(0.1)
	tw.chain().tween_callback(c.hide)
	for r in 3:
		_ripple(spot, (0.6 + s * 1.2) * (1.0 + r * 0.6), 1.0 + r * 0.45)
	counts["splashes"] += 1
	if audio != null:
		audio.play("splash")
	get_tree().call_group("lake_trash", "disturb", spot, s)


func _on_fish_breached(agent: FishAgent, at: Vector3, kind: String) -> void:
	match kind:
		"exit", "land":
			splash(at, agent.body_length)
		"under":
			_emit_bubbles(agent.get_mouth_position())


func _exit_tree() -> void:
	for i in 3:
		RenderingServer.global_shader_parameter_set(StringName("fish_stir_%d" % i), Vector4(0.0, -100.0, 0.0, 0.0))
