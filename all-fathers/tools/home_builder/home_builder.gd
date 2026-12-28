class_name HomeBuilder
extends RefCounted
## Builds the 1.1 family home: res://scenes/environment/house.tscn and its
## furniture scenes (HomeProps), from the layout below. Run it from the
## editor with tools/rebuild_home.gd (File > Run). Hand edits made to
## house.tscn are LOST on a rebuild: change this file instead (or stop
## using the builder and edit the scene by hand from then on).
##
## Layout (metres; +X = east/right, +Z = south/street; camera at +X/+Z):
##   house          x -9 .. 6,  z -6 .. 3
##   back row       master bedroom | kids' bedroom | kitchen | study
##   front row      bathroom + living room | dining (open plan, aquarium divider)
##   terrace        x -7.6 .. 1.6, z 3 .. 5.1 (front door at x -2.5)
##   carport        x 6 .. 11.2 (two motorbikes, shelf, side door to dining)
##   garden         west strip x -14 .. -9 (vegetable trellis)
##   backyard       koi pond x -7 .. 4.2, z -12.8 .. -7.6, saung (gazebo)
##   fence + gates  z 8.6, street beyond, neighbours left, right and across

const HOUSE_PATH := "res://scenes/environment/house.tscn"
const WALL_H := 2.8
const LOW_H := 0.5
const EXT_T := 0.2
const INT_T := 0.12

const PLASTER_EXT := Color(0.94, 0.9, 0.81)
const PLASTER_INT := Color(0.96, 0.94, 0.89)
const CAP := Color(0.27, 0.28, 0.3)
const KIDS_GREEN := Color(0.72, 0.82, 0.6)
const PLINTH := Color(0.55, 0.53, 0.5)
const FRAME := Color(0.42, 0.26, 0.15)
const ROOF_RED := Color(0.66, 0.3, 0.2)

static var pal: HomePalette
static var _root: Node3D
static var _props := {}
static var _shadow_kit: HomeMeshKit


# --- entry point ----------------------------------------------------------------

static func build(overwrite_materials: bool = false) -> void:
	pal = HomePalette.new()
	pal.load_all(overwrite_materials)
	HomeProps.pal = pal
	_build_props()
	_root = Node3D.new()
	_root.name = "House"
	_root.set_script(load("res://scripts/world/home_environment.gd"))
	_shadow_kit = HomeMeshKit.new()
	_build_ground()
	_build_floors()
	_build_walls()
	_build_roofs()
	_build_yard()
	_build_street_and_neighbours()
	_build_vegetation()
	_build_furniture()
	_build_lights()
	_build_cutaway()
	var shadow := MeshInstance3D.new()
	shadow.name = "WallShadows"
	shadow.mesh = HomeProps.save_mesh(_shadow_kit.commit(), "home_wall_shadows")
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_add(_root.get_node("Walls"), shadow)
	_root.set("merge_roots", _paths(["Furniture/Static", "Furniture/Props"]))
	var scene := PackedScene.new()
	var err: int = scene.pack(_root)
	if err != OK:
		push_error("HomeBuilder: pack failed (%d)" % err)
	ResourceSaver.save(scene, HOUSE_PATH)
	_root.free()
	_props.clear()
	print("HomeBuilder: wrote ", HOUSE_PATH)


static func _build_props() -> void:
	_props.clear()
	_props.double_bed = HomeProps.double_bed()
	_props.kid_bed_blue = HomeProps.single_bed("kid_bed_blue", Color(0.36, 0.5, 0.82), Color(0.95, 0.85, 0.3))
	_props.kid_bed_pink = HomeProps.single_bed("kid_bed_pink", Color(0.93, 0.62, 0.72), Color(0.98, 0.95, 0.95))
	_props.wardrobe = HomeProps.wardrobe()
	_props.nightstand = HomeProps.nightstand()
	_props.kid_desk = HomeProps.kid_desk()
	_props.bookshelf = HomeProps.bookshelf()
	_props.aquarium = HomeProps.aquarium()
	_props.floor_lamp = HomeProps.floor_lamp()
	_props.speaker = HomeProps.speaker()
	_props.armchair = HomeProps.armchair()
	_props.toilet = HomeProps.toilet()
	_props.wastafel = HomeProps.wastafel()
	_props.bak_mandi = HomeProps.bak_mandi()
	_props.kitchen_extras = HomeProps.kitchen_extras()
	_props.lpg_tank = HomeProps.lpg_tank()
	_props.motorbike_black = HomeProps.motorbike("motorbike_black", Color(0.1, 0.1, 0.11))
	_props.motorbike_red = HomeProps.motorbike("motorbike_red", Color(0.72, 0.08, 0.07))
	_props.bird_cage = HomeProps.bird_cage()
	_props.terrace_set = HomeProps.terrace_set()
	_props.storage_shelf = HomeProps.storage_shelf()
	_props.trellis_garden = HomeProps.trellis_garden()
	_props.saung = HomeProps.saung()
	_props.street_lamp = HomeProps.street_lamp()
	_props.power_pole = HomeProps.power_pole()
	_props.garden_lamp = HomeProps.garden_lamp()
	var f := "res://scenes/environment/furniture/"
	for n in ["sofa", "coffee_table", "tv_set", "refrigerator", "stove_counter", "sink_counter", "kitchen_counter",
			"dining_table", "dining_chair", "water_dispenser", "shoe_rack", "potted_plant", "computer_desk", "fishing_gear"]:
		_props[n] = load(f + n + ".tscn")


# --- helpers ----------------------------------------------------------------------

static func _paths(items: Array) -> Array[NodePath]:
	var out: Array[NodePath] = []
	for i in items:
		out.append(NodePath(i))
	return out


static func _add(parent: Node, node: Node) -> Node:
	parent.add_child(node)
	_own(node)
	return node


static func _own(node: Node) -> void:
	node.owner = _root
	if node.scene_file_path != "":
		return
	for c in node.get_children():
		_own(c)


static func _group(parent: Node, name: String) -> Node3D:
	var n := Node3D.new()
	n.name = name
	_add(parent, n)
	return n


static func _mesh_node(parent: Node, name: String, kit: HomeMeshKit, shadows: bool = true, file: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = HomeProps.save_mesh(kit.commit(), file if file != "" else "home_" + name.to_snake_case())
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(parent, mi)
	return mi


static func _body(parent: Node, name: String) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = name
	_add(parent, b)
	return b


static func _collider(body: Node, a: Vector3, b: Vector3) -> void:
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	var shape := BoxShape3D.new()
	shape.size = hi - lo
	var cs := CollisionShape3D.new()
	cs.name = "Box%d" % body.get_child_count()
	cs.shape = shape
	cs.position = (lo + hi) * 0.5
	_add(body, cs)


static func _place(parent: Node, prop: String, name: String, pos: Vector3, yaw: float = 0.0) -> Node3D:
	var scene: PackedScene = _props[prop]
	var n := scene.instantiate() as Node3D
	n.name = name
	n.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), pos)
	_add(parent, n)
	return n


static func _marker(parent: Node, name: String, pos: Vector3, yaw: float = 0.0) -> Marker3D:
	var m := Marker3D.new()
	m.name = name
	m.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), pos)
	_add(parent, m)
	return m


static func _zone(area: Node, size: Vector3, y: float = 0.75) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.name = "Zone"
	cs.shape = shape
	cs.position = Vector3(0, y, 0)
	_add(area, cs)


static func _interaction(parent: Node, script_path: String, name: String, pos: Vector3, props: Dictionary,
		zone: Vector3 = Vector3(1.0, 1.5, 0.9)) -> Area3D:
	var a := Area3D.new()
	a.name = name
	a.set_script(load(script_path))
	a.position = pos
	for k in props:
		a.set(k, props[k])
	_add(parent, a)
	_zone(a, zone)
	return a


# --- ground -----------------------------------------------------------------------

## Pond hole in the ground.
const POND := Rect2(-7.0, -12.8, 11.2, 5.2)   # x, z, w, d
const LOT_MIN := Vector2(-14.0, -14.2)
const LOT_MAX := Vector2(11.4, 8.6)


static func _build_ground() -> void:
	var g := _body(_root, "Ground")
	var k := HomeMeshKit.new()
	var px0: float = POND.position.x
	var pz0: float = POND.position.y
	var px1: float = POND.end.x
	var pz1: float = POND.end.y
	var rects := [
		[Vector2(-40, pz1), Vector2(40, LOT_MAX.y)],      # south of the pond, includes the house
		[Vector2(-40, -40), Vector2(40, pz0)],           # north of the pond
		[Vector2(-40, pz0), Vector2(px0, pz1)],          # west of the pond
		[Vector2(px1, pz0), Vector2(40, pz1)],           # east of the pond
	]
	for r in rects:
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		k.box_mm(pal.grass, Vector3(a.x, -0.5, a.y), Vector3(b.x, 0, b.y))
		_collider(g, Vector3(a.x, -0.5, a.y), Vector3(b.x, 0, b.y))
	# Street ground beyond the fence (the street itself is laid on top).
	k.box_mm(pal.grass, Vector3(-40, -0.5, LOT_MAX.y), Vector3(40, -0.02, 40))
	_collider(g, Vector3(-40, -0.5, LOT_MAX.y), Vector3(40, 0, 40))
	# Pond basin: muddy floor, stone walls, a raised stone rim, the water.
	k.box_mm(pal.soil, Vector3(px0, -0.95, pz0), Vector3(px1, -0.85, pz1))
	var rim := Color(0.6, 0.58, 0.54)
	k.box_mm(pal.stone, Vector3(px0 - 0.3, -0.9, pz0 - 0.3), Vector3(px1 + 0.3, 0.1, pz0), rim)
	k.box_mm(pal.stone, Vector3(px0 - 0.3, -0.9, pz1), Vector3(px1 + 0.3, 0.1, pz1 + 0.3), rim)
	k.box_mm(pal.stone, Vector3(px0 - 0.3, -0.9, pz0), Vector3(px0, 0.1, pz1), rim)
	k.box_mm(pal.stone, Vector3(px1, -0.9, pz0), Vector3(px1 + 0.3, 0.1, pz1), rim)
	k.box_mm(pal.pond_water, Vector3(px0, -0.3, pz0), Vector3(px1, -0.22, pz1))
	var r := HomeProps._rng(41)
	# Natural boulders along the rim (not on the saung side).
	var t := 0.0
	while t < 1.0:
		var p := Vector3(lerpf(px0, px1, t), 0.05, pz0 - 0.15)
		k.sphere(pal.stone, p, Vector3(0.35, 0.16, 0.25) * r.randf_range(0.7, 1.3), rim.darkened(r.randf_range(0.0, 0.25)), 8, 5)
		p.z = pz1 + 0.15
		if p.x < 2.4:
			k.sphere(pal.stone, p, Vector3(0.35, 0.16, 0.25) * r.randf_range(0.7, 1.3), rim.darkened(r.randf_range(0.0, 0.25)), 8, 5)
		t += r.randf_range(0.05, 0.09)
	t = 0.0
	while t < 1.0:
		k.sphere(pal.stone, Vector3(px0 - 0.15, 0.05, lerpf(pz0, pz1, t)), Vector3(0.25, 0.16, 0.35) * r.randf_range(0.7, 1.3), rim.darkened(r.randf_range(0.0, 0.25)), 8, 5)
		t += r.randf_range(0.08, 0.13)
	# Lily pads with a few flowers.
	for i in 16:
		var lp := Vector3(r.randf_range(px0 + 0.4, px1 - 1.8), -0.215, r.randf_range(pz0 + 0.4, pz1 - 0.4))
		k.cyl(pal.foliage, 0.22, 0.22, 0.01, lp, Color(0.25, 0.48, 0.2), 10)
		if i % 4 == 0:
			k.sphere(pal.paint, lp + Vector3(0.05, 0.04, 0.0), Vector3(0.06, 0.04, 0.06), Color(0.98, 0.7, 0.8), 8, 4)
	_mesh_node(g, "GroundMesh", k, false)
	# Invisible barrier around the pond (the saung deck closes its east gap).
	var bar := 0.9
	_collider(g, Vector3(px0 - 0.3, 0, pz0 - 0.3), Vector3(px1 + 0.3, bar, pz0))
	_collider(g, Vector3(px0 - 0.3, 0, pz1), Vector3(px1 + 0.3, bar, pz1 + 0.3))
	_collider(g, Vector3(px0 - 0.3, 0, pz0), Vector3(px0, bar, pz1))
	_collider(g, Vector3(px1, 0, pz0), Vector3(px1 + 0.3, bar, -11.85))
	_collider(g, Vector3(px1, 0, -8.55), Vector3(px1 + 0.3, bar, pz1))
	# Koi under the water.
	var koi := HomeProps.fish_school_node("pond_koi", 7, Vector3(3.0, 0.06, 1.4), 6.0, 23)
	koi.position = Vector3(-1.6, -0.42, -10.2)
	koi.set("radius", Vector3(1.6, 0.03, 0.6))
	koi.set("period", 26.0)
	koi.set("turn_speed", 0.05)
	_add(g, koi)


