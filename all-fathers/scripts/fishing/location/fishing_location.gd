class_name FishingLocation
extends Resource
## A place to fish (1.0): its water, its fish, its hotspots, its look and
## sound. One .tres per location in res://data/locations/, listed in the
## LocationCatalog. The fishing scene (fishing_spot.tscn) is shared: its
## FishingSite node reads the chosen location and sets everything up - the
## fish AI, casting and fight code know nothing location-specific.
##
## Neutral values (clarity 0.5, current 0, multipliers 1, empty overrides)
## reproduce the original lake exactly. See FISHING_GAMEPLAY.md, "Locations".

enum EnvironmentType { LAKE, RIVER, POND, RESERVOIR, SWAMP, ESTUARY }
const ENVIRONMENT_TYPE_NAMES := ["Lake", "River", "Pond", "Reservoir", "Swamp", "Estuary"]
## Clarity that leaves fish sight, caution and the underwater fog as they
## were tuned at Jambidan Lake.
const REFERENCE_CLARITY := 0.5

@export var location_id: StringName = &""
@export var display_name: String = "Location"
## Indonesian / local name, shown under the display name.
@export var local_name: String = ""
@export_multiline var description: String = ""
## Can the player go there now? (No unlocks yet: future locations are
## simply listed as not available.)
@export var available: bool = true
@export var unavailable_text: String = "Not available yet"
@export var environment_type: EnvironmentType = EnvironmentType.LAKE
## The location's scenery: a scene whose root has the LocationEnvironment
## script (angler spot, solid objects, plants). Water surface at y = 0.
@export var environment_scene: PackedScene
## A picture of the place for the location cards (1.0.1). Empty = a misty
## placeholder.
@export var preview_image: Texture2D

@export_group("Water")
@export var water_depth_profile: WaterDepthProfile
## 0 = muddy .. 1 = crystal clear. Clearer water: fish see the bait from
## farther but are warier, fish shadows show deeper, less underwater fog.
@export_range(0.0, 1.0) var water_clarity: float = REFERENCE_CLARITY
## Degrees Celsius. Shown in the location menu (no gameplay effect yet).
@export var water_temperature: float = 29.0
## 0 = still .. 1 = strong. Moves the water surface, drifts a resting float
## downstream and makes hooked fish pull a little harder.
@export_range(0.0, 1.0) var water_current_strength: float = 0.0
## Downstream direction (world x, z).
@export var current_direction: Vector2 = Vector2(1.0, 0.0)

@export_group("Fish")
## The species here and their numbers (LocationFish). Non-catchable fish
## (minnows) swim around but never bite.
@export var available_fish: Array[LocationFish] = []
## Whole-location activity per period (morning, afternoon, evening, night).
@export var time_modifiers: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
## Deep-water fish bite more after long casts (true: the lake gets deeper
## farther out). Rivers, deep in the middle, use the depth instead (false).
@export var deep_bias_by_cast_distance: bool = true

@export_group("Hotspots")
@export var hotspot_definitions: Array[FishingHotspot] = []

@export_group("Areas")
## Where fish swim and where casts land (world x, z).
@export var swim_area_min: Vector2 = Vector2(-14.0, -38.0)
@export var swim_area_max: Vector2 = Vector2(14.0, -2.0)
@export var fishing_area_min: Vector2 = Vector2(-13.0, -36.0)
@export var fishing_area_max: Vector2 = Vector2(13.0, -2.0)

@export_group("Atmosphere")
## Optional: replaces the fishing scene's sky / fog / ambient settings.
@export var world_environment: Environment
## Optional: replaces the underwater look (its fog density follows clarity).
@export var underwater_look: Environment
## Sunlight and sky on top of the time of day (shade, haze).
@export var sun_energy_scale: float = 1.0
@export var sun_tint: Color = Color.WHITE
@export var ambient_energy_scale: float = 1.0
@export var sky_tint: Color = Color.WHITE
## Looping ambience. Empty = the placeholder for ambience_preset.
@export var ambience_sound: AudioStream
## "lake" or "river" placeholder ambience.
@export var ambience_preset: StringName = &"lake"
@export_range(-40.0, 6.0) var ambience_volume_db: float = -16.0
## Shown when a new time of day starts here (morning .. night). Empty = the
## fishing UI's defaults.
@export var period_messages: PackedStringArray = PackedStringArray()

