class_name FishData
extends Resource
## One kind of fish. Create a new fish by duplicating a .tres file in
## res://data/fish/ and editing it in the Inspector - no code needed.

enum Rarity { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY }
## Size categories, judged per species (a "huge" minnow is still small).
enum SizeClass { MISERABLE, SMALL, MEDIUM, LARGE, HUGE, MONSTER }
const SIZE_CLASS_NAMES := ["Miserable", "Small", "Medium", "Large", "Huge", "Monster"]

## Internal id, e.g. "ikan_nila".
@export var id: StringName = &""
## Name shown to the player.
@export var display_name: String = "Fish"
## Indonesian / local name, shown under the display name.
@export var local_name: String = ""
@export_multiline var description: String = ""
@export var rarity: Rarity = Rarity.COMMON
## 0 = very easy to reel in, 1 = extremely hard.
@export_range(0.0, 1.0, 0.01) var difficulty: float = 0.3
## Smallest and largest size a caught fish can have, in centimeters.
@export var min_size_cm: float = 20.0
@export var max_size_cm: float = 35.0
## How often this fish bites compared to others (higher = more often).
@export var spawn_weight: float = 10.0
## If true, this fish is found more often after long casts (deep water).
@export var prefers_deep_water: bool = false
## 3D model scene (head facing +Z, centered on the origin).
@export var model_scene: PackedScene
## Length of the model at scale 1, in centimeters (used to frame it on screen).
@export var model_length_cm: float = 30.0


@export_group("Behaviour (underwater)")
## How many of this fish swim in the lake at once.
@export var population: int = 6
## Cruising and burst (fleeing / striking) speed, in meters per second.
@export var cruise_speed: float = 0.35
@export var burst_speed: float = 1.4
## How quickly the fish speeds up, in m/s per second (slows down 1.5x faster).
@export var acceleration: float = 0.9
## How quickly the fish can turn, in degrees per second.
@export var turn_rate_degrees: float = 140.0
## Tail beats per second at cruising speed (faster when bursting).
@export var tail_beat_frequency: float = 2.2
## 0 = loner, 1 = stays tightly with others of its kind.
@export_range(0.0, 1.0) var schooling: float = 0.2
## Preferred swimming height above the lake bottom, min and max, in meters.
@export var swim_height: Vector2 = Vector2(0.3, 1.4)
## Distance at which it can notice the bait, in meters.
@export var detection_radius: float = 4.0
## Legacy (before 0.7): the fish AI now uses the appeal score against
## `caution` (group "Appeal"). Kept so older data still loads.
@export_range(0.0, 1.0) var interest_chance: float = 0.6
## Legacy (before 0.7), see interest_chance.
@export_range(0.0, 1.0) var bite_chance: float = 0.55
## Seconds spent inspecting the bait (random between x and y).
@export var inspect_time: Vector2 = Vector2(1.5, 3.5)
## If it does not bite: chance to back off and look again instead of leaving.
@export_range(0.0, 1.0) var hesitation_chance: float = 0.5
## Most times it comes back to look before giving up.
@export var max_inspections: int = 3
## Seconds it ignores the bait after losing interest.
@export var ignore_cooldown: float = 12.0
## Fish of this kind can be hooked (false = scenery fish, e.g. small minnows).
@export var catchable: bool = true

@export_group("Activity (time of day)")
## How active this fish is in the morning, afternoon, evening and night
## (GameClock periods, in that order). 1 = normal, 0 = not around at all,
## above 1 = very active. It changes how many are in the lake, how curious
## and lively they are, how readily they bite and how often this species
## is the one that bites. A species that only appears in the afternoon
## would use e.g. (0, 1.2, 0.3, 0).
@export var activity_by_period: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0, 1.0])