# --- floors ---------------------------------------------------------------------------

static func _build_floors() -> void:
	var k := HomeMeshKit.new()
	var y := 0.02
	var f := func(mat: Material, x0: float, z0: float, x1: float, z1: float) -> void:
		k.box_mm(mat, Vector3(x0, 0.0, z0), Vector3(x1, y, z1))
	f.call(pal.floor_bedroom, -9.0, -6.0, -4.5, -1.5)
	f.call(pal.floor_bedroom, -4.5, -6.0, -0.5, -1.5)
	f.call(pal.floor_kitchen, -0.5, -6.0, 3.5, -1.5)
	f.call(pal.floor_bedroom, 3.5, -6.0, 6.0, -1.5)
	f.call(pal.floor_bath, -9.0, -1.5, -6.6, 1.2)
	f.call(pal.floor_living, -6.6, -1.5, 6.0, 3.0)
	f.call(pal.floor_living, -9.0, 1.2, -6.6, 3.0)
	f.call(pal.floor_terrace, -7.7, 3.0, 1.7, 5.15)
	# Terrace edge step (kerb) in stone.
	k.box_mm(pal.stone, Vector3(-7.7, 0.0, 5.15), Vector3(1.7, 0.025, 5.3), Color(0.7, 0.68, 0.64))
	# Carport and driveway concrete.
	k.box_mm(pal.stone, Vector3(6.0, 0.0, -3.0), Vector3(11.2, 0.018, 8.6), Color(0.7, 0.69, 0.66))
	# Path from the pedestrian gate to the terrace: paving slabs.
	var z := 5.35
	while z < 8.5:
		k.box_mm(pal.stone, Vector3(-3.05, 0.0, z), Vector3(-1.95, 0.025, z + 0.5), Color(0.74, 0.72, 0.68))
		z += 0.58
	# Stepping stones: garden strip and from the carport to the saung.
	var r := HomeProps._rng(9)
	z = 7.6
	while z > -6.8:
		k.cyl(pal.stone, 0.26, 0.26, 0.03, Vector3(-9.85 + r.randf_range(-0.08, 0.08), 0, z), Color(0.72, 0.7, 0.66), 10)
		z -= 0.75
	var p := Vector3(8.6, 0, -3.6)
	for i in 8:
		k.cyl(pal.stone, 0.26, 0.26, 0.03, p, Color(0.72, 0.7, 0.66), 10)
		p += Vector3(-0.2, 0, -0.65)
	# Rugs.
	k.box_mm(pal.fabric, Vector3(-4.35, 0.02, -0.55), Vector3(-1.65, 0.032, 1.25), Color(0.6, 0.32, 0.22))
	k.box_mm(pal.fabric, Vector3(-4.15, 0.021, -0.35), Vector3(-1.85, 0.034, 1.05), Color(0.78, 0.62, 0.42))
	k.box_mm(pal.fabric, Vector3(-4.0, 0.022, -0.2), Vector3(-2.0, 0.036, 0.9), Color(0.55, 0.3, 0.2))
	k.box_mm(pal.fabric, Vector3(-6.6, 0.02, -4.2), Vector3(-5.4, 0.032, -3.3), Color(0.75, 0.68, 0.55))
	k.cyl(pal.fabric, 0.75, 0.75, 0.014, Vector3(-2.5, 0.02, -3.0), Color(0.95, 0.68, 0.76), 20)
	k.box_mm(pal.fabric, Vector3(-2.95, 0.02, 3.2), Vector3(-2.05, 0.034, 3.75), Color(0.45, 0.32, 0.22))
	k.box_mm(pal.fabric, Vector3(-7.75, 0.02, -0.15), Vector3(-7.15, 0.03, 0.35), Color(0.35, 0.55, 0.8))
	# Toys in the kids' room.
	k.box(pal.gloss, Vector3(0.12, 0.12, 0.12), Vector3(-2.2, 0.08, -2.6), Color(0.95, 0.3, 0.3))
	k.box(pal.gloss, Vector3(0.12, 0.12, 0.12), Vector3(-2.05, 0.08, -2.45), Color(0.3, 0.6, 0.95))
	k.box(pal.gloss, Vector3(0.12, 0.12, 0.12), Vector3(-2.12, 0.2, -2.52), Color(0.95, 0.85, 0.2))
	k.sphere(pal.gloss, Vector3(-2.9, 0.11, -2.4), Vector3(0.1, 0.1, 0.1), Color(0.95, 0.5, 0.1), 10, 6)
	var floors := _mesh_node(_root, "Floors", k, false)
	floors.position = Vector3.ZERO


# --- walls ----------------------------------------------------------------------------
## Wall: axis 0 runs along X at z = line; axis 1 runs along Z at x = line.
## Openings: [kind, centre, width, bottom, top, swing]; kind "door",
## "window" or "opening"; swing = side the open door leaf stands on.

static func _walls_data() -> Array:
	return [
		{"name": "NorthWall", "axis": 0, "line": -6.0, "a": -9.1, "b": 6.1, "t": EXT_T, "ext": true, "ops": [
			["window", -2.5, 1.1, 0.95, 2.15], ["window", 2.1, 1.2, 1.15, 2.15], ["window", 4.75, 1.0, 1.35, 2.15]]},
		{"name": "WestWall", "axis": 1, "line": -9.0, "a": -5.9, "b": 2.9, "t": EXT_T, "ext": true, "ops": [
			["window", -3.6, 1.2, 0.9, 2.15], ["window", -0.15, 0.6, 1.5, 2.05], ["window", 2.1, 1.0, 0.9, 2.15]]},
		{"name": "SouthWall", "axis": 0, "line": 3.0, "a": -9.1, "b": 6.1, "t": EXT_T, "ext": true, "ops": [
			["window", -5.6, 1.4, 0.8, 2.15], ["door", -2.5, 0.95, 0.0, 2.15, -1], ["window", 0.0, 1.4, 0.8, 2.15],
			["window", 3.9, 1.6, 0.8, 2.15]]},
		{"name": "EastWall", "axis": 1, "line": 6.0, "a": -5.9, "b": 2.9, "t": EXT_T, "ext": true, "ops": [
			["window", -4.6, 1.0, 0.95, 2.15], ["door", 2.2, 0.85, 0.0, 2.1, -1]]},
		{"name": "MidWall", "axis": 0, "line": -1.5, "a": -8.9, "b": 5.9, "t": INT_T, "ops": [
			["door", -5.4, 0.85, 0.0, 2.1, -1], ["door", -1.1, 0.85, 0.0, 2.1, -1], ["opening", 1.65, 2.6, 0.0, 2.3],
			["door", 4.6, 0.85, 0.0, 2.1, -1]]},
		{"name": "MasterKidsWall", "axis": 1, "line": -4.5, "a": -5.9, "b": -1.56, "t": INT_T, "ops": []},
		{"name": "KidsKitchenWall", "axis": 1, "line": -0.5, "a": -5.9, "b": -1.56, "t": INT_T, "ops": []},
		{"name": "KitchenStudyWall", "axis": 1, "line": 3.5, "a": -5.9, "b": -1.56, "t": INT_T, "ops": []},
		{"name": "BathEastWall", "axis": 1, "line": -6.6, "a": -1.44, "b": 1.26, "t": INT_T, "ops": [
			["door", 0.1, 0.8, 0.0, 2.1, 1]]},
		{"name": "BathSouthWall", "axis": 0, "line": 1.2, "a": -8.9, "b": -6.54, "t": INT_T, "ops": []},
	]


## Paint / tile skins: [wall, side, a, b, y0, y1, material key, colour].
static func _skins_data() -> Array:
	return [
		["NorthWall", 1, -4.44, -0.56, 0.0, WALL_H, "plaster", KIDS_GREEN],
		["MasterKidsWall", 1, -5.9, -1.56, 0.0, WALL_H, "plaster", KIDS_GREEN],
		["KidsKitchenWall", -1, -5.9, -1.56, 0.0, WALL_H, "plaster", KIDS_GREEN],
		["MidWall", -1, -4.44, -0.56, 0.0, WALL_H, "plaster", KIDS_GREEN],
		["MidWall", 1, -8.9, -6.66, 0.0, 1.6, "bath_wall_tile", Color.WHITE],
		["WestWall", 1, -1.44, 1.14, 0.0, 1.6, "bath_wall_tile", Color.WHITE],
		["BathEastWall", -1, -1.44, 1.14, 0.0, 1.6, "bath_wall_tile", Color.WHITE],
		["BathSouthWall", -1, -8.9, -6.66, 0.0, 1.6, "bath_wall_tile", Color.WHITE],
		["NorthWall", 1, -0.4, 3.4, 0.9, 1.5, "bath_wall_tile", Color.WHITE],
		["NorthWall", -1, -9.1, 6.1, 0.0, 0.35, "stone", PLINTH],
		["WestWall", -1, -6.1, 3.1, 0.0, 0.35, "stone", PLINTH],
		["SouthWall", 1, -9.1, 6.1, 0.0, 0.35, "stone", PLINTH],
		["EastWall", 1, -6.1, 3.1, 0.0, 0.35, "stone", PLINTH],
	]