@export_group("Current effects")
## Float drift speed (m/s) at current strength 1, while the bait rests.
@export var current_drift_speed: float = 0.22
## Farthest the float drifts from where it landed (m).
@export var current_drift_max: float = 3.5
## Added to a hooked fish's fight strength at current strength 1.
@export var current_fight_bonus: float = 0.1


func get_entry(fish: FishData) -> LocationFish:
	for e in available_fish:
		if e != null and e.fish == fish:
			return e
	return null


## Every species here (catchable or not).
func get_species() -> Array[FishData]:
	var out: Array[FishData] = []
	for e in available_fish:
		if e != null and e.fish != null and not out.has(e.fish):
			out.append(e.fish)
	return out


## Species that can bite here (catchable, with a bite weight above 0 here;
## schools listed with weight 0 only swim around).
func get_catchable_fish() -> Array[FishData]:
	var out: Array[FishData] = []
	for f in get_species():
		var e := get_entry(f)
		if f.catchable and (e == null or e.get_spawn_weight() > 0.0):
			out.append(f)
	return out


## The location's bite weights by species id (from available_fish).
func get_fish_spawn_weights() -> Dictionary:
	var out := {}
	for e in available_fish:
		if e != null and e.fish != null:
			out[e.fish.id] = e.get_spawn_weight()
	return out


func get_time_modifier(period: int) -> float:
	if period < 0 or period >= time_modifiers.size():
		return 1.0
	return maxf(time_modifiers[period], 0.0)


func get_hotspot(id: StringName) -> FishingHotspot:
	for h in hotspot_definitions:
		if h != null and h.hotspot_id == id:
			return h
	return null


## The hotspot with the strongest influence at a point (world x, z), or null.
func get_hotspot_at(point: Vector2, min_influence: float = 0.05) -> FishingHotspot:
	var best: FishingHotspot
	var best_i: float = min_influence
	for h in hotspot_definitions:
		if h == null:
			continue
		var i: float = h.get_influence(point)
		if i >= best_i:
			best_i = i
			best = h
	return best


func get_current_velocity() -> Vector2:
	if water_current_strength <= 0.0 or current_direction.length_squared() < 0.0001:
		return Vector2.ZERO
	return current_direction.normalized() * water_current_strength


# --------------------------------------------------- clarity (0.5 = Jambidan)
## Underwater fog (0.1 at the reference clarity).
func get_underwater_fog_density() -> float:
	return lerpf(0.16, 0.04, water_clarity)


## Multiplies how far fish notice the bait (1 at the reference).
func get_detection_factor() -> float:
	return lerpf(0.8, 1.2, water_clarity)


## Points added to every fish's caution threshold (0 at the reference).
func get_caution_offset() -> float:
	return (water_clarity - REFERENCE_CLARITY) * 12.0


## Fish shadows seen from above (FishActivityIndicators).
func get_shadow_strength() -> float:
	return lerpf(0.24, 0.44, water_clarity)


func get_shadow_max_depth() -> float:
	return lerpf(1.6, 3.6, water_clarity)


# --------------------------------------------------- menu texts
func get_type_name() -> String:
	return ENVIRONMENT_TYPE_NAMES[clampi(environment_type, 0, ENVIRONMENT_TYPE_NAMES.size() - 1)]


func describe_depth() -> String:
	return water_depth_profile.describe() if water_depth_profile != null else "?"


func describe_clarity() -> String:
	if water_clarity < 0.3:
		return "Muddy"
	if water_clarity < 0.55:
		return "Murky"
	if water_clarity < 0.8:
		return "Clear"
	return "Crystal clear"


func describe_current() -> String:
	if water_current_strength < 0.05:
		return "Still"
	if water_current_strength < 0.35:
		return "Gentle"
	if water_current_strength < 0.7:
		return "Moderate"
	return "Strong"
