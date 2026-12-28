class_name FishingSite
extends Node3D
## Sets the shared fishing scene up for one FishingLocation (1.0) and
## answers the location questions of the fish AI and the controller.
##
## It is the LAST child of fishing_spot.tscn and does its work in
## _enter_tree: by then every node of the scene exists but none has run
## _ready, so the population, the controller, the lake bed, the lighting,
## the cameras and the audio start directly with the location's values.
## Then it instances the location's environment scene as its own child
## (scenery, the angler spot, lanterns...), which gets _ready last - after
## the lake bed it may sit on.
##
## Which location: LocationCatalog.selected_id (the player's choice, kept
## between scenes), else the catalog default, else `location`.
## Without a FishingSite (or with neutral location values) every system
## behaves exactly as before 1.0.

## Emitted (deferred) when the player picks another location; the scene
## reloads right after.
signal traveling(target: FishingLocation)

## Used when there is no catalog or no choice.
@export var location: FishingLocation
## Every location (data/locations/location_catalog.tres).
@export var catalog: LocationCatalog
## The fishing scene, reloaded to travel.
@export_file("*.tscn") var fishing_scene: String = "res://scenes/fishing/fishing_spot.tscn"
@export var controller: FishingController
@export var population: FishPopulation
@export var underwater: UnderwaterEnvironment
## The angler's eye rig (moved to the environment's angler spot).
@export var fishing_rig: Node3D
@export var world_environment: WorldEnvironment
@export var day_lighting: DayNightLighting
@export var camera_director: FishingCameraDirector
@export var audio: FishingAudio
@export var indicators: FishActivityIndicators
@export var clock: GameClock
## Flow speed of the water surface shader (m/s) at current strength 1.
@export var surface_flow_speed: float = 0.9

## The default fishing scene (trips from the house, 1.0.1).
const FISHING_SCENE := "res://scenes/fishing/fishing_spot.tscn"

## The player's loadout (bait, rod and hook choice) for this game session:
## kept when travelling between locations and when going home and back
## (1.0.1). Null until the first fishing scene has run.
static var session_loadout: FishingLoadout

## The instanced environment scene (root of the scenery).
var environment_root: LocationEnvironment
## Natural signs over the hotspots.
var cues: HotspotCues
var _applied: bool = false


func _enter_tree() -> void:
	if _applied or Engine.is_editor_hint():
		return
	_applied = true
	if catalog == null:
		catalog = LocationCatalog.load_default()
	var chosen: FishingLocation = catalog.get_selected() if catalog != null else null
	if chosen != null:
		location = chosen
	if location == null:
		push_warning("FishingSite: no location to load.")
		return
	_apply()


func _exit_tree() -> void:
	# Leaving (travel, or the Home button): the loadout stays chosen.
	if not Engine.is_editor_hint() and controller != null:
		controller.get_equipped_bait()  # makes sure the loadout is loaded
		if controller.loadout != null:
			session_loadout = controller.loadout


func _ready() -> void:
	if Engine.is_editor_hint() or location == null:
		return
	# The environment is ready now: solid objects it built in code count too.
	if camera_director != null and environment_root != null:
		camera_director.solid_objects = environment_root.get_solid_objects()


func get_location() -> FishingLocation:
	return location


func get_location_id() -> StringName:
	return location.location_id if location != null else &""


