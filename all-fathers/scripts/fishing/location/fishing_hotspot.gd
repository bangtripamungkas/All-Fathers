class_name FishingHotspot
extends Resource
## A place at a fishing location where fish gather (1.0): a deep pool, weed
## beds, a shaded undercut bank. A hotspot never guarantees a bite: it adds a
## few appeal points, draws some fish to it, shifts which species bites and
## how big, and shows natural signs (ripples, bubbles, a fish rolling) - the
## player still needs the right bait and technique.
##
## Its influence is 1 at the centre and fades smoothly to 0 at `radius`.
## Everything is scaled by its strength for the time of day
## (activity_by_period).

## Signs on the water (FishingSite / HotspotCues). Vegetation is a cue the
## environment scene itself provides (reeds, lily pads, an overhanging tree);
## the flag only tells the location menu and the docs.
enum Cue { RIPPLES = 1, BUBBLES = 2, VEGETATION = 4, FISH_MOVEMENT = 8 }

@export var hotspot_id: StringName = &""
@export var display_name: String = "Hotspot"
@export_multiline var description: String = ""
## Centre (world x, z) and radius (m).
@export var center: Vector2 = Vector2.ZERO
@export var radius: float = 4.0
## Change of the bed depth here (m, + = deeper, - = a shoal). Shapes the
## underwater terrain; 0 = the bed stays as the depth profile makes it.
@export var depth_offset: float = 0.0
## Species multipliers here, by FishData.id (presence and bite weight).
## Missing species = 1. E.g. {&"lapisbaja_purba": 2.0}.
@export var species_multipliers: Dictionary[StringName, float] = {}
## Appeal points for a bait at the centre (fades to 0 at the edge), scaled
## by the species multiplier (capped at 1.5). Small on purpose: Tilapia need
## 66 points, so +4 helps a good presentation, it does not make a bad one work.
@export var appeal_points: float = 4.0
## Chance (0..1) that a fish of a favoured species heading somewhere new
## picks a spot in this hotspot.
@export_range(0.0, 1.0) var attraction: float = 0.25
## Extra chance that fish are brought nearer when the bait lands here.
@export_range(0.0, 1.0) var gather_bonus: float = 0.15
## Size class multipliers (MISERABLE .. MONSTER) for fish met here. Empty = none.
@export var size_class_bias: PackedFloat32Array = PackedFloat32Array()
## Strength per GameClock period (morning, afternoon, evening, night).
@export var activity_by_period: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
## Natural signs shown here (Cue flags).
@export_flags("Ripples", "Bubbles", "Vegetation", "Fish movement") var cues: int = 1
## About how many signs per 10 s at full strength with fish around.
@export var cue_rate: float = 1.2


## 1 at the centre .. 0 at the radius (world x, z).
func get_influence(point: Vector2) -> float:
	if radius <= 0.0:
		return 0.0
	var d: float = point.distance_to(center)
	if d >= radius:
		return 0.0
	return 1.0 - smoothstep(radius * 0.35, radius, d)


func get_strength(period: int) -> float:
	if period < 0 or period >= activity_by_period.size():
		return 1.0
	return maxf(activity_by_period[period], 0.0)


func get_species_multiplier(fish: FishData) -> float:
	if fish == null:
		return 1.0
	return maxf(float(species_multipliers.get(fish.id, 1.0)), 0.0)


func has_cue(cue: Cue) -> bool:
	return (cues & cue) != 0


## Random point (world x, z) inside the hotspot, denser toward the centre.
func random_point(rng: RandomNumberGenerator) -> Vector2:
	var a: float = rng.randf() * TAU
	var r: float = sqrt(rng.randf()) * radius * 0.75
	return center + Vector2(cos(a), sin(a)) * r
