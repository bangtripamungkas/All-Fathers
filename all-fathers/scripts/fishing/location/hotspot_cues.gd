class_name HotspotCues
extends Node3D
## Natural signs over a location's hotspots (1.0): now and then a faint
## ripple ring, a few bubbles breaking the surface, or a fish rolling (a
## swirl and a soft plop). No markers: the signs come more often when the
## hotspot is strong for the time of day AND fish are really there (counted
## from the FishPopulation), so a quiet spot looks quiet.
## Cheap: a few pooled rings, one bubble emitter per hotspot, one 3D sound.

var site: FishingSite
var population: FishPopulation
## Signs only when the camera is this close (m).
@export var max_distance: float = 45.0
## Seconds between checks per hotspot (random, scaled by the cue rate).
@export var base_interval: Vector2 = Vector2(5.0, 12.0)
## Fish within the radius that make a hotspot "fully" lively.
@export var fish_for_full: int = 3
## Visual layer 3 (value 4): seen from above only, like the float's ripples.
@export_flags_3d_render var surface_layer: int = 4

## For tests: signs made so far.
var counts := {"ripples": 0, "bubbles": 0, "rolls": 0}

var _timers: Array[float] = []
var _bubbles: Array[CPUParticles3D] = []
var _rings: Array[MeshInstance3D] = []
var _next_ring: int = 0
var _plop: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	top_level = true
	_rng.randomize()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.93
	torus.outer_radius = 1.0
	torus.rings = 28
	torus.ring_segments = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.88, 0.93, 0.95, 0.32)
	torus.material = mat
	for i in 6:
		var ring := MeshInstance3D.new()
		ring.mesh = torus
		ring.layers = surface_layer
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.visible = false
		add_child(ring)
		_rings.append(ring)
	var dot := SphereMesh.new()
	dot.radius = 0.012
	dot.height = 0.012
	dot.radial_segments = 6
	dot.rings = 2
	var dot_mat := StandardMaterial3D.new()
	dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dot_mat.albedo_color = Color(0.92, 0.96, 1.0, 0.6)
	dot.material = dot_mat
	for h in _hotspots():
		_timers.append(_rng.randf_range(1.0, base_interval.y))
		var p := CPUParticles3D.new()
		p.amount = 6
		p.lifetime = 1.4
		p.one_shot = true
		p.explosiveness = 0.15
		p.local_coords = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.25
		p.direction = Vector3.UP
		p.spread = 8.0
		p.initial_velocity_min = 0.01
		p.initial_velocity_max = 0.03
		p.gravity = Vector3.ZERO
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.4
		p.mesh = dot
		p.emitting = false
		add_child(p)
		_bubbles.append(p)
	_plop = AudioStreamPlayer3D.new()
	_plop.stream = PlaceholderSfx.plip()
	_plop.volume_db = -14.0
	_plop.unit_size = 6.0
	_plop.max_distance = 40.0
	add_child(_plop)


func _hotspots() -> Array[FishingHotspot]:
	var out: Array[FishingHotspot] = []
	if site != null and site.location != null:
		for h in site.location.hotspot_definitions:
			if h != null:
				out.append(h)
	return out


## 0..1: how lively a hotspot looks right now (time of day x fish there).
func get_liveliness(h: FishingHotspot) -> float:
	var period: int = site.clock.get_period() if site != null and site.clock != null else -1
	var strength: float = clampf(h.get_strength(period), 0.0, 1.5)
	var near: int = 0
	if population != null:
		for a in population.agents:
			if a.visible and a.state != FishAgent.State.CAUGHT \
					and Vector2(a.global_position.x, a.global_position.z).distance_to(h.center) < h.radius:
				near += 1
	var fish: float = clampf(float(near) / maxf(fish_for_full, 1), 0.0, 1.0)
	return strength * (0.25 + 0.75 * fish)


func _process(delta: float) -> void:
	var hs := _hotspots()
	var cam := get_viewport().get_camera_3d()
	for i in mini(hs.size(), _timers.size()):
		_timers[i] -= delta
		if _timers[i] > 0.0:
			continue
		var h: FishingHotspot = hs[i]
		_timers[i] = _rng.randf_range(base_interval.x, base_interval.y) / maxf(h.cue_rate, 0.05)
		if cam != null and Vector2(cam.global_position.x, cam.global_position.z).distance_to(h.center) > max_distance:
			continue
		if _rng.randf() > get_liveliness(h):
			continue
		emit_cue(i)


## Shows one sign at hotspot i (by its cue flags).
func emit_cue(i: int) -> void:
	var hs := _hotspots()
	if i < 0 or i >= hs.size():
		return
	var h: FishingHotspot = hs[i]
	var options: Array[int] = []
	if h.has_cue(FishingHotspot.Cue.RIPPLES) or h.has_cue(FishingHotspot.Cue.VEGETATION):
		options.append(FishingHotspot.Cue.RIPPLES)
	if h.has_cue(FishingHotspot.Cue.BUBBLES):
		options.append(FishingHotspot.Cue.BUBBLES)
	if h.has_cue(FishingHotspot.Cue.FISH_MOVEMENT):
		options.append(FishingHotspot.Cue.FISH_MOVEMENT)
	if options.is_empty():
		return
	var spot2: Vector2 = h.random_point(_rng)
	var spot := Vector3(spot2.x, 0.0, spot2.y)
	var cue: int = options[_rng.randi() % options.size()]
	if cue == FishingHotspot.Cue.BUBBLES:
		var p: CPUParticles3D = _bubbles[i]
		p.global_position = spot + Vector3(0.0, 0.01, 0.0)
		p.restart()
		p.emitting = true
		_ring(spot, 0.25, 1.0)
		counts["bubbles"] += 1
	elif cue == FishingHotspot.Cue.FISH_MOVEMENT:
		_ring(spot, 0.9, 1.4)
		_ring(spot, 0.45, 1.0)
		_plop.global_position = spot
		_plop.pitch_scale = _rng.randf_range(0.7, 1.0)
		_plop.play()
		counts["rolls"] += 1
	else:
		_ring(spot, _rng.randf_range(0.5, 0.9), 1.6)
		counts["ripples"] += 1


func _ring(at: Vector3, size: float, duration: float) -> void:
	var ring: MeshInstance3D = _rings[_next_ring]
	_next_ring = (_next_ring + 1) % _rings.size()
	ring.visible = true
	ring.global_position = Vector3(at.x, 0.015, at.z)
	ring.scale = Vector3(0.08, 0.02, 0.08)
	ring.transparency = 0.0
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(size, 0.02, size), duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "transparency", 1.0, duration)
	tw.chain().tween_callback(ring.hide)