static func _segments(a: float, b: float, ops: Array) -> Array:
	## [[s0, s1, op or null], ...] along the wall.
	var sorted := ops.duplicate()
	sorted.sort_custom(func(x, y): return x[1] < y[1])
	var out := []
	var cursor := a
	for op in sorted:
		var o0: float = op[1] - op[2] * 0.5
		var o1: float = op[1] + op[2] * 0.5
		if o1 <= a or o0 >= b:
			continue
		o0 = maxf(o0, a)
		o1 = minf(o1, b)
		if o0 > cursor + 0.001:
			out.append([cursor, o0, null])
		out.append([o0, o1, op])
		cursor = o1
	if cursor < b - 0.001:
		out.append([cursor, b, null])
	return out


## Box between along-range [s0,s1], height [y0,y1], normal-range [n0,n1].
static func _wbox(k: HomeMeshKit, mat: Material, axis: int, s0: float, s1: float, y0: float, y1: float,
		n0: float, n1: float, color: Color) -> void:
	if y1 - y0 < 0.001 or s1 - s0 < 0.001:
		return
	if axis == 0:
		k.box_mm(mat, Vector3(s0, y0, n0), Vector3(s1, y1, n1), color)
	else:
		k.box_mm(mat, Vector3(n0, y0, s0), Vector3(n1, y1, s1), color)


## The solid parts of a wall layer (skips doors / openings, keeps the parts
## below and above windows).
static func _layer(k: HomeMeshKit, mat: Material, w: Dictionary, a: float, b: float, y0: float, y1: float,
		n0: float, n1: float, color: Color) -> void:
	for seg in _segments(a, b, w.ops):
		var op = seg[2]
		if op == null:
			_wbox(k, mat, w.axis, seg[0], seg[1], y0, y1, n0, n1, color)
		else:
			_wbox(k, mat, w.axis, seg[0], seg[1], y0, minf(y1, op[3]), n0, n1, color)
			_wbox(k, mat, w.axis, seg[0], seg[1], maxf(y0, op[4]), y1, n0, n1, color)


static func _build_walls() -> void:
	var walls := _group(_root, "Walls")
	var body := _body(walls, "WallCollision")
	var skins := _skins_data()
	for w in _walls_data():
		var t: float = w.t
		var n0: float = w.line - t * 0.5
		var n1: float = w.line + t * 0.5
		var color: Color = PLASTER_EXT if w.get("ext", false) else PLASTER_INT
		var full := HomeMeshKit.new()
		var low := HomeMeshKit.new()
		_layer(full, pal.plaster, w, w.a, w.b, 0.0, WALL_H, n0, n1, color)
		_layer(_shadow_kit, pal.plaster, w, w.a, w.b, 0.0, WALL_H, n0, n1, color)
		_wbox(full, pal.plaster, w.axis, w.a - 0.01, w.b + 0.01, WALL_H, WALL_H + 0.035, n0 - 0.01, n1 + 0.01, CAP)
		_layer(low, pal.plaster, w, w.a, w.b, 0.0, LOW_H, n0, n1, color)
		_layer(low, pal.plaster, w, w.a - 0.01, w.b + 0.01, LOW_H, LOW_H + 0.035, n0 - 0.01, n1 + 0.01, CAP)
		for s in skins:
			if s[0] != w.name:
				continue
			var side: int = s[1]
			var face: float = w.line + side * t * 0.5
			var s_n0: float = face if side > 0 else face - 0.012
			var s_n1: float = face + 0.012 if side > 0 else face
			var mat: Material = pal.get(s[6])
			_layer(full, mat, w, s[2], s[3], s[4], s[5], s_n0, s_n1, s[7])
			_layer(low, mat, w, s[2], s[3], s[4], minf(s[5], LOW_H), s_n0, s_n1, s[7])
		for op in w.ops:
			match op[0]:
				"window":
					_window(full, w, op)
				"door":
					_door(full, w, op)
		_wall_decor(full, w)
		var cw := Node3D.new()
		cw.name = w.name
		cw.set_script(load("res://scripts/world/cutaway_wall.gd"))
		cw.set("axis", w.axis)
		cw.set("line", w.line)
		cw.set("span_min", w.a)
		cw.set("span_max", w.b)
		cw.set("height", WALL_H)
		cw.set("low_height", LOW_H)
		_add(walls, cw)
		var wf: String = "home_wall_" + String(w.name).to_snake_case()
		_mesh_node(cw, "Full", full, false, wf + "_full")
		_mesh_node(cw, "Low", low, false, wf + "_low")
		# Collision: everything but doors and openings, full height.
		var run_start := -1.0e9
		var segs := _segments(w.a, w.b, w.ops)
		segs.append([w.b, w.b, ["door", 0, 0, 0, 0]])
		for seg in segs:
			var op = seg[2]
			var blocking: bool = op == null or op[0] == "window"
			if blocking and run_start < -1.0e8:
				run_start = seg[0]
			elif not blocking and run_start > -1.0e8:
				if w.axis == 0:
					_collider(body, Vector3(run_start, 0, n0), Vector3(seg[0], WALL_H, n1))
				else:
					_collider(body, Vector3(n0, 0, run_start), Vector3(n1, WALL_H, seg[0]))
				run_start = -1.0e9
	# The east boundary wall of the lot also cuts away (it stands close in
	# front of the carport).
	var east := {"name": "EastBoundary", "axis": 1, "line": LOT_MAX.x, "a": LOT_MIN.y, "b": LOT_MAX.y, "t": 0.2, "ops": []}
	var fk := HomeMeshKit.new()
	var lk := HomeMeshKit.new()
	_boundary_wall(fk, east, 1.9)
	_boundary_wall(_shadow_kit, east, 1.9)
	_boundary_wall(lk, east, LOW_H)
	var ew := Node3D.new()
	ew.name = "EastBoundary"
	ew.set_script(load("res://scripts/world/cutaway_wall.gd"))
	ew.set("axis", 1)
	ew.set("line", LOT_MAX.x)
	ew.set("span_min", LOT_MIN.y)
	ew.set("span_max", LOT_MAX.y)
	ew.set("height", 1.9)
	ew.set("low_height", LOW_H)
	_add(walls, ew)
	_mesh_node(ew, "Full", fk, false, "home_wall_east_boundary_full")
	_mesh_node(ew, "Low", lk, false, "home_wall_east_boundary_low")
	_collider(body, Vector3(LOT_MAX.x - 0.1, 0, LOT_MIN.y), Vector3(LOT_MAX.x + 0.1, 1.9, LOT_MAX.y))


static func _boundary_wall(k: HomeMeshKit, w: Dictionary, h: float) -> void:
	var n0: float = w.line - 0.1
	var n1: float = w.line + 0.1
	_wbox(k, pal.plaster, w.axis, w.a, w.b, 0.0, h, n0, n1, Color(0.85, 0.82, 0.76))
	_wbox(k, pal.plaster, w.axis, w.a, w.b, h, h + 0.05, n0 - 0.03, n1 + 0.03, CAP)
	var s: float = w.a
	while s < w.b:
		_wbox(k, pal.plaster, w.axis, s, s + 0.3, 0.0, h + 0.08, n0 - 0.05, n1 + 0.05, Color(0.8, 0.77, 0.7))
		s += 3.0


## A point on a wall face: `along` the wall, at height y, `out` metres off
## the face on `side` (+1 = +z / +x side). side 0 = the wall's centre line.
static func _wp(w: Dictionary, side: int, along: float, y: float, out: float) -> Vector3:
	var n: float = w.line + side * (w.t * 0.5 + out)
	return Vector3(along, y, n) if w.axis == 0 else Vector3(n, y, along)


## Box on a wall: width along the wall, height, depth off the wall (from
## out .. out + depth on `side`; side 0 = centred in the wall).
static func _decor(k: HomeMeshKit, mat: Material, w: Dictionary, side: int, along: float, y: float,
		width: float, height: float, depth: float, out: float, color: Color) -> void:
	var c: Vector3
	if side == 0:
		c = _wp(w, 0, along, y, 0.0)
		c += (Vector3(0, 0, 1) if w.axis == 0 else Vector3(1, 0, 0)) * out
	else:
		c = _wp(w, side, along, y, out + depth * 0.5)
	var size := Vector3(width, height, depth) if w.axis == 0 else Vector3(depth, height, width)
	k.box(mat, size, c, color)


static func _window(k: HomeMeshKit, w: Dictionary, op: Array) -> void:
	var c: float = op[1]
	var width: float = op[2]
	var y0: float = op[3]
	var y1: float = op[4]
	var d: float = w.t + 0.03
	var fw := 0.06
	var mid: float = (y0 + y1) * 0.5
	_decor(k, pal.wood, w, 0, c - width * 0.5 + fw * 0.5, mid, fw, y1 - y0, d, 0.0, FRAME)
	_decor(k, pal.wood, w, 0, c + width * 0.5 - fw * 0.5, mid, fw, y1 - y0, d, 0.0, FRAME)
	_decor(k, pal.wood, w, 0, c, y0 + fw * 0.5, width, fw, d, 0.0, FRAME)
	_decor(k, pal.wood, w, 0, c, y1 - fw * 0.5, width, fw, d, 0.0, FRAME)
	var transom: float = y0 + (y1 - y0) * 0.74
	_decor(k, pal.wood, w, 0, c, transom, width, 0.045, d * 0.7, 0.0, FRAME)
	if width > 0.8:
		_decor(k, pal.wood, w, 0, c, (y0 + transom) * 0.5, 0.045, transom - y0, d * 0.7, 0.0, FRAME)
	# Transom vents (roster-like slats) and the glass.
	var slats := 3
	for i in slats:
		var sy: float = transom + (y1 - transom) * (i + 0.5) / slats
		_decor(k, pal.wood, w, 0, c, sy, width - 0.1, 0.02, 0.03, 0.0, FRAME.lightened(0.15))
	_decor(k, pal.glass, w, 0, c, (y0 + transom) * 0.5, width - 0.1, transom - y0 - 0.06, 0.012, 0.0, Color.WHITE)
	# Sills on both faces.
	for side in [-1, 1]:
		_decor(k, pal.plaster, w, side, c, y0 - 0.02, width + 0.12, 0.04, 0.06, 0.0, Color(0.88, 0.86, 0.8))


static func _door(k: HomeMeshKit, w: Dictionary, op: Array) -> void:
	var c: float = op[1]
	var width: float = op[2]
	var top: float = op[4]
	var swing: int = op[5] if op.size() > 5 else 1
	var d: float = w.t + 0.03
	var fw := 0.06
	_decor(k, pal.wood, w, 0, c - width * 0.5 + fw * 0.5, top * 0.5, fw, top, d, 0.0, FRAME)
	_decor(k, pal.wood, w, 0, c + width * 0.5 - fw * 0.5, top * 0.5, fw, top, d, 0.0, FRAME)
	_decor(k, pal.wood, w, 0, c, top - fw * 0.5, width, fw, d, 0.0, FRAME)
	# The leaf stands open at 90 degrees against the hinge side.
	var leaf_w: float = width - 2.0 * fw
	var hinge: float = c - width * 0.5 + fw + 0.02
	var leaf_color := Color(0.5, 0.31, 0.17) if w.get("ext", false) else Color(0.62, 0.42, 0.25)
	_decor(k, pal.wood, w, swing, hinge, (top - fw) * 0.5, 0.04, top - fw - 0.02, leaf_w, 0.0, leaf_color)
	for py in [0.55, 1.45]:
		_decor(k, pal.wood, w, swing, hinge + 0.025, py, 0.012, 0.6, leaf_w - 0.16, 0.08, leaf_color.darkened(0.12))
		_decor(k, pal.wood, w, swing, hinge - 0.025, py, 0.012, 0.6, leaf_w - 0.16, 0.08, leaf_color.darkened(0.12))
	_decor(k, pal.metal, w, swing, hinge + 0.04, 1.0, 0.03, 0.03, 0.12, leaf_w - 0.14, Color(0.8, 0.75, 0.55))


