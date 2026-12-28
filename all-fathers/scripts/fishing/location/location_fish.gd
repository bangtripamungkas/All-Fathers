class_name LocationFish
extends Resource
## One species at one fishing location (1.0): how common it is here, which
## sizes, which depth it likes and when it is about. The species itself
## (behaviour, bait preferences, caution, fight) stays in its FishData, so
## the same fish can live in several locations with different numbers.
##
## All values are neutral by default (1 / empty / no depth preference): a
## location listing a fish with defaults behaves exactly like before 1.0.

@export var fish: FishData
## Bite weight here (how often this species is the one that bites, compared
## with the others). < 0 = the species' own FishData.spawn_weight.
@export var spawn_weight: float = -1.0
## x FishData.population: how many swim here.
@export var population_multiplier: float = 1.0
## Multiplies the species' size class weights here, MISERABLE .. MONSTER
## (6 values). Empty = the species' normal sizes.
@export var size_class_bias: PackedFloat32Array = PackedFloat32Array()
## Water depth (m) this species likes here.
@export var preferred_depth: Vector2 = Vector2(0.0, 99.0)
## 0 = depth does not matter .. 1 = almost only found at the preferred depth
## (spawning, swimming and which fish bites).
@export_range(0.0, 1.0) var depth_affinity: float = 0.0
## Activity multiplier per GameClock period (morning, afternoon, evening,
## night), on top of FishData.activity_by_period and the location's
## time_modifiers.
@export var activity_by_period: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
## 1.0.1: use the species' own FishData.preferred_depth / depth_affinity
## instead of the two values above (off = the values above, as in 1.0).
@export var use_species_depth: bool = false


func get_spawn_weight() -> float:
	if fish == null:
		return 0.0
	return fish.spawn_weight if spawn_weight < 0.0 else spawn_weight


## 1 inside preferred_depth; outside it falls off (by depth_affinity) the
## farther the water is from that range.
func get_depth_factor(depth: float) -> float:
	var affinity: float = get_depth_affinity()
	if affinity <= 0.0:
		return 1.0
	var range_m: Vector2 = get_preferred_depth()
	var outside: float = maxf(range_m.x - depth, depth - range_m.y)
	if outside <= 0.0:
		return 1.0
	return 1.0 - affinity * (1.0 - exp(-outside / 0.6))


## The depth range in use here (this entry's, or the species' own).
func get_preferred_depth() -> Vector2:
	return fish.preferred_depth if use_species_depth and fish != null else preferred_depth


func get_depth_affinity() -> float:
	return fish.depth_affinity if use_species_depth and fish != null else depth_affinity


func get_activity_multiplier(period: int) -> float:
	if period < 0 or period >= activity_by_period.size():
		return 1.0
	return maxf(activity_by_period[period], 0.0)
