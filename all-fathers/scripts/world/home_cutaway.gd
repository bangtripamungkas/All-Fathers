class_name HomeCutaway
extends Node
## Decides which home walls and roofs are cut away (1.1), so the father is
## never hidden from the isometric camera (which looks from the +X/+Z side).
##
## Inside the house: every wall in front of the father (larger z for walls
## along X, larger x for walls along Z) drops, so his room and everything
## towards the camera is open, like a doll's house. Walls behind him stay
## up and show their decor.
## Outside: a wall only drops when it actually stands between him and the
## camera (his sight line towards the camera hits it below wall height).
## Roofs (carport, gazebo, awning) hide while he is under or just behind them.

## Usually the father.
@export var target: Node3D
## House floor rectangle (x, z): inside it the doll's-house rule applies.
@export var house_min: Vector2 = Vector2(-9.0, -6.0)
@export var house_max: Vector2 = Vector2(6.0, 3.0)
## Nodes holding CutawayWall children (searched recursively).
@export var wall_roots: Array[NodePath] = []
## Roof meshes (MeshInstance3D) to hide while the father is under them or
## just behind them; their area comes from the mesh bounds.
@export var roof_paths: Array[NodePath] = []
## Distance (m) a wall must be ahead before it changes (stops flicker in doors).
@export var hysteresis: float = 0.2

var _walls: Array[CutawayWall] = []
var _roofs: Array[MeshInstance3D] = []
var _roof_rects: Array[Rect2] = []


func _ready() -> void:
	for p in wall_roots:
		var root := get_node_or_null(p)
		if root == null:
			continue
		for n in root.find_children("*", "Node3D", true, false):
			if n is CutawayWall:
				_walls.append(n as CutawayWall)
	_find_target()
	for p in roof_paths:
		var roof := get_node_or_null(p) as MeshInstance3D
		if roof == null:
			continue
		var box: AABB = roof.global_transform * roof.get_aabb()
		# Grown towards -x / -z by the roof height: from there the roof hides
		# the father from the camera (sight line climbs 1 m per metre).
		var h: float = box.position.y
		_roofs.append(roof)
		_roof_rects.append(Rect2(box.position.x - h, box.position.z - h, box.size.x + h, box.size.z + h))
	update_now(true)


func _physics_process(_delta: float) -> void:
	if target == null:
		_find_target()
	update_now(false)


func _find_target() -> void:
	if target == null:
		target = get_tree().root.find_child("Father", true, false) as Node3D


func get_walls() -> Array[CutawayWall]:
	return _walls


func is_inside(pos: Vector3) -> bool:
	return pos.x > house_min.x and pos.x < house_max.x and pos.z > house_min.y and pos.z < house_max.y


func update_now(instant: bool) -> void:
	if target == null or not is_instance_valid(target):
		return
	var p: Vector3 = target.global_position
	var inside: bool = is_inside(p)
	for w in _walls:
		w.set_lowered(_should_lower(w, p, inside), instant)
	for i in _roofs.size():
		_roofs[i].visible = not _roof_rects[i].has_point(Vector2(p.x, p.z))


func _should_lower(w: CutawayWall, p: Vector3, inside: bool) -> bool:
	var ahead: float          # how far the wall is in front of the father
	var along: float          # father coordinate along the wall
	if w.axis == 0:
		ahead = w.line - p.z
		along = p.x
	else:
		ahead = w.line - p.x
		along = p.z
	var margin: float = -hysteresis if w.lowered else hysteresis
	if inside:
		return ahead > margin
	# Outside: the sight line to the camera climbs 1 m per metre towards +x
	# and +z (35.26 deg iso pitch, 45 deg yaw). It crosses the wall `ahead`
	# metres later, at along + ahead, and at height ahead (feet) .. ahead+1.7.
	if ahead <= margin or ahead > w.height + 0.4:
		return false
	var cross: float = along + ahead
	return cross > w.span_min - 0.8 and cross < w.span_max + 0.8