# ================================================================ setup
func _apply() -> void:
	var loc := location
	var profile := loc.water_depth_profile
	if population != null:
		population.site = self
		population.species = loc.get_species()
		population.swim_area_min = loc.swim_area_min
		population.swim_area_max = loc.swim_area_max
		if profile != null:
			population.deep_zone_far_z = profile.deep_zone.x
			population.deep_zone_z = profile.deep_zone.y
	if controller != null:
		controller.site = self
		controller.fish_pool = loc.get_catchable_fish()
		controller.fishing_area_min = loc.fishing_area_min
		controller.fishing_area_max = loc.fishing_area_max
		if session_loadout != null:
			controller.loadout = session_loadout
	if underwater != null:
		if profile != null:
			profile.apply_to(underwater)
		underwater.depth_dents = []
		for h in loc.hotspot_definitions:
			if h != null and not is_zero_approx(h.depth_offset):
				underwater.depth_dents.append({"center": h.center, "radius": h.radius, "offset": h.depth_offset})
	_apply_atmosphere(loc)
	if audio != null:
		if loc.ambience_sound != null:
			audio.ambience_sound = loc.ambience_sound
		elif loc.ambience_preset == &"river":
			audio.ambience_sound = PlaceholderSfx.river_ambience()
		audio.ambience_volume_db = loc.ambience_volume_db
	if indicators != null:
		indicators.shadow_strength = loc.get_shadow_strength()
		indicators.shadow_max_depth = loc.get_shadow_max_depth()
	_load_environment(loc)
	cues = HotspotCues.new()
	cues.name = "HotspotCues"
	cues.site = self
	cues.population = population
	add_child(cues)


func _apply_atmosphere(loc: FishingLocation) -> void:
	if world_environment != null and loc.world_environment != null:
		world_environment.environment = loc.world_environment.duplicate(true)
	if day_lighting != null:
		day_lighting.sun_energy_scale = loc.sun_energy_scale
		day_lighting.sun_tint = loc.sun_tint
		day_lighting.ambient_energy_scale = loc.ambient_energy_scale
		day_lighting.sky_tint = loc.sky_tint
	# The underwater look: the location's own or the scene's, as a copy (it
	# is changed at runtime), with the fog of this water's clarity.
	var look: Environment = loc.underwater_look
	if look == null and day_lighting != null:
		look = day_lighting.underwater_look
	if look == null and camera_director != null:
		look = camera_director.underwater_look
	if look != null:
		look = look.duplicate()
		look.fog_density = loc.get_underwater_fog_density()
		if day_lighting != null:
			day_lighting.underwater_look = look
		if camera_director != null:
			camera_director.underwater_look = look


func _load_environment(loc: FishingLocation) -> void:
	if loc.environment_scene == null:
		push_warning("FishingSite: %s has no environment scene." % loc.location_id)
		return
	var env := loc.environment_scene.instantiate() as Node3D
	if env == null:
		return
	env.name = "Environment"
	environment_root = env as LocationEnvironment
	add_child(env)
	_wire(env)
	if environment_root == null:
		return
	if fishing_rig != null and environment_root.angler_spot != null:
		fishing_rig.global_transform = environment_root.angler_spot.global_transform
	if underwater != null:
		var pads: Node = environment_root.lily_pad_parent
		underwater.lily_pad_parent = underwater.get_path_to(pads) if pads != null else NodePath("")
		for key in environment_root.underwater_overrides:
			underwater.set(key, environment_root.underwater_overrides[key])
		underwater.extra_obstacles = environment_root.get_fish_obstacles(func(x: float, z: float) -> float:
			var profile := loc.water_depth_profile
			return profile.get_base_depth(z) if profile != null else 2.0)
	if camera_director != null:
		camera_director.solid_objects = environment_root.get_solid_objects()
	var flow: Vector2 = loc.get_current_velocity() * surface_flow_speed
	for surface in environment_root.water_surfaces:
		var mat := (surface.material_override if surface.material_override != null else surface.get_active_material(0)) as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("flow", flow)


## Connects scenery nodes to the shared scene (lanterns to the time of day,
## litter to the lake bed).
func _wire(node: Node) -> void:
	if node is DockLantern and day_lighting != null:
		(node as DockLantern).lighting = day_lighting
	if node is LakeTrash and underwater != null:
		(node as LakeTrash).environment = underwater
	for child in node.get_children():
		_wire(child)


# ================================================================ travel
## True while the player may change location (the line is in).
func can_travel() -> bool:
	return controller == null or controller.state == FishingController.State.IDLE


func get_locations() -> Array[FishingLocation]:
	var out: Array[FishingLocation] = []
	if catalog != null:
		for l in catalog.locations:
			if l != null:
				out.append(l)
	elif location != null:
		out.append(location)
	return out