static func _frame(k: HomeMeshKit, w: Dictionary, side: int, along: float, y: float, fw: float, fh: float, picture: Color) -> void:
	# 13 mm off the face, clear of paint / tile skins.
	_decor(k, pal.wood, w, side, along, y, fw, fh, 0.03, 0.013, Color(0.3, 0.2, 0.12))
	_decor(k, pal.paint, w, side, along, y, fw - 0.08, fh - 0.08, 0.01, 0.043, picture)


static func _wall_decor(k: HomeMeshKit, w: Dictionary) -> void:
	match w.name:
		"MidWall":
			# Living room (south face): painting above the TV, AC unit.
			_frame(k, w, 1, -3.0, 1.9, 1.0, 0.62, Color(0.45, 0.6, 0.7))
			_decor(k, pal.paint, w, 1, -3.15, 1.86, 0.5, 0.22, 0.012, 0.03, Color(0.35, 0.5, 0.3))
			_decor(k, pal.paint, w, 1, -2.75, 1.98, 0.3, 0.12, 0.012, 0.03, Color(0.95, 0.85, 0.6))
			_decor(k, pal.gloss, w, 1, -4.6, 2.42, 0.82, 0.28, 0.2, 0.0, Color(0.95, 0.95, 0.93))
			_decor(k, pal.paint, w, 1, -4.6, 2.32, 0.7, 0.03, 0.01, 0.2, Color(0.7, 0.72, 0.72))
			# Bathroom mirror over the sink.
			_decor(k, pal.wood, w, 1, -7.4, 1.5, 0.52, 0.66, 0.02, 0.012, Color(0.85, 0.85, 0.82))
			_decor(k, pal.metal, w, 1, -7.4, 1.5, 0.46, 0.6, 0.01, 0.032, Color(0.85, 0.9, 0.95))
			# Master bedroom side: a calendar; kids' side: a poster.
			_decor(k, pal.paint, w, -1, -7.0, 1.6, 0.32, 0.46, 0.01, 0.002, Color(0.95, 0.95, 0.92))
			_decor(k, pal.paint, w, -1, -7.0, 1.72, 0.28, 0.16, 0.01, 0.008, Color(0.85, 0.2, 0.2))
			_frame(k, w, -1, -3.2, 1.6, 0.42, 0.56, Color(0.4, 0.7, 0.9))
			# Study: a certificate.
			_frame(k, w, -1, 5.3, 1.7, 0.36, 0.28, Color(0.95, 0.92, 0.82))
		"NorthWall":
			# Master: family photo above the bed.
			_frame(k, w, 1, -7.2, 1.82, 0.8, 0.55, Color(0.62, 0.55, 0.45))
			_decor(k, pal.paint, w, 1, -7.4, 1.78, 0.18, 0.3, 0.01, 0.04, Color(0.25, 0.3, 0.45))
			_decor(k, pal.paint, w, 1, -7.0, 1.76, 0.16, 0.26, 0.01, 0.04, Color(0.8, 0.45, 0.45))
			# Kids: posters.
			_frame(k, w, 1, -3.75, 1.65, 0.4, 0.5, Color(0.95, 0.75, 0.3))
			_frame(k, w, 1, -1.25, 1.65, 0.4, 0.5, Color(0.6, 0.45, 0.85))
			_frame(k, w, 1, -3.3, 1.95, 0.3, 0.3, Color(0.4, 0.8, 0.5))
			# Kitchen: wall cabinets, cooker hood, a plate rack.
			for seg in [[-0.42, 0.3], [2.75, 3.42]]:
				var cx: float = (seg[0] + seg[1]) * 0.5
				var cw: float = seg[1] - seg[0]
				_decor(k, pal.wood, w, 1, cx, 1.95, cw, 0.62, 0.34, 0.0, Color(0.6, 0.4, 0.24))
				_decor(k, pal.wood, w, 1, cx, 1.95, cw - 0.06, 0.56, 0.01, 0.34, Color(0.68, 0.47, 0.29))
			_decor(k, pal.metal, w, 1, 0.95, 1.85, 0.7, 0.12, 0.45, 0.0, Color(0.72, 0.74, 0.76))
			_decor(k, pal.metal, w, 1, 0.95, 2.3, 0.22, 0.8, 0.2, 0.0, Color(0.72, 0.74, 0.76))
			_decor(k, pal.wood, w, 1, 1.4, 1.6, 0.05, 0.02, 0.25, 0.0, Color(0.6, 0.4, 0.24))
			# Wall clock in the kitchen.
			_decor(k, pal.gloss, w, 1, 3.1, 2.45, 0.3, 0.3, 0.03, 0.0, Color(0.15, 0.15, 0.15))
			_decor(k, pal.gloss, w, 1, 3.1, 2.45, 0.26, 0.26, 0.01, 0.03, Color(0.97, 0.97, 0.95))
		"EastWall":
			# Dining side: clock and a framed calligraphy.
			_decor(k, pal.gloss, w, -1, 0.4, 2.15, 0.36, 0.36, 0.03, 0.0, Color(0.35, 0.22, 0.12))
			_decor(k, pal.gloss, w, -1, 0.4, 2.15, 0.3, 0.3, 0.01, 0.03, Color(0.97, 0.96, 0.92))
			_frame(k, w, -1, -0.6, 1.7, 0.7, 0.4, Color(0.2, 0.35, 0.25))
			# Outside (carport side): electricity meter and a wall lamp.
			_decor(k, pal.gloss, w, 1, -0.6, 1.6, 0.3, 0.42, 0.14, 0.0, Color(0.85, 0.85, 0.82))
			_decor(k, pal.glow, w, 1, 1.6, 2.2, 0.12, 0.18, 0.1, 0.0, HomeProps.WARM_LIGHT)
		"SouthWall":
			# Outside: wall lamp by the door, house number, window awning.
			_decor(k, pal.metal, w, 1, -1.85, 2.15, 0.14, 0.24, 0.1, 0.0, Color(0.15, 0.15, 0.15))
			_decor(k, pal.glow, w, 1, -1.85, 2.12, 0.1, 0.16, 0.02, 0.1, HomeProps.WARM_LIGHT)
			_decor(k, pal.paint, w, 1, -3.3, 1.75, 0.3, 0.2, 0.015, 0.0, Color(0.15, 0.25, 0.45))
			_decor(k, pal.paint, w, 1, -3.3, 1.75, 0.2, 0.1, 0.01, 0.015, Color(0.95, 0.95, 0.9))
			_awning(k, w, 3.9, 2.0)
			# Inside (living room): a framed verse between the windows.
			_frame(k, w, -1, -4.1, 1.75, 0.6, 0.4, Color(0.2, 0.4, 0.3))
		"WestWall":
			_frame(k, w, 1, -2.4, 1.6, 0.5, 0.4, Color(0.75, 0.6, 0.45))
		"KitchenStudyWall":
			_decor(k, pal.wood, w, 1, -3.5, 1.4, 0.9, 0.03, 0.25, 0.0, Color(0.45, 0.3, 0.18))
			var r := HomeProps._rng(31)
			var x := -3.9
			while x < -3.15:
				var bh: float = r.randf_range(0.18, 0.26)
				_decor(k, pal.paint, w, 1, x, 1.415 + bh * 0.5, 0.04, bh, 0.2, 0.02, Color.from_hsv(r.randf(), 0.5, 0.7))
				x += 0.05


static func _awning(k: HomeMeshKit, w: Dictionary, along: float, width: float) -> void:
	## Small clay-tile canopy over an outside window (south wall, +z side).
	var y := 2.45
	var depth := 0.65
	k.push(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(22.0)), _wp(w, 1, along, y, depth * 0.5)))
	k.box(pal.roof_tile, Vector3(width, 0.04, depth + 0.05), Vector3.ZERO, ROOF_RED)
	var i := 0.0
	while i < width:
		k.box(pal.roof_tile, Vector3(0.12, 0.05, depth + 0.07), Vector3(-width * 0.5 + i + 0.1, 0.03, 0), ROOF_RED.darkened(0.12))
		i += 0.25
	k.pop()
	_decor(k, pal.wood, w, 1, along, y - 0.27, width, 0.05, 0.04, depth * 0.92, FRAME)


# --- roofs ------------------------------------------------------------------------