@export_group("Size classes")
## Upper size limit (cm) of MISERABLE, SMALL, MEDIUM, LARGE and HUGE, in
## that order; anything bigger is a MONSTER (up to max_size_cm). Leave
## empty to spread the classes evenly between min_size_cm and max_size_cm.
@export var size_class_limits_cm: PackedFloat32Array = PackedFloat32Array()
## How common each class is, MISERABLE to MONSTER (relative weights).
@export var size_class_weights: PackedFloat32Array = PackedFloat32Array([14.0, 28.0, 30.0, 17.0, 8.0, 3.0])
## Fight strength added to `difficulty` for the smallest (x) and the
## largest (y) fish: big fish resist more.
@export var size_strength_bonus: Vector2 = Vector2(-0.12, 0.15)
## Bigger fish are not just scaled up: their body gets deeper and thicker
## (height and width grow with (size / model size) ^ this).
@export_range(0.0, 1.0) var girth_growth: float = 0.35
## How strongly body proportions change with size, on top of girth: big
## fish get a smaller-looking head, a thick tail base and bigger fins,
## small ones a big head and small fins (0 = same shape at every size).
@export_range(0.0, 1.0) var shape_change: float = 0.8
## Weight from length: weight_g = weight_a * length_cm ^ weight_b (the usual
## fisheries length-weight formula; b is about 3 for most fish).
@export var weight_a: float = 0.0158
@export var weight_b: float = 3.0

@export_group("Bait response")
## Interest in a bait that is moving (being reeled in before a bite), compared
## to a still one: hunters chase movement (> 1), grazers are put off (< 1).
@export var moving_bait_interest: float = 1.0
## 0..1: chance per check that a fish waiting near the bait darts in to snatch
## it from the fish that is inspecting it.
@export_range(0.0, 1.0) var snatch_chance: float = 0.08

@export_group("Appeal (0.7)")
## Caution threshold, in appeal points (see BaitAppeal). A fish strikes when
## the bait's appeal score reaches it, and follows a bait from
## FishingConfig.follow_ratio of it. Bold individuals lower it a little.
## Roughly: 50 = easy, 60 = normal, 70+ = needs good technique.
@export var caution: float = 60.0
## Points this species adds to (or takes from) each bait type, in
## BaitData.BaitType order: worm, bread, insect, small fish, artificial lure.
@export var bait_type_appeal: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])

@export_group("Jumping")
## 0 = never leaps out of the water when hooked .. 1 = acrobat.
@export_range(0.0, 1.0) var jump_tendency: float = 0.4
## Height of a leap above the water (m) for the smallest .. largest fish.
@export var jump_height: Vector2 = Vector2(0.25, 0.8)

@export_group("Identity & habitat (1.0.1)")
## Scientific name, e.g. "Oreochromis niloticus" (empty for fictional fish).
@export var scientific_name: String = ""
## Fish family / group shown in a future encyclopedia, e.g. "Cichlid".
@export var family: String = ""
## Short habitat text, e.g. "Still, warm water near weed beds".
@export var habitat: String = ""
## Habitat tags (still_water, river, vegetation, bottom, deep, open_water,
## current, shallows): data for the menus and a future encyclopedia.
@export var habitat_tags: PackedStringArray = PackedStringArray()
## Typical depth range of the species in metres. Used by a location's
## LocationFish entry when its use_species_depth is on.
@export var preferred_depth: Vector2 = Vector2(0.0, 99.0)
## How strictly the species keeps to preferred_depth (0 = anywhere .. 1).
@export_range(0.0, 1.0) var depth_affinity: float = 0.0

@export_group("Fight style (1.0.1)")
## How it fights, as a label (menus, encyclopedia). The numbers below do the
## work; all 1 = the plain fight of 0.9.2 (Tilapia and Armorfish).
@export var fight_style: FightStyle = FightStyle.BALANCED
## Stamina: x the time it takes to tire (a carp keeps going).
@export var fight_stamina: float = 1.0
## Length of its runs (x run duration): long-running Patin.
@export var run_length: float = 1.0
## How often it starts a run (x run chance).
@export var run_frequency: float = 1.0
## How fast it swims sideways on a run (x side speed).
@export var run_speed: float = 1.0
## How often a run changes direction (x turn rate): darting Tawes.
@export var turn_frequency: float = 1.0
## Pull while it is not running (x the resting pull): bottom-huggers hold.
@export var holding_pull: float = 1.0
## Length of its sulks (x sulk phase time): catfish dig in and sulk.
@export var sulk_length: float = 1.0
## Strength of sudden head-shake surges (x surge strength).
@export var surge_power: float = 1.0

