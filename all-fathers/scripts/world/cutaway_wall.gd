class_name CutawayWall
extends Node3D
## One wall segment of the home (1.1) that can drop to a low stub so the
## isometric camera sees into the rooms (like a doll's house). It holds two
## children made by tools/build_home.gd:
##   Full - the wall at full height with its windows, doors and wall decor
##   Low  - a knee-high stub with the same openings and a dark cap
## Collision lives elsewhere (always full height), and the wall's shadow
## comes from one shared shadow-only mesh, so lighting never changes.
## HomeCutaway decides when a wall is lowered.

## 0: the wall runs along X (its line is a z value).
## 1: the wall runs along Z (its line is an x value).
@export_enum("Along X", "Along Z") var axis: int = 0
## The wall's line: z for axis 0, x for axis 1.
@export var line: float = 0.0
## The extent along the wall: x range for axis 0, z range for axis 1.
@export var span_min: float = 0.0
@export var span_max: float = 1.0
@export var height: float = 2.8
@export var low_height: float = 0.55
## Seconds the drop / rise takes.
@export var blend_time: float = 0.16

var lowered: bool = false

var _full: Node3D
var _low: Node3D
var _tween: Tween


func _ready() -> void:
	_full = get_node_or_null(^"Full") as Node3D
	_low = get_node_or_null(^"Low") as Node3D
	_apply_instant()


## Lowers (true) or raises (false) the wall, with a short blend.
func set_lowered(on: bool, instant: bool = false) -> void:
	if on == lowered:
		return
	lowered = on
	if instant or not is_inside_tree() or _full == null or _low == null:
		_apply_instant()
		return
	if _tween != null:
		_tween.kill()
	var low_scale: float = clampf(low_height / maxf(height, 0.01), 0.05, 1.0)
	_tween = create_tween()
	if on:
		_full.visible = true
		_low.visible = false
		_tween.tween_property(_full, "scale:y", low_scale, blend_time).set_trans(Tween.TRANS_SINE)
		_tween.tween_callback(_apply_instant)
	else:
		_full.visible = true
		_low.visible = false
		_full.scale.y = low_scale
		_tween.tween_property(_full, "scale:y", 1.0, blend_time).set_trans(Tween.TRANS_SINE)


func _apply_instant() -> void:
	if _full != null:
		_full.scale.y = 1.0
		_full.visible = not lowered
	if _low != null:
		_low.visible = lowered