static func _build_roofs() -> void:
	var roofs := _group(_root, "Roofs")
	# Terrace awning: clay tiles on a timber frame, sloping to the street.
	var k := HomeMeshKit.new()
	var x0 := -7.75
	var x1 := 1.75
	var z0 := 3.1
	var z1 := 5.45
	var y_hi := 2.86
	var y_lo := 2.48
	var slope: float = atan2(y_hi - y_lo, z1 - z0)
	k.push(Transform3D(Basis(Vector3.RIGHT, slope), Vector3((x0 + x1) * 0.5, (y_hi + y_lo) * 0.5, (z0 + z1) * 0.5)))
	var len_z: float = Vector2(z1 - z0, y_hi - y_lo).length()
	k.box(pal.roof_tile, Vector3(x1 - x0, 0.04, len_z), Vector3.ZERO, ROOF_RED)
	var x := 0.0
	while x < x1 - x0:
		k.box(pal.roof_tile, Vector3(0.14, 0.05, len_z + 0.04), Vector3(x0 - (x0 + x1) * 0.5 + x + 0.09, 0.035, 0), ROOF_RED.darkened(0.1))
		x += 0.26
	var row := 0.0
	while row < len_z:
		k.box(pal.roof_tile, Vector3(x1 - x0, 0.03, 0.03), Vector3(0, 0.065, -len_z * 0.5 + row), ROOF_RED.darkened(0.2))
		row += 0.32
	k.pop()
	k.box_mm(pal.wood, Vector3(x0, y_lo - 0.18, z1 - 0.05), Vector3(x1, y_lo, z1 + 0.02), FRAME)
	k.box_mm(pal.wood, Vector3(x0, y_hi - 0.12, z0 - 0.02), Vector3(x1, y_hi, z0 + 0.08), FRAME)
	_mesh_node(roofs, "TerraceAwning", k)
	# Carport: corrugated zinc on a steel frame.
	var c := HomeMeshKit.new()
	var cx0 := 6.1
	var cx1 := 11.25
	var cz0 := -3.0
	var cz1 := 4.9
	var cy_hi := 2.9
	var cy_lo := 2.62
	var cs: float = atan2(cy_hi - cy_lo, cx1 - cx0)
	c.push(Transform3D(Basis(Vector3.FORWARD, cs), Vector3((cx0 + cx1) * 0.5, (cy_hi + cy_lo) * 0.5, (cz0 + cz1) * 0.5)))
	var len_x: float = Vector2(cx1 - cx0, cy_hi - cy_lo).length()
	var zinc := Color(0.62, 0.64, 0.66)
	c.box(pal.metal, Vector3(len_x, 0.015, cz1 - cz0), Vector3.ZERO, zinc)
	var z := 0.0
	while z < cz1 - cz0:
		c.box(pal.metal, Vector3(len_x, 0.035, 0.03), Vector3(0, 0.02, cz0 - (cz0 + cz1) * 0.5 + z), zinc.lightened(0.12))
		z += 0.12
	c.pop()
	for zz in [cz0, 0.95, cz1]:
		c.box_mm(pal.metal, Vector3(cx0, cy_lo - 0.12, zz - 0.04), Vector3(cx1, cy_lo - 0.02, zz + 0.04), Color(0.25, 0.25, 0.27))
	c.box_mm(pal.metal, Vector3(cx1 - 0.08, cy_lo - 0.18, cz0), Vector3(cx1, cy_lo - 0.02, cz1), Color(0.25, 0.25, 0.27))
	_mesh_node(roofs, "CarportRoof", c)
	# Posts (always visible, with collision).
	var posts := HomeMeshKit.new()
	var pb := _body(roofs, "RoofPosts")
	for px in [-7.55, -3.45, 1.55]:
		posts.box(pal.wood, Vector3(0.12, 2.55, 0.12), Vector3(px, 1.275, 5.3), FRAME)
		posts.box(pal.stone, Vector3(0.22, 0.2, 0.22), Vector3(px, 0.1, 5.3), Color(0.75, 0.73, 0.7))
		_collider(pb, Vector3(px - 0.11, 0, 5.19), Vector3(px + 0.11, 2.5, 5.41))
	for pz in [cz0 + 0.1, 0.95, cz1 - 0.1]:
		posts.box(pal.metal, Vector3(0.1, cy_lo, 0.1), Vector3(cx1 - 0.05, cy_lo * 0.5, pz), Color(0.25, 0.25, 0.27))
		_collider(pb, Vector3(cx1 - 0.12, 0, pz - 0.07), Vector3(cx1 + 0.02, 2.5, pz + 0.07))
	_mesh_node(pb, "PostsMesh", posts)


# --- yard: fences, boundary, clothesline -------------------------------------------------

static func _build_yard() -> void:
	var yard := _group(_root, "Yard")
	var body := _body(yard, "YardCollision")
	var k := HomeMeshKit.new()
	var fz := LOT_MAX.y
	var x0: float = LOT_MIN.x
	var x1: float = LOT_MAX.x
	var iron := HomeProps.IRON
	var base := Color(0.9, 0.87, 0.8)
	var gates := [[-3.2, -1.8], [6.25, 10.95]]
	# Plastered base wall, pillars with caps, iron railings; gates are taller.
	k.box_mm(pal.plaster, Vector3(x0, 0, fz - 0.13), Vector3(x1, 0.45, fz + 0.13), base)
	k.box_mm(pal.plaster, Vector3(x0, 0.45, fz - 0.15), Vector3(x1, 0.5, fz + 0.15), CAP)
	var pillars: Array[float] = [x0 + 0.18]
	var px: float = x0 + 0.18
	while px < x1 - 2.0:
		px += 2.6
		pillars.append(px)
	for extra in [-3.38, -1.62, 6.07, 11.2]:
		pillars.append(extra)
	for p in pillars:
		k.box(pal.plaster, Vector3(0.36, 1.7, 0.36), Vector3(p, 0.85, fz), Color(0.95, 0.94, 0.9))
		k.box(pal.plaster, Vector3(0.44, 0.08, 0.44), Vector3(p, 1.74, fz), CAP)
		k.box(pal.plaster, Vector3(0.28, 0.06, 0.28), Vector3(p, 1.81, fz), Color(0.95, 0.94, 0.9))
	k.box_mm(pal.metal, Vector3(x0, 0.52, fz - 0.02), Vector3(x1, 0.56, fz + 0.02), iron)
	k.box_mm(pal.metal, Vector3(x0, 1.42, fz - 0.02), Vector3(x1, 1.46, fz + 0.02), iron)
	var bx: float = x0
	while bx < x1:
		var in_gate := false
		for g in gates:
			if bx > g[0] and bx < g[1]:
				in_gate = true
		if not in_gate:
			k.box(pal.metal, Vector3(0.022, 0.96, 0.022), Vector3(bx, 0.98, fz), iron)
		bx += 0.12
	for g in gates:
		var gx0: float = g[0]
		var gx1: float = g[1]
		k.box_mm(pal.metal, Vector3(gx0, 0.05, fz - 0.03), Vector3(gx1, 0.1, fz + 0.03), iron)
		k.box_mm(pal.metal, Vector3(gx0, 1.6, fz - 0.03), Vector3(gx1, 1.66, fz + 0.03), iron)
		k.box_mm(pal.metal, Vector3(gx0, 0.1, fz - 0.015), Vector3(gx1, 0.55, fz + 0.015), Color(0.16, 0.16, 0.17))
		var gb: float = gx0 + 0.06
		while gb < gx1:
			k.box(pal.metal, Vector3(0.03, 1.1, 0.03), Vector3(gb, 1.1, fz), iron)
			gb += 0.1
		for xx in [gx0 + 0.03, gx1 - 0.03]:
			k.box(pal.metal, Vector3(0.05, 1.62, 0.05), Vector3(xx, 0.84, fz), iron)
	# Sliding-gate rail and a small letterbox.
	k.box_mm(pal.metal, Vector3(2.0, 0.0, fz + 0.15), Vector3(11.0, 0.03, fz + 0.2), Color(0.4, 0.4, 0.4))
	k.box(pal.gloss, Vector3(0.3, 0.25, 0.15), Vector3(-3.38, 1.35, fz + 0.26), Color(0.85, 0.2, 0.15))
	_collider(body, Vector3(x0, 0, fz - 0.15), Vector3(x1, 1.8, fz + 0.15))
	# West boundary wall (neighbour), back bamboo fence.
	var west := {"axis": 1, "line": x0, "a": LOT_MIN.y, "b": fz}
	_boundary_wall(k, west, 1.9)
	_collider(body, Vector3(x0 - 0.1, 0, LOT_MIN.y), Vector3(x0 + 0.1, 1.9, fz))
	var bz: float = LOT_MIN.y
	var r := HomeProps._rng(13)
	var bbx: float = x0
	while bbx < x1:
		var h: float = r.randf_range(1.85, 2.1)
		k.cyl(pal.wood, 0.045, 0.04, h, Vector3(bbx, 0, bz), HomeProps.BAMBOO.darkened(r.randf_range(0.0, 0.2)), 6)
		bbx += 0.095
	for yy in [0.5, 1.45]:
		k.box_mm(pal.wood, Vector3(x0, yy, bz + 0.04), Vector3(x1, yy + 0.05, bz + 0.09), HomeProps.BAMBOO.darkened(0.25))
	_collider(body, Vector3(x0, 0, bz - 0.1), Vector3(x1, 2.0, bz + 0.1))
	# Clothesline (jemuran) in the backyard with laundry.
	var c0 := Vector3(7.0, 0, -5.3)
	var c1 := Vector3(10.8, 0, -5.3)
	for cp in [c0, c1]:
		k.cyl(pal.metal, 0.03, 0.03, 1.9, cp, Color(0.6, 0.6, 0.62), 8)
		k.box(pal.metal, Vector3(0.04, 0.04, 0.6), cp + Vector3(0, 1.88, 0), Color(0.6, 0.6, 0.62))
		_collider(body, cp + Vector3(-0.05, 0, -0.05), cp + Vector3(0.05, 1.9, 0.05))
	for dz in [-0.25, 0.25]:
		k.rod(pal.paint, c0 + Vector3(0, 1.88, dz), c1 + Vector3(0, 1.88, dz), 0.005, Color(0.9, 0.9, 0.9), 4)
	var laundry := [Color(0.9, 0.3, 0.3), Color(0.95, 0.95, 0.92), Color(0.3, 0.5, 0.85), Color(0.95, 0.8, 0.3), Color(0.4, 0.7, 0.45), Color(0.95, 0.6, 0.7)]
	for i in 6:
		var lx: float = 7.4 + i * 0.55
		var lz: float = -5.55 if i % 2 == 0 else -5.05
		var lh: float = 0.5 if i % 3 != 1 else 0.75
		k.box(pal.fabric, Vector3(0.42, lh, 0.01), Vector3(lx, 1.86 - lh * 0.5, lz), laundry[i])
	# Garden edging: a low brick border along the west strip.
	k.box_mm(pal.stone, Vector3(-12.45, 0, -6.3), Vector3(-12.35, 0.12, 7.9), Color(0.62, 0.38, 0.28))
	_mesh_node(yard, "YardMesh", k)


# --- street and neighbours ----------------------------------------------------------------