## Goes to another location: remembers the choice and the loadout, then
## reloads the fishing scene. False if not possible now.
func travel_to(id: StringName) -> bool:
	if catalog == null or not can_travel():
		return false
	var target: FishingLocation = catalog.find(id)
	if target == null or target == location or not can_visit(target):
		return false
	if controller != null:
		controller.get_equipped_bait()  # makes sure the loadout is loaded
		session_loadout = controller.loadout
	traveling.emit(target)
	return start_trip(get_tree(), id, catalog, fishing_scene)


## True if a location can be fished: available and with scenery.
static func can_visit(target: FishingLocation) -> bool:
	return target != null and target.available and target.environment_scene != null


## The one way into a fishing location (1.0.1), from the house or from
## another location: remembers the choice and loads the fishing scene
## (deferred). False if the location cannot be visited.
static func start_trip(tree: SceneTree, id: StringName, from_catalog: LocationCatalog = null,
		scene_path: String = FISHING_SCENE) -> bool:
	var cat: LocationCatalog = from_catalog if from_catalog != null else LocationCatalog.load_default()
	var target: FishingLocation = cat.find(id) if cat != null else null
	if tree == null or not can_visit(target):
		return false
	# 1.2.1: through the loading screen (picture, name, tip, progress). A
	# trip while one is loading is refused and must not change the choice.
	var loader: Node = tree.root.get_node_or_null("SceneLoader")
	if loader != null:
		if loader.is_loading():
			return false
		LocationCatalog.selected_id = id
		return loader.go_to(scene_path, target.display_name, target.local_name, target.preview_image)
	LocationCatalog.selected_id = id
	tree.change_scene_to_file.call_deferred(scene_path)
	return true


# ================================================================ queries
func get_entry(fish: FishData) -> LocationFish:
	return location.get_entry(fish) if location != null else null


## Water depth (m) at world x, z.
func depth_at(x: float, z: float) -> float:
	if underwater != null:
		return underwater.get_depth(x, z)
	var profile := location.water_depth_profile if location != null else null
	return profile.get_base_depth(z) if profile != null else 2.0


func _period() -> int:
	return clock.get_period() if clock != null else -1


## Bite weight of a species here before the place, bait and time of day
## (the location's spawn weight; deep-water fish like long casts at a lake).
## Same as FishData.get_spawn_weight with the species' own weight.
func get_base_bite_weight(fish: FishData, reach: float) -> float:
	var e := get_entry(fish)
	var w: float = e.get_spawn_weight() if e != null else fish.spawn_weight
	if fish.prefers_deep_water and (location == null or location.deep_bias_by_cast_distance):
		w *= lerpf(0.25, 2.5, clampf(reach, 0.0, 1.0))
	return w


## How much the place (water depth and hotspots) favours a species, at a
## world point. 1 = neutral.
func get_place_factor(fish: FishData, point: Vector3) -> float:
	if location == null or fish == null:
		return 1.0
	var f: float = 1.0
	var e := get_entry(fish)
	if e != null and e.get_depth_affinity() > 0.0:
		f *= e.get_depth_factor(depth_at(point.x, point.z))
	var p := Vector2(point.x, point.z)
	var period := _period()
	for h in location.hotspot_definitions:
		var i: float = h.get_influence(p) if h != null else 0.0
		if i > 0.0:
			f *= maxf(0.0, lerpf(1.0, h.get_species_multiplier(fish), i * minf(h.get_strength(period), 1.5)))
	return f


## Location and species time-of-day multiplier (on top of FishData's).
func get_activity_multiplier(fish: FishData, period: int) -> float:
	if location == null:
		return 1.0
	var m: float = location.get_time_modifier(period)
	var e := get_entry(fish)
	if e != null:
		m *= e.get_activity_multiplier(period)
	return m


## A fish inside a hotspot that suits it is a little livelier (a shy one
## that does not like it there, a little less).
func get_local_activity(fish: FishData, pos: Vector3) -> float:
	if location == null:
		return 1.0
	var f: float = 1.0
	var p := Vector2(pos.x, pos.z)
	var period := _period()
	for h in location.hotspot_definitions:
		var i: float = h.get_influence(p) if h != null else 0.0
		if i > 0.0:
			f *= 1.0 + 0.25 * i * minf(h.get_strength(period), 1.5) * clampf(h.get_species_multiplier(fish) - 1.0, -0.8, 1.5)
	return f