enum FightStyle { BALANCED, RUNNER, BULLDOG, BOTTOM_DIGGER, SPRINTER, AMBUSHER, POWERHOUSE }
const FIGHT_STYLE_NAMES := ["Balanced", "Long runner", "Bulldog", "Bottom digger", "Darting sprinter", "Ambush brawler", "Powerhouse"]


static func fight_style_name(value: int) -> String:
	return FIGHT_STYLE_NAMES[clampi(value, 0, FIGHT_STYLE_NAMES.size() - 1)]


## Every species in res://data/fish/ (for menus and a future encyclopedia),
## sorted by display name.
static func load_all(dir_path: String = "res://data/fish/") -> Array[FishData]:
	var out: Array[FishData] = []
	for file in ResourceLoader.list_directory(dir_path):
		if file.ends_with(".tres"):
			var f := load(dir_path + file) as FishData
			if f != null:
				out.append(f)
	out.sort_custom(func(a: FishData, b: FishData) -> bool: return a.display_name < b.display_name)
	return out


## Preference points for a bait type (BaitData.BaitType), 0 if not set.
func get_bait_type_points(bait_type: int) -> float:
	return bait_type_appeal[bait_type] if bait_type >= 0 and bait_type < bait_type_appeal.size() else 0.0


## Activity in a GameClock period (0 morning .. 3 night).
func get_activity(period: int) -> float:
	if period < 0 or period >= activity_by_period.size():
		return 1.0
	return maxf(activity_by_period[period], 0.0)


## Random size for a fish: a size class by its weight, then a size inside
## that class. bias (optional, 6 values) multiplies the class weights, e.g.
## FishingConfig.get_size_bias(reach) so long casts meet bigger fish.
func roll_size_cm(bias: PackedFloat32Array = PackedFloat32Array()) -> float:
	var total: float = 0.0
	for i in 6:
		total += get_class_chance_weight(i, bias)
	var roll: float = randf() * total
	var size_class: int = SizeClass.MONSTER
	for i in 6:
		roll -= get_class_chance_weight(i, bias)
		if roll <= 0.0:
			size_class = i
			break
	var r: Vector2 = get_size_class_range(size_class)
	return snappedf(clampf(randf_range(r.x, r.y), min_size_cm, max_size_cm), 0.1)


## Relative chance of a size class (with an optional distance bias).
func get_class_chance_weight(size_class: int, bias: PackedFloat32Array = PackedFloat32Array()) -> float:
	var b: float = bias[size_class] if size_class < bias.size() else 1.0
	return _class_weight(size_class) * maxf(b, 0.0)


## Probability (0..1) of each size class, MISERABLE..MONSTER, with a bias.
func get_class_probabilities(bias: PackedFloat32Array = PackedFloat32Array()) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var total: float = 0.0
	for i in 6:
		total += get_class_chance_weight(i, bias)
	for i in 6:
		out.append(get_class_chance_weight(i, bias) / maxf(total, 0.0001))
	return out


## Weight of a fish this long, in grams. girth: the individual's plumpness
## (1 = normal; the swimming fish vary by a few percent).
func get_weight_g(size_cm: float, girth: float = 1.0) -> float:
	return weight_a * pow(maxf(size_cm, 0.1), weight_b) * girth * girth


## "640 g" or "2.35 kg".
static func format_weight(grams: float) -> String:
	if grams < 1000.0:
		return "%d g" % roundi(grams)
	return "%.2f kg" % (grams / 1000.0)


## -1 (smallest of its kind) .. +1 (largest): drives the size-dependent body
## proportions in the fish shaders (see FishModel.set_size_morph).
func get_size_morph(size_cm: float) -> float:
	return (get_size_ratio(size_cm) * 2.0 - 1.0) * shape_change


## How high (m above the water) a fish this long leaps when it jumps.
func get_jump_height(size_cm: float) -> float:
	return lerpf(jump_height.x, jump_height.y, get_size_ratio(size_cm))


## The size class of a fish this long.
func get_size_class(size_cm: float) -> SizeClass:
	for i in 5:
		if size_cm < _class_limit(i):
			return i as SizeClass
	return SizeClass.MONSTER