static func _build_street_and_neighbours() -> void:
	var town := _group(_root, "Neighbourhood")
	var k := HomeMeshKit.new()
	var fz := LOT_MAX.y
	# Gutter, sidewalk with kerb, asphalt road with lines, far sidewalk.
	k.box_mm(pal.stone, Vector3(-40, -0.25, fz + 0.15), Vector3(40, 0.0, fz + 0.55), Color(0.5, 0.5, 0.48))
	k.box_mm(pal.stone, Vector3(-40, -0.24, fz + 0.2), Vector3(40, -0.2, fz + 0.5), Color(0.25, 0.28, 0.25))
	k.box_mm(pal.sidewalk, Vector3(-40, 0.0, fz + 0.55), Vector3(40, 0.1, 10.8))
	k.box_mm(pal.stone, Vector3(-40, 0.0, 10.8), Vector3(40, 0.14, 10.95), Color(0.75, 0.74, 0.7))
	k.box_mm(pal.asphalt, Vector3(-40, -0.02, 10.95), Vector3(40, 0.01, 17.3))
	var x := -40.0
	while x < 40.0:
		k.box_mm(pal.paint, Vector3(x, 0.01, 14.07), Vector3(x + 1.6, 0.016, 14.18), Color(0.92, 0.92, 0.88))
		x += 3.4
	for lz in [11.15, 17.05]:
		k.box_mm(pal.paint, Vector3(-40, 0.01, lz), Vector3(40, 0.015, lz + 0.08), Color(0.92, 0.92, 0.88))
	k.box_mm(pal.stone, Vector3(-40, 0.0, 17.3), Vector3(40, 0.14, 17.45), Color(0.75, 0.74, 0.7))
	k.box_mm(pal.sidewalk, Vector3(-40, 0.0, 17.45), Vector3(40, 0.1, 19.4))
	# Drain grates in the gutter.
	for gx in [-6.0, 1.5, 9.0]:
		k.box_mm(pal.metal, Vector3(gx, 0.0, fz + 0.18), Vector3(gx + 0.6, 0.012, fz + 0.52), Color(0.2, 0.2, 0.2))
	# Power lines along the street.
	for wz in [18.0, 18.3, 18.6]:
		var pts := [Vector3(-40, 7.9, wz), Vector3(-18, 7.95, wz), Vector3(3, 7.95, wz), Vector3(24, 7.95, wz), Vector3(40, 7.9, wz)]
		for i in pts.size() - 1:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var m: Vector3 = (a + b) * 0.5 - Vector3(0, 0.45, 0)
			k.beam(pal.paint, a, m, 0.012, Color(0.08, 0.08, 0.08))
			k.beam(pal.paint, m, b, 0.012, Color(0.08, 0.08, 0.08))
	# Neighbour houses: left, right, across the street, behind.
	_house_block(k, -27.0, -9.0, -16.0, 4.0, Color(0.93, 0.86, 0.7), ROOF_RED, 1)
	_house_block(k, 12.8, -8.0, 24.0, 5.0, Color(0.86, 0.9, 0.86), Color(0.55, 0.27, 0.2), -1)
	_house_block(k, -21.0, 21.5, -7.0, 31.0, Color(0.95, 0.92, 0.84), Color(0.6, 0.32, 0.22), 2)
	_house_block(k, -4.0, 21.0, 9.5, 30.0, Color(0.88, 0.84, 0.78), ROOF_RED, 2)
	_house_block(k, 12.5, 21.5, 26.0, 31.0, Color(0.92, 0.88, 0.75), Color(0.5, 0.3, 0.22), 2)
	_house_block(k, -12.0, -27.0, 2.0, -17.5, Color(0.9, 0.88, 0.82), Color(0.58, 0.3, 0.22), 0)
	_house_block(k, 5.0, -27.0, 18.0, -18.0, Color(0.93, 0.9, 0.8), ROOF_RED, 0)
	# Neighbours' fences on our side of the street, and across.
	for seg in [[-40.0, LOT_MIN.x], [LOT_MAX.x, 40.0]]:
		k.box_mm(pal.plaster, Vector3(seg[0], 0, fz - 0.12), Vector3(seg[1], 1.2, fz + 0.12), Color(0.88, 0.85, 0.78))
		k.box_mm(pal.plaster, Vector3(seg[0], 1.2, fz - 0.14), Vector3(seg[1], 1.26, fz + 0.14), CAP)
	k.box_mm(pal.plaster, Vector3(-40, 0, 19.55), Vector3(40, 1.3, 19.8), Color(0.9, 0.87, 0.8))
	k.box_mm(pal.plaster, Vector3(-40, 1.3, 19.52), Vector3(40, 1.36, 19.83), CAP)
	_mesh_node(town, "NeighbourhoodMesh", k)
	# Poles stand on the far sidewalk: on ours they would hide the house
	# from the isometric camera.
	_place(town, "power_pole", "PowerPole", Vector3(3.0, 0.1, 18.3))
	_place(town, "power_pole", "PowerPole2", Vector3(-18.0, 0.1, 18.3))
	_place(town, "power_pole", "PowerPole3", Vector3(24.0, 0.1, 18.3))
	_place(town, "street_lamp", "StreetLamp", Vector3(12.0, 0.1, 18.0), -90.0)


static func _house_block(k: HomeMeshKit, x0: float, z0: float, x1: float, z1: float, wall: Color, roof: Color, front: int) -> void:
	## A simple neighbour house: plastered walls with windows on the sides we
	## can see, and a clay-tile hip roof with overhang. `front` = which side
	## faces the street: 1 east, -1 west, 2 north (across the street), 0 south.
	var h := 3.0
	k.box_mm(pal.plaster, Vector3(x0, 0, z0), Vector3(x1, h, z1), wall)
	k.box_mm(pal.stone, Vector3(x0 - 0.02, 0, z0 - 0.02), Vector3(x1 + 0.02, 0.35, z1 + 0.02), PLINTH)
	var glass := Color(0.18, 0.22, 0.26)
	var frame := Color(0.95, 0.95, 0.92)
	# Windows along the south (+z) face and the faces towards our lot.
	var wx := x0 + 1.2
	while wx < x1 - 1.4:
		if front == 2:
			k.box_mm(pal.wood, Vector3(wx, 0.9, z0 - 0.04), Vector3(wx + 1.2, 2.2, z0), frame)
			k.box_mm(pal.gloss, Vector3(wx + 0.06, 0.96, z0 - 0.05), Vector3(wx + 1.14, 2.14, z0 - 0.03), glass)
		else:
			k.box_mm(pal.wood, Vector3(wx, 0.9, z1), Vector3(wx + 1.2, 2.2, z1 + 0.04), frame)
			k.box_mm(pal.gloss, Vector3(wx + 0.06, 0.96, z1 + 0.03), Vector3(wx + 1.14, 2.14, z1 + 0.05), glass)
		wx += 2.6
	if front == 1 or front == -1:
		var fx: float = x1 if front == 1 else x0
		var s: float = 1.0 if front == 1 else -1.0
		var wz := z0 + 1.0
		while wz < z1 - 1.2:
			k.box_mm(pal.wood, Vector3(fx, 0.9, wz), Vector3(fx + 0.04 * s, 2.2, wz + 1.0), frame)
			k.box_mm(pal.gloss, Vector3(fx + 0.03 * s, 0.96, wz + 0.06), Vector3(fx + 0.05 * s, 2.14, wz + 0.94), glass)
			wz += 2.4
	k.hip_roof(pal.roof_tile, x0 - 0.6, z0 - 0.6, x1 + 0.6, z1 + 0.6, h, 2.0, roof)


# --- vegetation ---------------------------------------------------------------------------

static func _build_vegetation() -> void:
	var veg := _group(_root, "Vegetation")
	var k := HomeMeshKit.new()
	var r := HomeProps._rng(77)
	# Big shade trees (mango / rambutan): back corners, neighbours, across.
	for p in [Vector3(-12.2, 0, -12.3), Vector3(9.4, 0, -12.4), Vector3(-19.5, 0, -12.0), Vector3(16.0, 0, -11.0),
			Vector3(-16.5, 0, 7.0), Vector3(27.0, 0, 7.0), Vector3(-9.0, 0, 23.5), Vector3(11.0, 0, 23.0), Vector3(-6.0, 0, -19.0)]:
		_tree(k, p, r.randf_range(0.85, 1.2), r)
	# Banana plants and a coconut palm.
	for p in [Vector3(-13.2, 0, -4.6), Vector3(-13.1, 0, 4.2), Vector3(-8.3, 0, -13.2), Vector3(10.6, 0, -9.0), Vector3(-13.0, 0, -9.0)]:
		_banana(k, p, r)
	_palm(k, Vector3(-13.2, 0, 7.7), r)
	# Flowering shrubs along the front fence and the house front.
	var x := -13.6
	while x < 5.8:
		if x < -3.7 or x > -1.3:
			_shrub(k, Vector3(x, 0, 8.05 + r.randf_range(-0.1, 0.1)), r.randf_range(0.32, 0.5), r, true)
		x += r.randf_range(0.45, 0.7)
	for p in [Vector3(-8.6, 0, 3.6), Vector3(-8.6, 0, 4.5), Vector3(2.3, 0, 3.4), Vector3(2.6, 0, 4.4), Vector3(5.6, 0, 3.4),
			Vector3(4.6, 0, 3.5), Vector3(-9.5, 0, -5.6), Vector3(-9.5, 0, 2.6), Vector3(5.6, 0, 5.2)]:
		_shrub(k, p, r.randf_range(0.35, 0.55), r, true)
	# Shrubs and ferns around the pond and in the backyard corners.
	for i in 18:
		var a: float = r.randf() * TAU
		var p := Vector3(lerpf(POND.position.x - 1.0, POND.end.x, r.randf()), 0, POND.position.y - 0.8 - r.randf() * 0.6)
		if i % 2 == 0:
			p = Vector3(POND.position.x - 0.9 - r.randf() * 0.8, 0, lerpf(POND.position.y, POND.end.y, r.randf()))
		_shrub(k, p, r.randf_range(0.3, 0.6), r, i % 3 == 0)
	# Reeds at the pond corners.
	for c in [Vector3(-6.6, -0.25, -12.4), Vector3(-6.5, -0.25, -8.0), Vector3(1.8, -0.25, -12.4)]:
		for i in 14:
			var p: Vector3 = c + Vector3(r.randf_range(-0.35, 0.35), 0, r.randf_range(-0.3, 0.3))
			k.beam(pal.foliage, p, p + Vector3(r.randf_range(-0.15, 0.15), r.randf_range(0.8, 1.4), r.randf_range(-0.15, 0.15)), 0.02, HomeProps.LEAF_LIGHT)
	# Grass tufts scattered on the lawns.
	for i in 120:
		var p := Vector3(r.randf_range(-13.8, 11.2), 0, r.randf_range(-14.0, 8.3))
		if p.x > -9.3 and p.x < 11.3 and p.z > -6.3 and p.z < 8.6:
			continue
		if POND.grow(0.4).has_point(Vector2(p.x, p.z)):
			continue
		k.sphere(pal.foliage, p, Vector3(0.12, 0.06, 0.12) * r.randf_range(0.8, 1.6), HomeProps.LEAF_LIGHT.darkened(r.randf_range(0.0, 0.3)), 6, 3)
	_mesh_node(veg, "VegetationMesh", k)
	# Tree trunks block walking.
	var body := _body(veg, "TreeCollision")
	for p in [Vector3(-12.2, 0, -12.3), Vector3(9.4, 0, -12.4), Vector3(-13.2, 0, 7.7), Vector3(-13.2, 0, -4.6), Vector3(-13.1, 0, 4.2),
			Vector3(-8.3, 0, -13.2), Vector3(10.6, 0, -9.0), Vector3(-13.0, 0, -9.0)]:
		_collider(body, p + Vector3(-0.2, 0, -0.2), p + Vector3(0.2, 2.0, 0.2))


static func _tree(k: HomeMeshKit, p: Vector3, s: float, r: RandomNumberGenerator) -> void:
	k.cyl(pal.bark, 0.22 * s, 0.15 * s, 2.6 * s, p, Color.WHITE, 8)
	for i in 3:
		var a: float = r.randf() * TAU
		var dir := Vector3(sin(a), 0.9, cos(a)).normalized()
		k.beam(pal.bark, p + Vector3(0, 2.2 * s, 0), p + Vector3(0, 2.2 * s, 0) + dir * 1.3 * s, 0.1 * s)
	for i in 9:
		var off := Vector3(r.randf_range(-1.6, 1.6), r.randf_range(2.8, 4.6), r.randf_range(-1.6, 1.6)) * s
		var col: Color = HomeProps.LEAF.lerp(HomeProps.LEAF_DARK, r.randf()).lightened(r.randf_range(0.0, 0.12))
		k.sphere(pal.foliage, p + off, Vector3(1.25, 0.95, 1.25) * s * r.randf_range(0.75, 1.15), col, 10, 6)