## Appeal points (BaitAppeal) for a bait at this point, for this species.
func get_appeal_points(fish: FishData, bait_pos: Vector3) -> float:
	if location == null:
		return 0.0
	var pts: float = 0.0
	var p := Vector2(bait_pos.x, bait_pos.z)
	var period := _period()
	for h in location.hotspot_definitions:
		var i: float = h.get_influence(p) if h != null else 0.0
		if i > 0.0:
			pts += h.appeal_points * i * minf(h.get_strength(period), 1.5) * clampf(h.get_species_multiplier(fish), 0.0, 1.5)
	return pts


## Extra chance that fish gather when the bait lands here.
func get_gather_bonus(point: Vector3) -> float:
	if location == null:
		return 0.0
	var b: float = 0.0
	var p := Vector2(point.x, point.z)
	var period := _period()
	for h in location.hotspot_definitions:
		var i: float = h.get_influence(p) if h != null else 0.0
		if i > 0.0:
			b += h.gather_bonus * i * minf(h.get_strength(period), 1.0)
	return b


## Size class weights multiplier (6 values) for a fish met at a point:
## base (e.g. the cast-distance bias) x the species here x the hotspot.
func get_size_bias(fish: FishData, point: Vector3, base: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 1.0, 1.0])
	for k in mini(base.size(), 6):
		out[k] = base[k]
	if location == null:
		return out
	var e := get_entry(fish)
	if e != null:
		for k in mini(e.size_class_bias.size(), 6):
			out[k] *= maxf(e.size_class_bias[k], 0.0)
	var p := Vector2(point.x, point.z)
	for h in location.hotspot_definitions:
		var i: float = h.get_influence(p) if h != null else 0.0
		if i > 0.0:
			for k in mini(h.size_class_bias.size(), 6):
				out[k] *= lerpf(1.0, maxf(h.size_class_bias[k], 0.0), i)
	return out


## Size class weights for a fish spawning here (no cast, no hotspot).
## Empty = the species' normal sizes.
func get_spawn_size_bias(fish: FishData) -> PackedFloat32Array:
	var e := get_entry(fish)
	return e.size_class_bias if e != null else PackedFloat32Array()


func get_hotspot_at(point: Vector3) -> FishingHotspot:
	return location.get_hotspot_at(Vector2(point.x, point.z)) if location != null else null


func get_hotspot_id_at(point: Vector3) -> StringName:
	var h := get_hotspot_at(point)
	return h.hotspot_id if h != null else &""


## Sometimes a fish of a favoured species heads for a hotspot: a point
## (world x, z) in it, or null.
func pick_swim_spot(fish: FishData, rng: RandomNumberGenerator) -> Variant:
	if location == null:
		return null
	var period := _period()
	for h in location.hotspot_definitions:
		if h == null:
			continue
		var favour: float = clampf(h.get_species_multiplier(fish) - 1.0, 0.0, 1.0)
		if favour <= 0.0:
			continue
		if rng.randf() < h.attraction * favour * minf(h.get_strength(period), 1.5):
			return h.random_point(rng)
	return null


## Rejection test for spawn / swim points: fish that care about depth
## mostly keep to water of their depth.
func accepts_depth(fish: FishData, x: float, z: float, rng: RandomNumberGenerator) -> bool:
	var e := get_entry(fish)
	if e == null or e.get_depth_affinity() <= 0.0:
		return true
	return rng.randf() < e.get_depth_factor(depth_at(x, z))


func get_detection_factor() -> float:
	return location.get_detection_factor() if location != null else 1.0


func get_caution_offset() -> float:
	return location.get_caution_offset() if location != null else 0.0


## Water flow (world x, z, m/s scale 0..1).
func get_current_velocity() -> Vector2:
	return location.get_current_velocity() if location != null else Vector2.ZERO