## Smallest and largest size (cm) of a size class for this species.
func get_size_class_range(size_class: int) -> Vector2:
	var lo: float = min_size_cm if size_class <= 0 else _class_limit(size_class - 1)
	var hi: float = max_size_cm if size_class >= 5 else _class_limit(size_class)
	return Vector2(lo, hi)


## 0 = smallest possible, 1 = largest possible.
func get_size_ratio(size_cm: float) -> float:
	return clampf(inverse_lerp(min_size_cm, max_size_cm, size_cm), 0.0, 1.0) if max_size_cm > min_size_cm else 0.5


## How hard a fish of this size fights (0..1): difficulty plus size bonus.
func get_fight_strength(size_cm: float) -> float:
	return clampf(difficulty + lerpf(size_strength_bonus.x, size_strength_bonus.y, get_size_ratio(size_cm)), 0.0, 0.97)


## Model scale for a fish this long (x = width, y = height, z = length).
func get_body_scale(size_cm: float) -> Vector3:
	var s: float = size_cm / maxf(model_length_cm, 1.0)
	var girth: float = pow(maxf(s, 0.01), girth_growth)
	return Vector3(s * girth, s * girth, s)


static func size_class_name(value: int) -> String:
	return SIZE_CLASS_NAMES[clampi(value, 0, 5)]


## Size class colours (0.6.1): blue for the smallest, through cyan, green,
## gold and orange, to deep red for a MONSTER. Bright: text, stamps, bars.
const SIZE_CLASS_COLORS: Array[Color] = [
	Color(0.48, 0.64, 1.0),   # MISERABLE - blue
	Color(0.38, 0.85, 0.98),  # SMALL - cyan
	Color(0.38, 0.9, 0.6),    # MEDIUM - green / teal
	Color(1.0, 0.83, 0.28),   # LARGE - gold
	Color(1.0, 0.5, 0.22),    # HUGE - orange
	Color(1.0, 0.3, 0.32),    # MONSTER - red
]
## Dark versions for backgrounds (the results screen): white text and the
## fish stay readable on them.
const SIZE_CLASS_BACKGROUNDS: Array[Color] = [
	Color(0.07, 0.11, 0.27),  # MISERABLE - deep blue
	Color(0.04, 0.17, 0.25),  # SMALL - blue / cyan
	Color(0.04, 0.2, 0.17),   # MEDIUM - teal / green
	Color(0.25, 0.18, 0.03),  # LARGE - gold / amber
	Color(0.29, 0.1, 0.04),   # HUGE - orange / red
	Color(0.24, 0.03, 0.07),  # MONSTER - maroon
]


static func size_class_color(value: int) -> Color:
	return SIZE_CLASS_COLORS[clampi(value, 0, 5)]


static func size_class_background(value: int) -> Color:
	return SIZE_CLASS_BACKGROUNDS[clampi(value, 0, 5)]


func _class_limit(i: int) -> float:
	if size_class_limits_cm.size() >= 5:
		return size_class_limits_cm[i]
	return lerpf(min_size_cm, max_size_cm, [0.12, 0.3, 0.6, 0.8, 0.93][i])


func _class_weight(i: int) -> float:
	return maxf(size_class_weights[i], 0.0) if i < size_class_weights.size() else 1.0


## Chance weight for this fish, given how far the line was cast (reach:
## 0 = shortest cast .. 1 = longest; FishingConfig.get_reach).
func get_spawn_weight(reach: float) -> float:
	if prefers_deep_water:
		return spawn_weight * lerpf(0.25, 2.5, clampf(reach, 0.0, 1.0))
	return spawn_weight


static func rarity_name(value: Rarity) -> String:
	return ["Common", "Uncommon", "Rare", "Epic", "Legendary"][value]


static func rarity_color(value: Rarity) -> Color:
	return [
		Color(0.85, 0.85, 0.85),
		Color(0.45, 0.85, 0.45),
		Color(0.4, 0.65, 1.0),
		Color(0.75, 0.45, 1.0),
		Color(1.0, 0.7, 0.2),
	][value]