static func _banana(k: HomeMeshKit, p: Vector3, r: RandomNumberGenerator) -> void:
	var trunk := Color(0.45, 0.5, 0.28)
	var h: float = r.randf_range(2.0, 2.6)
	k.cyl(pal.foliage, 0.13, 0.09, h, p, trunk, 8)
	var leaves := 7
	for i in leaves:
		var a: float = TAU * i / leaves + r.randf_range(-0.2, 0.2)
		var dir := Vector3(sin(a), 0, cos(a))
		var side := Vector3(dir.z, 0, -dir.x)
		var base: Vector3 = p + Vector3(0, h, 0)
		var length: float = r.randf_range(1.3, 1.8)
		var mid: Vector3 = base + dir * length * 0.5 + Vector3(0, 0.45, 0)
		var tip: Vector3 = base + dir * length + Vector3(0, r.randf_range(-0.3, 0.1), 0)
		var wdt: float = 0.28
		var col: Color = HomeProps.LEAF_LIGHT.lerp(HomeProps.LEAF, r.randf())
		k.quad(pal.foliage, base + side * 0.04, mid + side * wdt + Vector3(0, -0.05, 0), mid, base, col)
		k.quad(pal.foliage, base, mid, mid - side * wdt + Vector3(0, -0.05, 0), base - side * 0.04, col.darkened(0.1))
		k.tri(pal.foliage, mid + side * wdt + Vector3(0, -0.05, 0), tip, mid, col)
		k.tri(pal.foliage, mid, tip, mid - side * wdt + Vector3(0, -0.05, 0), col.darkened(0.1))


static func _palm(k: HomeMeshKit, p: Vector3, r: RandomNumberGenerator) -> void:
	var pts: Array[Vector3] = [p]
	var cur := p
	for i in 6:
		cur += Vector3(0.12, 1.1, 0.05)
		pts.append(cur)
	for i in pts.size() - 1:
		k.beam(pal.bark, pts[i], pts[i + 1], 0.24 - i * 0.015, Color(0.8, 0.75, 0.65))
	var top: Vector3 = pts.back()
	for i in 10:
		var a: float = TAU * i / 10.0
		var dir := Vector3(sin(a), 0, cos(a))
		var side := Vector3(dir.z, 0, -dir.x)
		var mid: Vector3 = top + dir * 1.3 + Vector3(0, 0.35, 0)
		var tip: Vector3 = top + dir * 2.4 + Vector3(0, -0.8, 0)
		var col: Color = HomeProps.LEAF.lerp(HomeProps.LEAF_LIGHT, r.randf())
		k.quad(pal.foliage, top, top + side * 0.05, mid + side * 0.25, mid, col)
		k.quad(pal.foliage, top - side * 0.05, top, mid, mid - side * 0.25, col.darkened(0.1))
		k.tri(pal.foliage, mid - side * 0.25, mid + side * 0.25, tip, col)
	for i in 4:
		k.sphere(pal.gloss, top + Vector3(r.randf_range(-0.2, 0.2), -0.2, r.randf_range(-0.2, 0.2)), Vector3(0.13, 0.15, 0.13), Color(0.45, 0.5, 0.2), 8, 5)


static func _shrub(k: HomeMeshKit, p: Vector3, s: float, r: RandomNumberGenerator, flowers: bool) -> void:
	var col: Color = HomeProps.LEAF.lerp(HomeProps.LEAF_DARK, r.randf() * 0.7)
	for i in 3:
		var off := Vector3(r.randf_range(-0.25, 0.25), s * 0.7 + r.randf_range(-0.05, 0.15), r.randf_range(-0.25, 0.25)) * Vector3(s * 2.0, 1, s * 2.0)
		k.sphere(pal.foliage, p + off, Vector3(s, s * 0.85, s), col.lightened(r.randf_range(0.0, 0.15)), 8, 5)
	if flowers:
		var palette := [Color(0.9, 0.15, 0.15), Color(0.95, 0.4, 0.55), Color(0.98, 0.95, 0.9), Color(0.98, 0.6, 0.15), Color(0.85, 0.3, 0.6)]
		var fc: Color = palette[r.randi() % palette.size()]
		for i in 7:
			var a: float = r.randf() * TAU
			var fp: Vector3 = p + Vector3(sin(a) * s * 0.85, s * r.randf_range(0.9, 1.5), cos(a) * s * 0.85)
			k.sphere(pal.paint, fp, Vector3(0.05, 0.04, 0.05), fc, 6, 3)


# --- furniture ----------------------------------------------------------------------------

