class_name LocationEnvironment
extends Node3D
## Root of a location's scenery scene (1.0), e.g.
## scenes/locations/forest_river/forest_river_environment.tscn. The
## FishingSite instances it in the shared fishing scene and reads:
## - angler_spot: where the angler's eyes are (the FishingRig goes there;
##   its -Z is the casting direction). Keep it near (0, ~2.1, ~3) facing -Z:
##   the fish AI and cameras expect open water toward -Z.
## - solid_objects (+ nodes in the "fishing_solid" group): things the
##   underwater camera must not pass through (the jetty, the rock ledge).
## - lily_pad_parent: optional node whose "LilyPad..." children get stems.
## - underwater_overrides: UnderwaterEnvironment properties for this place
##   (rock_count, eelgrass_clumps, lakebed_material, ...).
## - water_surfaces: water meshes whose shader gets the current (flow).
## - obstacles: boulders standing in the water, Vector4(x, z, radius, top
##   height above the water): fish swim around them (RiverBanks draws them).
## Lanterns (DockLantern) and litter (LakeTrash) inside the scene are wired
## to the shared lighting and lake bed automatically.
## - batch_roots: static scenery containers (trees, reeds, rocks) whose
##   identical parts are merged into MultiMeshes at load (StaticMeshBatcher,
##   Android 1.0.1): far fewer draw calls, same look. Only for nodes that
##   never move or change material.

@export var angler_spot: Node3D
@export var solid_objects: Array[Node3D] = []
@export var lily_pad_parent: Node
@export var underwater_overrides: Dictionary = {}
@export var water_surfaces: Array[GeometryInstance3D] = []
@export var obstacles: Array[Vector4] = []
@export var batch_roots: Array[Node3D] = []
## Area chunk of one batch (m): bigger = fewer draw calls, less culling.
@export var batch_chunk_size: float = 80.0

## Quality profile for scenery (1.0): -1 = automatic, 0 = high (e.g. POCO
## X7 Pro, 60 FPS), 1 = low (e.g. Advan Tab VX, 30 FPS). A settings menu can
## set this later.
static var quality_override: int = -1


## Low quality: fewer plants and stones. Automatic: phones / tablets with a
## small screen (under ~1.6 megapixels) count as low.
static func is_low_quality() -> bool:
	if quality_override >= 0:
		return quality_override == 1
	if not OS.has_feature("mobile"):
		return false
	var px: Vector2i = DisplayServer.screen_get_size()
	return px.x * px.y < 1600000


func _ready() -> void:
	if not batch_roots.is_empty():
		# Deferred: after every child (and the underwater lily stems) is built.
		_batch_scenery.call_deferred()


func _batch_scenery() -> void:
	# High profile: only evenly scaled parts (the look stays exact). Low
	# profile: squashed leaf clumps too (slightly flatter shading, fewer draws).
	StaticMeshBatcher.max_scale_ratio = 100.0 if is_low_quality() else 1.02
	var n: int = StaticMeshBatcher.batch(batch_roots, batch_chunk_size, 2)
	print_verbose("LocationEnvironment: batched %d scenery meshes" % n)


## The obstacles as UnderwaterEnvironment / fish obstacles:
## [{"center": Vector3, "radius": float}] (depth: how deep the water is).
func get_fish_obstacles(depth_at: Callable) -> Array:
	var out: Array = []
	for o in obstacles:
		var depth: float = float(depth_at.call(o.x, o.y))
		out.append({"center": Vector3(o.x, -depth * 0.5, o.y), "radius": o.z * 1.1})
	return out


func get_solid_objects() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n in solid_objects:
		if n != null and not out.has(n):
			out.append(n)
	if is_inside_tree():
		for n in get_tree().get_nodes_in_group("fishing_solid"):
			if n is Node3D and is_ancestor_of(n) and not out.has(n):
				out.append(n)
	return out
