@tool
class_name WaterDepthProfile
extends Resource
## How deep the water is at a fishing location (1.0). The UnderwaterEnvironment
## builds the bed from it, fish use it to find the depth they like, and the
## location menu shows its range.
##
## Every location uses the same frame as Jambidan Lake: water surface at
## y = 0, the angler near z = +3 looking toward -Z (open water), x across.
##
## Depth along z: without a depth_curve it rises smoothly from shallow_depth
## (at shallow_z) to deep_depth (at deep_z) - the old lake. With a curve, the
## curve's x axis runs from curve_z_start (0) to curve_z_end (1) and its value
## blends shallow_depth (0) .. deep_depth (1): a river with a deep channel in
## the middle and shallow banks on both sides is one curve.

@export_group("Area")
## Bed area built under water (world x, z), in meters.
@export var area_min: Vector2 = Vector2(-18.0, -44.0)
@export var area_max: Vector2 = Vector2(18.0, 4.0)
@export var cell_size: float = 0.6

@export_group("Depth")
## Water depth (m) at the shallow and the deep end.
@export var shallow_depth: float = 1.55
@export var deep_depth: float = 2.9
## Without a curve: depth goes shallow -> deep between these z values.
@export var shallow_z: float = 1.0
@export var deep_z: float = -24.0
## Optional depth shape along z (see the header). Empty = smooth slope.
@export var depth_curve: Curve
@export var curve_z_start: float = 1.0
@export var curve_z_end: float = -24.0
## Bumps in the bed (m): large-scale and fine.
@export var noise_amplitude: float = 0.38
@export var detail_amplitude: float = 0.05
## The bed never comes closer to the surface than this (m).
@export var min_depth: float = 1.2
## The flat floor the bed blends into at the area edges (world y).
@export var bed_floor: float = -3.02
## Width (m) of that blend at the edges. 0 = no blend (rivers continue
## past the edges).
@export var edge_blend: float = 4.0
@export var random_seed: int = 11

@export_group("Deep zone")
## Fish that prefer deep water (FishData.prefers_deep_water) keep to this
## band of z: x = far edge, y = near edge. Jambidan: everything beyond
## z = -13 (x = -1000). A river channel: e.g. (-16, -6).
@export var deep_zone: Vector2 = Vector2(-1000.0, -13.0)


## 0 = shallow_depth .. 1 = deep_depth at this z, before bumps.
func get_depth_t(z: float) -> float:
	if depth_curve != null:
		var t: float = clampf(inverse_lerp(curve_z_start, curve_z_end, z), 0.0, 1.0)
		return clampf(depth_curve.sample(t), 0.0, 1.0)
	return smoothstep(shallow_z, deep_z, z)


## Water depth (m) at this z, before bumps.
func get_base_depth(z: float) -> float:
	return lerpf(shallow_depth, deep_depth, get_depth_t(z))


## "0.4-3.3 m" for the location menu.
func describe() -> String:
	return "%.1f-%.1f m" % [minf(shallow_depth, deep_depth), maxf(shallow_depth, deep_depth)]


## Copies these values onto an UnderwaterEnvironment (before its _ready).
func apply_to(env: UnderwaterEnvironment) -> void:
	env.area_min = area_min
	env.area_max = area_max
	env.cell_size = cell_size
	env.shallow_depth = shallow_depth
	env.deep_depth = deep_depth
	env.shallow_z = shallow_z
	env.deep_z = deep_z
	env.depth_curve = depth_curve
	env.curve_z_start = curve_z_start
	env.curve_z_end = curve_z_end
	env.noise_amplitude = noise_amplitude
	env.detail_amplitude = detail_amplitude
	env.min_depth = min_depth
	env.bed_floor = bed_floor
	env.edge_blend = edge_blend
	env.random_seed = random_seed