static func _build_furniture() -> void:
	var furn := _group(_root, "Furniture")
	var st := _group(furn, "Static")          # existing furniture scenes (merged at runtime)
	var props := _group(furn, "Props")        # 1.1 prop scenes (merged at runtime)
	var active := _group(furn, "Interactive") # TV, fridge, computer: never merged
	var I := "res://scripts/interactions/"

	# --- Master bedroom -------------------------------------------------
	var bed := _place(props, "double_bed", "MasterBed", Vector3(-7.2, 0, -4.83))
	var sleep := _interaction(bed, I + "sleep_interaction.gd", "SleepInteraction", Vector3(1.25, 0, 0.55), {
		"display_name": "Bed", "start_prompt": "sleep until morning", "stop_prompt": "get up",
		"active_description": "Bapak is fast asleep... Zzz", "duration": 3.0, "wake_hour": 6.0,
		"need_changes": {"energy": 1.0, "mood": 0.1}, "done_message": "Selamat pagi! A new day begins.",
	}, Vector3(1.0, 1.5, 1.4))
	_marker(sleep, "StandPoint", Vector3(0, 0, 0.2))
	sleep.set("stand_point", sleep.get_node("StandPoint"))
	_place(props, "nightstand", "NightstandLeft", Vector3(-8.37, 0, -5.68))
	_place(props, "nightstand", "NightstandRight", Vector3(-6.03, 0, -5.68))
	_place(props, "wardrobe", "Wardrobe", Vector3(-5.2, 0, -5.6))
	_place(st, "potted_plant", "MasterPlant", Vector3(-8.6, 0, -2.0))

	# --- Kids' bedroom ----------------------------------------------------
	_place(props, "kid_bed_blue", "KidBedBlue", Vector3(-3.75, 0, -4.9))
	_place(props, "kid_bed_pink", "KidBedPink", Vector3(-1.25, 0, -4.9))
	_place(props, "nightstand", "KidsNightstand", Vector3(-2.5, 0, -5.68))
	_place(props, "kid_desk", "KidDesk", Vector3(-4.18, 0, -2.55), 90.0)

	# --- Bathroom ---------------------------------------------------------
	var bak := _place(props, "bak_mandi", "BakMandi", Vector3(-8.45, 0, -1.05))
	_interaction(bak, I + "chore_interaction.gd", "BathInteraction", Vector3(0.35, 0, 0.75), {
		"display_name": "Bak Mandi", "start_prompt": "take a bath (mandi)", "stop_prompt": "stop",
		"active_description": "Byur! A gayung of cold water. Brrr... refreshing.", "duration": 3.0, "game_minutes": 15.0,
		"need_changes": {"hygiene": 0.75, "mood": 0.05}, "done_message": "Segar! Bapak feels fresh and clean.",
	})
	_place(props, "toilet", "Toilet", Vector3(-8.6, 0, 0.55), 90.0)
	_place(props, "wastafel", "Wastafel", Vector3(-7.4, 0, -1.2))

	# --- Living room ------------------------------------------------------
	var tv := _place(active, "tv_set", "TVSet", Vector3(-3.0, 0, -1.2))
	var tvi := _interaction(tv, I + "tv_interaction.gd", "TVInteraction", Vector3(0, 0, 1.0), {
		"display_name": "Television", "start_prompt": "turn on the TV", "stop_prompt": "turn off the TV",
		"active_description": "The TV is on. Bapak's favourite sinetron is playing.",
		"inactive_description": "The TV is off. Peace and quiet.", "holds_player": false,
		"screen_on_material": load("res://assets/materials/tv_screen_on_material.tres"),
		"need_changes": {"mood": 0.08},
	}, Vector3(2.2, 1.5, 1.4))
	var glow := OmniLight3D.new()
	glow.name = "ScreenGlow"
	glow.position = Vector3(0, 1, -0.6)
	glow.visible = false
	glow.light_color = Color(0.62, 0.75, 1)
	glow.light_energy = 0.8
	glow.omni_range = 2.6
	_add(tvi, glow)
	tvi.set("screen", tv.get_node("TVScreen"))
	tvi.set("glow_light", glow)
	_place(props, "speaker", "SpeakerLeft", Vector3(-4.05, 0, -1.25))
	_place(props, "speaker", "SpeakerRight", Vector3(-1.95, 0, -1.25))
	_place(props, "floor_lamp", "FloorLamp", Vector3(-4.6, 0, -1.15))
	var sofa := _place(st, "sofa", "Sofa", Vector3(-3.0, 0, 1.75), 180.0)
	var sit := _interaction(sofa, I + "seat_interaction.gd", "SitInteraction", Vector3(0, 0, 0.75), {
		"display_name": "Sofa", "start_prompt": "sit down", "stop_prompt": "stand up",
		"active_description": "Bapak sinks into the sofa and lets out a long, satisfied sigh.",
		"need_changes": {"energy": 0.1, "mood": 0.08},
	}, Vector3(2.0, 1.2, 0.9))
	_marker(sit, "SeatPoint", Vector3(0, 0, -0.7))
	_marker(sit, "StandPoint", Vector3(0, 0, 0.1))
	sit.set("seat_point", sit.get_node("SeatPoint"))
	sit.set("stand_point", sit.get_node("StandPoint"))
	_place(props, "armchair", "Armchair", Vector3(-5.4, 0, 0.4), 90.0)
	_place(st, "coffee_table", "CoffeeTable", Vector3(-3.0, 0, 0.35))
	_place(props, "bookshelf", "Bookshelf", Vector3(-7.8, 0, 1.42))
	_place(st, "potted_plant", "LivingPlant", Vector3(-8.6, 0, 2.6))
	_place(st, "potted_plant", "LivingPlant2", Vector3(-0.2, 0, -1.15))
	var aq := _place(props, "aquarium", "Aquarium", Vector3(1.15, 0, 0.25), -90.0)
	_interaction(aq, I + "chore_interaction.gd", "FeedFishInteraction", Vector3(0, 0, 0.8), {
		"display_name": "Aquarium", "start_prompt": "feed the fish", "stop_prompt": "stop",
		"active_description": "Bapak sprinkles pellets. The fish dart up to the surface.", "duration": 2.5, "game_minutes": 5.0,
		"goal_id": &"feed_aquarium", "need_changes": {"mood": 0.1}, "done_message": "The aquarium fish are fed.",
	})

	# --- Kitchen and dining ---------------------------------------------------
	var fridge := _place(active, "refrigerator", "Refrigerator", Vector3(-0.07, 0, -5.55))
	var fi := _interaction(fridge, I + "fridge_interaction.gd", "FridgeInteraction", Vector3(0, 0, 0.9), {
		"display_name": "Refrigerator", "start_prompt": "open the fridge", "stop_prompt": "close the fridge",
		"active_description": "Cold air spills out. Bapak checks what is left for dinner.",
		"panel_scene": load("res://scenes/ui/fridge_inventory_panel.tscn"),
		"door_paths": _paths(["../FridgeDoor", "../FridgeHandle", "../Magnet", "../Magnet2"]),
		"hinge_position": Vector3(-0.34, 0, 0.325),
		"food_items": PackedStringArray(["Telur (eggs) x6", "Tempe x2", "Tahu (tofu) x5", "Bayam (spinach) 1 bunch", "Sambal 1 bottle", "Es teh manis (iced tea) x1", "Leftover rice 1 plate"]),
		"need_changes": {"hunger": 0.15},
	})
	var fl := OmniLight3D.new()
	fl.name = "FridgeLight"
	fl.position = Vector3(0, 1, -0.45)
	fl.visible = false
	fl.light_color = Color(0.85, 0.93, 1)
	fl.light_energy = 0.7
	fl.omni_range = 1.6
	_add(fi, fl)
	fi.set("interior_light", fl)
	_place(st, "stove_counter", "StoveCounter", Vector3(0.95, 0, -5.6))
	_place(st, "sink_counter", "SinkCounter", Vector3(2.15, 0, -5.6))
	var counter := _place(st, "kitchen_counter", "KitchenCounter", Vector3(3.14, 0, -4.75), -90.0)
	_place(props, "kitchen_extras", "KitchenExtras", counter.position, -90.0)
	_place(props, "lpg_tank", "LpgTank", Vector3(3.2, 0, -3.9))
	_place(st, "dining_table", "DiningTable", Vector3(3.6, 0, 0.6))
	_place(st, "dining_chair", "ChairNorthWest", Vector3(3.2, 0, -0.15))
	_place(st, "dining_chair", "ChairNorthEast", Vector3(4.0, 0, -0.15))
	var breakfast := _place(st, "dining_chair", "ChairSouthWest", Vector3(3.2, 0, 1.35), 180.0)
	_place(st, "dining_chair", "ChairSouthEast", Vector3(4.0, 0, 1.35), 180.0)
	_place(st, "dining_chair", "ChairWest", Vector3(2.55, 0, 0.6), 90.0)
	_place(st, "dining_chair", "ChairEast", Vector3(4.65, 0, 0.6), -90.0)
	var eat := _interaction(breakfast, I + "seat_interaction.gd", "EatInteraction", Vector3(0, 0, -0.6), {
		"display_name": "Dining Table", "start_prompt": "eat with the family", "stop_prompt": "finish eating",
		"active_description": "Nasi goreng, telur ceplok and sweet tea. The kids chatter about school.",
		"goal_id": &"breakfast", "need_changes": {"hunger": 0.5, "mood": 0.1}, "pose_activity": &"eat",
	}, Vector3(0.9, 1.4, 0.8))
	_marker(eat, "SeatPoint", Vector3(0, 0, 0.6))
	_marker(eat, "StandPoint", Vector3(0, 0, 0.0))
	eat.set("seat_point", eat.get_node("SeatPoint"))
	eat.set("stand_point", eat.get_node("StandPoint"))
	_place(st, "water_dispenser", "WaterDispenser", Vector3(5.7, 0, -1.2))
	_place(st, "potted_plant", "DiningPlant", Vector3(5.65, 0, 2.6))

	# --- Study ------------------------------------------------------------------
	var desk := _place(active, "computer_desk", "ComputerDesk", Vector3(4.75, 0, -5.6))
	var ci := _interaction(desk, I + "computer_interaction.gd", "ComputerInteraction", Vector3(0, 0, 1.0), {
		"display_name": "Computer", "start_prompt": "use the computer", "stop_prompt": "stand up",
		"active_description": "Bapak sits down at the computer. Time to check the news... and maybe one round of Solitaire.",
		"panel_scene": load("res://scenes/ui/computer_screen.tscn"),
		"screen_on_material": load("res://assets/materials/monitor_screen_on_material.tres"),
	}, Vector3(1.4, 1.5, 1.0))
	_marker(ci, "SeatPoint", Vector3(0, 0, -0.4), 180.0)
	_marker(ci, "StandPoint", Vector3(0, 0, 0.2))
	ci.set("seat_point", ci.get_node("SeatPoint"))
	ci.set("stand_point", ci.get_node("StandPoint"))
	ci.set("screen", desk.get_node("MonitorScreen"))
	_place(st, "dining_chair", "DeskChair", Vector3(4.75, 0, -5.0), 180.0)
	_place(props, "bookshelf", "StudyBookshelf", Vector3(5.74, 0, -2.5), -90.0)
	_place(props, "armchair", "StudyArmchair", Vector3(4.0, 0, -2.5), 90.0)
	_place(st, "potted_plant", "StudyPlant", Vector3(3.8, 0, -5.6))

	# --- Terrace -----------------------------------------------------------------
	_place(props, "terrace_set", "TerraceSet", Vector3(-5.6, 0, 3.72))
	var cage := _place(props, "bird_cage", "BirdCage", Vector3(-4.1, 0, 4.6))
	_interaction(cage, I + "chore_interaction.gd", "BirdInteraction", Vector3(0.4, 0, 0.6), {
		"display_name": "Bird Cage", "start_prompt": "feed the bird", "stop_prompt": "stop",
		"active_description": "Bapak refills the seed cup and the water.", "duration": 2.0, "game_minutes": 5.0,
		"need_changes": {"mood": 0.12}, "done_message": "Si Kicau sings happily.",
	})
	_place(st, "shoe_rack", "ShoeRack", Vector3(-1.4, 0, 3.27))
	var gear := _place(st, "fishing_gear", "FishingGear", Vector3(0.4, 0, 3.32))
	_interaction(gear, I + "fishing_trip_interaction.gd", "GoFishingInteraction", Vector3(0, 0, 0.8), {
		"display_name": "Fishing Gear", "start_prompt": "choose where to go fishing", "stop_prompt": "stay home",
		"active_description": "Where shall Bapak fish today?",
		"panel_scene": load("res://scenes/ui/fishing_destination_panel.tscn"),
	})
	for p in [Vector3(-7.3, 0, 4.8), Vector3(1.3, 0, 4.8), Vector3(-3.75, 0, 3.3), Vector3(-0.85, 0, 4.85)]:
		_place(st, "potted_plant", "TerracePlant%d" % int(p.x * 10 + 100), p)

	# --- Carport -------------------------------------------------------------------
	_place(props, "motorbike_black", "MotorbikeBlack", Vector3(7.55, 0, 0.9))
	var bike := _place(props, "motorbike_red", "MotorbikeRed", Vector3(9.25, 0, 1.1), 8.0)
	_interaction(bike, I + "chore_interaction.gd", "SchoolRunInteraction", Vector3(-0.75, 0, 0.1), {
		"display_name": "Motorbike", "start_prompt": "take the kids to school", "stop_prompt": "cancel",
		"active_description": "Brrrm... Bapak rides the kids to school.", "duration": 3.5, "game_minutes": 40.0,
		"goal_id": &"school_run", "need_changes": {"mood": 0.06, "energy": -0.05},
		"done_message": "The kids are at school. Hati-hati di jalan!",
	}, Vector3(0.9, 1.5, 1.6))
	_place(props, "storage_shelf", "StorageShelf", Vector3(6.33, 0, -1.9), 90.0)
	_place(st, "potted_plant", "CarportPlant", Vector3(6.4, 0, 4.4))

	# --- Garden and backyard -----------------------------------------------------------
	var trellis := _place(props, "trellis_garden", "TrellisGarden", Vector3(-11.6, 0, 0.6), 90.0)
	_interaction(trellis, I + "chore_interaction.gd", "WaterPlantsInteraction", Vector3(0, 0, 1.05), {
		"display_name": "Vegetable Garden", "start_prompt": "water the plants", "stop_prompt": "stop",
		"active_description": "Bapak waters the long beans, chillies and tomatoes.", "duration": 3.0, "game_minutes": 10.0,
		"goal_id": &"water_plants", "need_changes": {"mood": 0.1}, "done_message": "The garden is watered.",
	}, Vector3(2.6, 1.5, 0.9))
	var saung := _place(props, "saung", "Saung", Vector3(4.6, 0, -10.2))
	_interaction(saung, I + "chore_interaction.gd", "CheckPondInteraction", Vector3(-1.2, 0, 0.0), {
		"display_name": "Fish Pond (Empang)", "start_prompt": "check the pond", "stop_prompt": "stop",
		"active_description": "Bapak checks the water and scatters feed for the koi.", "duration": 3.0, "game_minutes": 15.0,
		"goal_id": &"check_pond", "need_changes": {"mood": 0.15}, "done_message": "The pond fish are healthy and hungry.",
	}, Vector3(1.2, 1.5, 2.6))
	for p in [Vector3(-9.8, 0, 6.4), Vector3(-6.0, 0, 7.75), Vector3(5.4, 0, 7.75), Vector3(-9.8, 0, -6.6), Vector3(7.2, 0, -8.2)]:
		_place(props, "garden_lamp", "GardenLamp%d" % int(p.x * 10 + p.z + 500), p)
	for p in [Vector3(-3.45, 0, 7.95), Vector3(-1.55, 0, 7.95)]:
		_place(st, "potted_plant", "GatePlant%d" % int(p.x * 10 + 100), p)


# --- lights and cutaway ------------------------------------------------------------------

static func _build_lights() -> void:
	var lights := Node3D.new()
	lights.name = "HomeLights"
	lights.set_script(load("res://scripts/world/home_lights.gd"))
	_add(_root, lights)
	var spots := [
		["LivingLamp", Vector3(-3.0, 2.4, 0.6), 5.5, 1.0],
		["DiningLamp", Vector3(3.0, 2.4, -0.8), 5.5, 1.0],
		["MasterLamp", Vector3(-6.8, 2.3, -3.8), 4.2, 0.8],
		["KidsLamp", Vector3(-2.5, 2.3, -3.8), 4.2, 0.8],
		["TerraceLamp", Vector3(-2.5, 2.3, 4.2), 4.5, 0.9],
		["CarportLamp", Vector3(8.6, 2.4, 1.0), 5.0, 0.8],
		["StreetLight", Vector3(12.0, 6.3, 16.5), 10.0, 1.2],
	]
	for s in spots:
		var l := OmniLight3D.new()
		l.name = s[0]
		l.position = s[1]
		l.omni_range = s[2]
		l.light_energy = s[3]
		l.light_color = Color(1.0, 0.82, 0.58)
		l.omni_attenuation = 1.2
		l.visible = false
		_add(lights, l)


static func _build_cutaway() -> void:
	var cut := Node.new()
	cut.name = "HomeCutaway"
	cut.set_script(load("res://scripts/world/home_cutaway.gd"))
	cut.set("house_min", Vector2(-9.1, -6.1))
	cut.set("house_max", Vector2(6.1, 3.1))
	cut.set("wall_roots", _paths(["../Walls"]))
	cut.set("roof_paths", _paths(["../Roofs/TerraceAwning", "../Roofs/CarportRoof", "../Furniture/Props/Saung/Roof"]))
	_add(_root, cut)
