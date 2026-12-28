class_name HomeProps
extends RefCounted
## Furniture and props for the 1.1 home, built from simple shapes into one
## merged mesh each (HomeMeshKit). Conventions as for all furniture: origin
## = footprint centre on the floor, front faces +Z, 1 unit = 1 m.
## save_prop() writes res://scenes/environment/furniture/<name>.tscn (a
## StaticBody3D with the mesh and box collision) and the mesh to
## res://assets/models/home/<name>.res.

const SCENE_DIR := "res://scenes/environment/furniture/"
const MESH_DIR := "res://assets/models/home/"

const WOOD_DARK := Color(0.36, 0.22, 0.13)
const WOOD_MED := Color(0.55, 0.35, 0.2)
const WOOD_LIGHT := Color(0.74, 0.55, 0.34)
const BAMBOO := Color(0.78, 0.68, 0.4)
const WHITE := Color(0.93, 0.92, 0.89)
const CREAM := Color(0.93, 0.87, 0.74)
const BLACK := Color(0.07, 0.07, 0.08)
const IRON := Color(0.12, 0.12, 0.13)
const CHROME := Color(0.78, 0.8, 0.82)
const LEAF := Color(0.24, 0.45, 0.18)
const LEAF_DARK := Color(0.14, 0.3, 0.12)
const LEAF_LIGHT := Color(0.42, 0.62, 0.26)
const WARM_LIGHT := Color(1.0, 0.86, 0.6)

static var pal: HomePalette


# --- saving -------------------------------------------------------------------

## Saves a mesh resource under MESH_DIR and returns the loaded copy.
static func save_mesh(mesh: ArrayMesh, name: String) -> ArrayMesh:
	DirAccess.make_dir_recursive_absolute(MESH_DIR)
	var path: String = MESH_DIR + name + ".res"
	ResourceSaver.save(mesh, path)
	mesh.take_over_path(path)
	return mesh


## Saves a kit as a furniture scene. boxes: Array of [size: Vector3, centre: Vector3].
## `extra` can add more nodes to the root (an animated fish school, a roof).
static func save_prop(name: String, kit: HomeMeshKit, boxes: Array, extra: Callable = Callable(),
		cast_shadows: bool = true) -> PackedScene:
	var mesh: ArrayMesh = save_mesh(kit.commit(), name)
	var root := StaticBody3D.new()
	root.name = name.to_pascal_case()
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.owner = root
	var i := 0
	for b in boxes:
		var shape := BoxShape3D.new()
		shape.size = b[0]
		var cs := CollisionShape3D.new()
		cs.name = "Collision%d" % i if i > 0 else "Collision"
		cs.shape = shape
		cs.position = b[1]
		root.add_child(cs)
		cs.owner = root
		i += 1
	if extra.is_valid():
		extra.call(root)
	var scene := PackedScene.new()
	scene.pack(root)
	var path: String = SCENE_DIR + name + ".tscn"
	ResourceSaver.save(scene, path)
	scene.take_over_path(path)
	root.free()
	return load(path) as PackedScene


static func _rng(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


# --- bedroom ------------------------------------------------------------------

static func double_bed() -> PackedScene:
	var k := HomeMeshKit.new()
	var w := pal.wood
	# Frame, legs, headboard with two raised panels, low footboard.
	k.box(w, Vector3(1.72, 0.22, 2.06), Vector3(0, 0.25, 0), WOOD_DARK)
	for x in [-0.8, 0.8]:
		for z in [-0.98, 0.98]:
			k.box(w, Vector3(0.08, 0.14, 0.08), Vector3(x, 0.07, z), WOOD_DARK)
	k.box(w, Vector3(1.8, 1.08, 0.08), Vector3(0, 0.6, -1.06), WOOD_DARK)
	for x in [-0.42, 0.42]:
		k.box(w, Vector3(0.7, 0.5, 0.03), Vector3(x, 0.78, -1.01), WOOD_MED)
	k.box(w, Vector3(1.86, 0.06, 0.12), Vector3(0, 1.16, -1.06), WOOD_DARK)
	k.box(w, Vector3(1.76, 0.5, 0.06), Vector3(0, 0.3, 1.04), WOOD_DARK)
	# Mattress, batik sheet with sides hanging down, pillows, bolster (guling).
	k.box(pal.fabric, Vector3(1.6, 0.2, 1.96), Vector3(0, 0.46, -0.02), WHITE)
	k.box(pal.floral, Vector3(1.66, 0.05, 1.42), Vector3(0, 0.58, 0.27))
	k.box(pal.floral, Vector3(0.03, 0.26, 1.42), Vector3(-0.83, 0.46, 0.27))
	k.box(pal.floral, Vector3(0.03, 0.26, 1.42), Vector3(0.83, 0.46, 0.27))
	k.box(pal.floral, Vector3(1.66, 0.26, 0.03), Vector3(0, 0.46, 0.98))
	k.box(pal.fabric, Vector3(1.64, 0.07, 0.36), Vector3(0, 0.61, -0.36), CREAM)
	for x in [-0.4, 0.4]:
		k.sphere(pal.fabric, Vector3(x, 0.64, -0.78), Vector3(0.32, 0.08, 0.18), CREAM, 10, 5)
	k.sphere(pal.fabric, Vector3(0.0, 0.64, -0.55), Vector3(0.5, 0.07, 0.08), Color(0.85, 0.78, 0.66), 10, 5)
	return save_prop("double_bed", k, [[Vector3(1.8, 0.62, 2.12), Vector3(0, 0.31, 0)]])


static func single_bed(name: String, sheet: Color, accent: Color) -> PackedScene:
	var k := HomeMeshKit.new()
	var w := pal.wood
	k.box(w, Vector3(0.98, 0.2, 1.98), Vector3(0, 0.22, 0), WOOD_LIGHT)
	for x in [-0.45, 0.45]:
		for z in [-0.95, 0.95]:
			k.box(w, Vector3(0.06, 0.12, 0.06), Vector3(x, 0.06, z), WOOD_LIGHT)
	k.box(w, Vector3(1.02, 0.85, 0.06), Vector3(0, 0.52, -1.0), WOOD_LIGHT)
	k.box(pal.paint, Vector3(0.6, 0.2, 0.02), Vector3(0, 0.72, -0.965), accent)
	k.box(pal.fabric, Vector3(0.9, 0.18, 1.9), Vector3(0, 0.41, 0), WHITE)
	k.box(pal.fabric, Vector3(0.96, 0.05, 1.3), Vector3(0, 0.52, 0.3), sheet)
	k.box(pal.fabric, Vector3(0.025, 0.24, 1.3), Vector3(-0.48, 0.42, 0.3), sheet)
	k.box(pal.fabric, Vector3(0.025, 0.24, 1.3), Vector3(0.48, 0.42, 0.3), sheet)
	# Pattern stripes on the blanket.
	for z in [0.0, 0.3, 0.6]:
		k.box(pal.fabric, Vector3(0.97, 0.052, 0.06), Vector3(0, 0.522, z), accent)
	k.sphere(pal.fabric, Vector3(0, 0.56, -0.75), Vector3(0.34, 0.07, 0.17), WHITE, 10, 5)
	# A stuffed toy on the pillow.
	k.sphere(pal.fabric, Vector3(0.22, 0.6, -0.55), Vector3(0.08, 0.09, 0.07), accent.lightened(0.3), 8, 5)
	k.sphere(pal.fabric, Vector3(0.22, 0.71, -0.55), Vector3(0.06, 0.06, 0.06), accent.lightened(0.3), 8, 5)
	return save_prop(name, k, [[Vector3(1.02, 0.6, 2.0), Vector3(0, 0.3, 0)]])


static func wardrobe() -> PackedScene:
	var k := HomeMeshKit.new()
	var w := pal.wood
	k.box(w, Vector3(1.1, 1.9, 0.56), Vector3(0, 1.03, 0), WOOD_MED)
	k.box(w, Vector3(1.16, 0.08, 0.6), Vector3(0, 2.02, 0), WOOD_DARK)
	k.box(w, Vector3(1.12, 0.08, 0.58), Vector3(0, 0.04, 0), WOOD_DARK)
	for x in [-0.275, 0.275]:
		k.box(w, Vector3(0.5, 1.6, 0.02), Vector3(x, 1.12, 0.285), WOOD_MED.lightened(0.08))
		k.box(w, Vector3(0.4, 0.5, 0.012), Vector3(x, 1.5, 0.297), WOOD_MED.darkened(0.08))
		k.box(w, Vector3(0.4, 0.5, 0.012), Vector3(x, 0.8, 0.297), WOOD_MED.darkened(0.08))
		k.box(pal.metal, Vector3(0.02, 0.14, 0.02), Vector3(x * 0.15, 1.15, 0.31), CHROME)
	k.box(w, Vector3(1.04, 0.16, 0.02), Vector3(0, 0.2, 0.285), WOOD_MED.darkened(0.1))
	# A suitcase on top.
	k.box(pal.gloss, Vector3(0.55, 0.18, 0.4), Vector3(0.12, 2.15, -0.02), Color(0.2, 0.32, 0.5))
	return save_prop("wardrobe", k, [[Vector3(1.12, 2.0, 0.58), Vector3(0, 1.0, 0)]])


static func nightstand() -> PackedScene:
	var k := HomeMeshKit.new()
	var w := pal.wood
	k.box(w, Vector3(0.46, 0.5, 0.4), Vector3(0, 0.28, 0), WOOD_DARK)
	k.box(w, Vector3(0.4, 0.18, 0.02), Vector3(0, 0.4, 0.2), WOOD_MED)
	k.box(w, Vector3(0.4, 0.18, 0.02), Vector3(0, 0.18, 0.2), WOOD_MED)
	k.box(pal.metal, Vector3(0.08, 0.015, 0.02), Vector3(0, 0.4, 0.215), CHROME)
	k.box(pal.metal, Vector3(0.08, 0.015, 0.02), Vector3(0, 0.18, 0.215), CHROME)
	for x in [-0.2, 0.2]:
		for z in [-0.17, 0.17]:
			k.box(w, Vector3(0.04, 0.04, 0.04), Vector3(x, 0.02, z), WOOD_DARK)
	# Table lamp: ceramic base, warm glowing bulb, fabric shade.
	k.cyl(pal.gloss, 0.07, 0.05, 0.16, Vector3(0.05, 0.53, -0.04), Color(0.82, 0.74, 0.6), 10)
	k.sphere(pal.glow, Vector3(0.05, 0.75, -0.04), Vector3(0.05, 0.05, 0.05), WARM_LIGHT, 8, 4)
	k.cyl(pal.fabric, 0.13, 0.09, 0.17, Vector3(0.05, 0.69, -0.04), Color(1.0, 0.9, 0.7), 14, Vector3.ZERO, false)
	k.box(pal.paint, Vector3(0.14, 0.03, 0.1), Vector3(-0.12, 0.545, 0.06), Color(0.3, 0.45, 0.6))
	return save_prop("nightstand", k, [[Vector3(0.46, 0.55, 0.4), Vector3(0, 0.275, 0)]])


static func kid_desk() -> PackedScene:
	var k := HomeMeshKit.new()
	var w := pal.wood
	k.box(w, Vector3(1.0, 0.04, 0.52), Vector3(0, 0.72, 0), WOOD_LIGHT)
	for x in [-0.47, 0.47]:
		k.box(w, Vector3(0.04, 0.7, 0.5), Vector3(x, 0.35, 0), WOOD_LIGHT)
	k.box(w, Vector3(0.36, 0.5, 0.48), Vector3(0.28, 0.45, 0), WOOD_LIGHT.darkened(0.05))
	k.box(w, Vector3(0.9, 0.4, 0.04), Vector3(0, 0.95, -0.24), WOOD_LIGHT)
	k.box(w, Vector3(0.9, 0.03, 0.18), Vector3(0, 1.15, -0.16), WOOD_LIGHT)
	# Books, a desk lamp, a pencil cup and an open notebook.
	var r := _rng(7)
	var x := -0.42
	while x < 0.3:
		var bw: float = r.randf_range(0.025, 0.05)
		var bh: float = r.randf_range(0.14, 0.22)
		k.box(pal.paint, Vector3(bw, bh, 0.14), Vector3(x + bw * 0.5, 1.165 + bh * 0.5, -0.16),
				Color.from_hsv(r.randf(), 0.55, 0.75))
		x += bw + 0.005
	k.cyl(pal.gloss, 0.06, 0.06, 0.02, Vector3(-0.35, 0.74, -0.1), Color(0.25, 0.6, 0.9), 10)
	k.beam(pal.gloss, Vector3(-0.35, 0.75, -0.1), Vector3(-0.3, 1.0, -0.02), 0.02, Color(0.25, 0.6, 0.9))
	k.cyl(pal.gloss, 0.05, 0.07, 0.08, Vector3(-0.3, 0.94, 0.02), Color(0.25, 0.6, 0.9), 10)
	k.cyl(pal.gloss, 0.03, 0.03, 0.09, Vector3(0.35, 0.74, -0.12), Color(0.9, 0.4, 0.3), 8)
	k.box(pal.paint, Vector3(0.3, 0.01, 0.21), Vector3(0.0, 0.745, 0.05), WHITE)
	_chair_into(k, Vector3(0, 0, 0.5), 180.0, WOOD_LIGHT, Color(0.95, 0.55, 0.6))
	return save_prop("kid_desk", k, [[Vector3(1.0, 0.75, 0.52), Vector3(0, 0.375, 0)],
			[Vector3(0.42, 0.9, 0.42), Vector3(0, 0.45, 0.5)]])


static func _chair_into(k: HomeMeshKit, at: Vector3, yaw: float, wood_color: Color, cushion: Color) -> void:
	k.push_at(at, yaw)
	var w := pal.wood
	k.box(w, Vector3(0.42, 0.04, 0.42), Vector3(0, 0.44, 0), wood_color)
	for x in [-0.18, 0.18]:
		for z in [-0.18, 0.18]:
			k.box(w, Vector3(0.035, 0.44, 0.035), Vector3(x, 0.22, z), wood_color)
	for x in [-0.18, 0.18]:
		k.box(w, Vector3(0.035, 0.48, 0.035), Vector3(x, 0.7, -0.19), wood_color)
	k.box(w, Vector3(0.4, 0.16, 0.025), Vector3(0, 0.82, -0.19), wood_color)
	k.box(pal.fabric, Vector3(0.36, 0.04, 0.36), Vector3(0, 0.48, 0.01), cushion)
	k.pop()


static func bookshelf() -> PackedScene:
	var k := HomeMeshKit.new()
	var w := pal.wood
	var h := 1.85
	for x in [-0.44, 0.44]:
		k.box(w, Vector3(0.03, h, 0.32), Vector3(x, h * 0.5, 0), WOOD_DARK)
	k.box(w, Vector3(0.9, h, 0.02), Vector3(0, h * 0.5, -0.15), WOOD_DARK.darkened(0.1))
	var shelves := [0.05, 0.42, 0.79, 1.16, 1.53, 1.84]
	for y in shelves:
		k.box(w, Vector3(0.86, 0.025, 0.3), Vector3(0, y, 0), WOOD_DARK)
	var r := _rng(21)
	for s in 5:
		var y0: float = shelves[s] + 0.0125
		var x := -0.42
		var limit: float = 0.42 if s % 2 == 0 else 0.1
		while x < limit:
			var bw: float = r.randf_range(0.025, 0.06)
			var bh: float = r.randf_range(0.2, 0.32)
			if x + bw > limit:
				break
			k.box(pal.paint, Vector3(bw, bh, r.randf_range(0.18, 0.24)), Vector3(x + bw * 0.5, y0 + bh * 0.5, 0.02),
					Color.from_hsv(r.randf(), r.randf_range(0.3, 0.7), r.randf_range(0.35, 0.8)))
			x += bw + 0.004
		if s == 1:
			k.cyl(pal.gloss, 0.05, 0.07, 0.2, Vector3(0.28, y0, 0.0), Color(0.2, 0.45, 0.55), 10)
		elif s == 3:
			k.box(w, Vector3(0.16, 0.2, 0.02), Vector3(0.27, y0 + 0.1, -0.02), WOOD_MED, Vector3(-10, 0, 0))
			k.box(pal.paint, Vector3(0.12, 0.15, 0.01), Vector3(0.27, y0 + 0.1, -0.005), Color(0.55, 0.7, 0.85), Vector3(-10, 0, 0))
	return save_prop("bookshelf", k, [[Vector3(0.9, h, 0.32), Vector3(0, h * 0.5, 0)]])


# --- living room ----------------------------------------------------------------

static func aquarium() -> PackedScene:
	var k := HomeMeshKit.new()
	var w := pal.wood
	k.box(w, Vector3(1.22, 0.72, 0.46), Vector3(0, 0.36, 0), WOOD_DARK)
	for x in [-0.3, 0.3]:
		k.box(w, Vector3(0.56, 0.56, 0.02), Vector3(x, 0.38, 0.235), WOOD_MED)
		k.box(pal.metal, Vector3(0.015, 0.1, 0.02), Vector3(x * 0.12, 0.4, 0.25), CHROME)
	# Tank: black trim, gravel, rocks, plants, water, glass, hood light.
	var y0 := 0.73
	var th := 0.55
	k.box(pal.gloss, Vector3(1.2, 0.03, 0.44), Vector3(0, y0 + 0.015, 0), BLACK)
	k.box(pal.gloss, Vector3(1.22, 0.07, 0.46), Vector3(0, y0 + th + 0.035, 0), BLACK)
	for x in [-0.595, 0.595]:
		for z in [-0.215, 0.215]:
			k.box(pal.gloss, Vector3(0.02, th, 0.02), Vector3(x, y0 + th * 0.5, z), BLACK)
	k.box(pal.paint, Vector3(1.16, 0.05, 0.4), Vector3(0, y0 + 0.055, 0), Color(0.82, 0.72, 0.5))
	k.sphere(pal.stone, Vector3(-0.32, y0 + 0.1, -0.06), Vector3(0.12, 0.08, 0.09), Color(0.55, 0.52, 0.48), 8, 5)
	k.sphere(pal.stone, Vector3(0.36, y0 + 0.09, 0.04), Vector3(0.09, 0.06, 0.07), Color(0.5, 0.48, 0.44), 8, 5)
	var r := _rng(5)
	for i in 14:
		var px: float = r.randf_range(-0.52, 0.52)
		var pz: float = r.randf_range(-0.16, 0.0)
		var ph: float = r.randf_range(0.18, 0.42)
		k.box(pal.foliage, Vector3(0.025, ph, 0.01), Vector3(px, y0 + 0.08 + ph * 0.5, pz),
				LEAF_LIGHT if i % 2 == 0 else LEAF, Vector3(r.randf_range(-12, 12), r.randf_range(0, 180), r.randf_range(-12, 12)))
	k.box(pal.tank_water, Vector3(1.16, th - 0.1, 0.4), Vector3(0, y0 + 0.08 + (th - 0.1) * 0.5, 0))
	k.box(pal.glass, Vector3(1.18, th, 0.42), Vector3(0, y0 + th * 0.5, 0))
	k.box(pal.glow, Vector3(1.0, 0.01, 0.06), Vector3(0, y0 + th - 0.005, 0), Color(0.75, 0.9, 1.0))
	var fish := func(root: Node3D) -> void:
		var mi := fish_school_node("aquarium_fish", 6, Vector3(0.45, 0.12, 0.12), 1.0, 11)
		mi.position = Vector3(0, y0 + 0.24, 0)
		mi.set("radius", Vector3(0.1, 0.04, 0.03))
		root.add_child(mi)
		mi.owner = root
	return save_prop("aquarium", k, [[Vector3(1.22, 1.35, 0.46), Vector3(0, 0.675, 0)]], fish)


## A merged school of small fish with the SwimmingSchool script.
static func fish_school_node(mesh_name: String, count: int, spread: Vector3, size: float, seed_value: int) -> MeshInstance3D:
	var fk := HomeMeshKit.new()
	var fr := _rng(seed_value)
	var colors := [Color(1.0, 0.5, 0.1), Color(1.0, 0.85, 0.2), Color(0.95, 0.3, 0.3), Color(0.3, 0.6, 1.0),
			Color(1.0, 0.6, 0.2), Color(0.95, 0.95, 0.9), Color(0.95, 0.45, 0.15), Color(0.9, 0.9, 0.85)]
	for i in count:
		var p := Vector3(fr.randf_range(-spread.x, spread.x), fr.randf_range(-spread.y, spread.y), fr.randf_range(-spread.z, spread.z))
		fk.push_at(p, fr.randf_range(0.0, 360.0))
		var c: Color = colors[i % colors.size()]
		fk.sphere(pal.gloss, Vector3.ZERO, Vector3(0.012, 0.022, 0.04) * size, c, 8, 5)
		fk.tri(pal.gloss, Vector3(0, 0, -0.035) * size, Vector3(0, 0.022, -0.065) * size, Vector3(0, -0.022, -0.065) * size, c)
		fk.tri(pal.gloss, Vector3(0, 0, -0.035) * size, Vector3(0, -0.022, -0.065) * size, Vector3(0, 0.022, -0.065) * size, c)
		fk.pop()
	var mi := MeshInstance3D.new()
	mi.name = "FishSchool"
	mi.mesh = save_mesh(fk.commit(), mesh_name)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_script(load("res://scripts/world/swimming_school.gd"))
	return mi


static func floor_lamp() -> PackedScene:
	var k := HomeMeshKit.new()
	k.cyl(pal.metal, 0.16, 0.14, 0.03, Vector3.ZERO, Color(0.25, 0.2, 0.15), 14)
	k.cyl(pal.metal, 0.015, 0.015, 1.4, Vector3(0, 0.03, 0), Color(0.3, 0.24, 0.16), 8)
	k.sphere(pal.glow, Vector3(0, 1.42, 0), Vector3(0.06, 0.06, 0.06), WARM_LIGHT, 8, 4)
	k.cyl(pal.fabric, 0.22, 0.15, 0.3, Vector3(0, 1.3, 0), Color(1.0, 0.9, 0.7), 16, Vector3.ZERO, false)
	return save_prop("floor_lamp", k, [[Vector3(0.3, 1.6, 0.3), Vector3(0, 0.8, 0)]])


static func speaker() -> PackedScene:
	var k := HomeMeshKit.new()
	k.box(pal.gloss, Vector3(0.28, 0.95, 0.3), Vector3(0, 0.475, 0), Color(0.12, 0.1, 0.09))
	for y in [0.25, 0.55]:
		k.cyl(pal.paint, 0.1, 0.1, 0.02, Vector3(0, y, 0.15), Color(0.2, 0.2, 0.22), 14, Vector3(90, 0, 0))
		k.cyl(pal.paint, 0.04, 0.04, 0.025, Vector3(0, y, 0.15), Color(0.32, 0.32, 0.34), 10, Vector3(90, 0, 0))
	k.cyl(pal.paint, 0.035, 0.035, 0.02, Vector3(0, 0.8, 0.15), Color(0.3, 0.3, 0.3), 10, Vector3(90, 0, 0))
	return save_prop("speaker", k, [[Vector3(0.28, 0.95, 0.3), Vector3(0, 0.475, 0)]])


static func armchair() -> PackedScene:
	var k := HomeMeshKit.new()
	var leather := Color(0.45, 0.28, 0.17)
	k.box(pal.fabric, Vector3(0.9, 0.28, 0.85), Vector3(0, 0.24, 0), leather)
	k.box(pal.fabric, Vector3(0.62, 0.14, 0.62), Vector3(0, 0.45, 0.08), leather.lightened(0.06))
	k.box(pal.fabric, Vector3(0.9, 0.48, 0.2), Vector3(0, 0.6, -0.33), leather)
	for x in [-0.37, 0.37]:
		k.box(pal.fabric, Vector3(0.16, 0.26, 0.85), Vector3(x, 0.5, 0), leather)
	for x in [-0.4, 0.4]:
		for z in [-0.36, 0.36]:
			k.box(pal.wood, Vector3(0.05, 0.1, 0.05), Vector3(x, 0.05, z), WOOD_DARK)
	k.box(pal.fabric, Vector3(0.34, 0.3, 0.1), Vector3(0, 0.66, -0.2), CREAM, Vector3(-12, 0, 0))
	return save_prop("armchair", k, [[Vector3(0.9, 0.85, 0.85), Vector3(0, 0.42, 0)]])


# --- bathroom -------------------------------------------------------------------

static func toilet() -> PackedScene:
	var k := HomeMeshKit.new()
	k.cyl(pal.gloss, 0.14, 0.2, 0.36, Vector3(0, 0, 0.05), WHITE, 16)
	k.sphere(pal.gloss, Vector3(0, 0.37, 0.07), Vector3(0.2, 0.04, 0.25), WHITE, 14, 5)
	k.sphere(pal.gloss, Vector3(0, 0.395, 0.07), Vector3(0.18, 0.02, 0.23), Color(0.98, 0.98, 0.98), 14, 4)
	k.box(pal.gloss, Vector3(0.38, 0.38, 0.17), Vector3(0, 0.55, -0.22), WHITE)
	k.box(pal.gloss, Vector3(0.4, 0.04, 0.19), Vector3(0, 0.75, -0.22), WHITE)
	k.box(pal.metal, Vector3(0.06, 0.02, 0.03), Vector3(0.12, 0.7, -0.13), CHROME)
	return save_prop("toilet", k, [[Vector3(0.42, 0.78, 0.62), Vector3(0, 0.39, -0.05)]])


static func wastafel() -> PackedScene:
	var k := HomeMeshKit.new()
	k.box(pal.wood, Vector3(0.6, 0.78, 0.42), Vector3(0, 0.39, 0), WOOD_MED)
	k.box(pal.wood, Vector3(0.27, 0.6, 0.02), Vector3(-0.14, 0.4, 0.215), WOOD_MED.lightened(0.08))
	k.box(pal.wood, Vector3(0.27, 0.6, 0.02), Vector3(0.14, 0.4, 0.215), WOOD_MED.lightened(0.08))
	k.box(pal.gloss, Vector3(0.62, 0.06, 0.45), Vector3(0, 0.81, 0), WHITE)
	k.cyl(pal.gloss, 0.17, 0.2, 0.02, Vector3(0, 0.84, 0.02), Color(0.86, 0.88, 0.9), 16)
	k.cyl(pal.metal, 0.015, 0.015, 0.18, Vector3(0, 0.84, -0.16), CHROME, 8)
	k.rod(pal.metal, Vector3(0, 1.0, -0.16), Vector3(0, 1.0, -0.04), 0.012, CHROME)
	k.cyl(pal.gloss, 0.025, 0.025, 0.12, Vector3(0.2, 0.84, -0.14), Color(0.3, 0.7, 0.5), 8)
	return save_prop("wastafel", k, [[Vector3(0.62, 0.85, 0.45), Vector3(0, 0.425, 0)]])


static func bak_mandi() -> PackedScene:
	var k := HomeMeshKit.new()
	var tile := pal.bath_wall_tile
	k.box(tile, Vector3(0.8, 0.72, 0.08), Vector3(0, 0.36, 0.31))
	k.box(tile, Vector3(0.8, 0.72, 0.08), Vector3(0, 0.36, -0.31))
	k.box(tile, Vector3(0.08, 0.72, 0.54), Vector3(-0.36, 0.36, 0))
	k.box(tile, Vector3(0.08, 0.72, 0.54), Vector3(0.36, 0.36, 0))
	k.box(pal.gloss, Vector3(0.84, 0.03, 0.74), Vector3(0, 0.735, 0), Color(0.82, 0.88, 0.9))
	k.box(pal.tank_water, Vector3(0.64, 0.02, 0.54), Vector3(0, 0.62, 0))
	k.box(pal.gloss, Vector3(0.64, 0.02, 0.54), Vector3(0, 0.1, 0), Color(0.55, 0.75, 0.85))
	# Gayung (dipper) on the rim, a bucket and a tap.
	k.cyl(pal.gloss, 0.07, 0.08, 0.1, Vector3(0.22, 0.75, 0.28), Color(0.2, 0.55, 0.9), 12)
	k.rod(pal.gloss, Vector3(0.22, 0.8, 0.2), Vector3(0.22, 0.83, 0.02), 0.015, Color(0.2, 0.55, 0.9))
	k.cyl(pal.gloss, 0.13, 0.15, 0.28, Vector3(0.62, 0, 0.18), Color(0.2, 0.45, 0.85), 14)
	k.cyl(pal.metal, 0.012, 0.012, 0.25, Vector3(-0.2, 0.75, -0.33), CHROME, 8)
	k.rod(pal.metal, Vector3(-0.2, 0.98, -0.33), Vector3(-0.2, 0.98, -0.2), 0.012, CHROME)
	return save_prop("bak_mandi", k, [[Vector3(0.84, 0.76, 0.74), Vector3(0, 0.38, 0)],
			[Vector3(0.3, 0.3, 0.3), Vector3(0.62, 0.15, 0.18)]])


# --- kitchen -------------------------------------------------------------------

static func kitchen_extras() -> PackedScene:
	## Rice cooker, a pot and snack jars (toples), dressed onto a counter.
	var k := HomeMeshKit.new()
	k.cyl(pal.gloss, 0.14, 0.13, 0.2, Vector3(-0.3, 0.9, -0.05), WHITE, 14)
	k.sphere(pal.gloss, Vector3(-0.3, 1.1, -0.05), Vector3(0.13, 0.05, 0.13), Color(0.85, 0.85, 0.85), 12, 4)
	k.box(pal.gloss, Vector3(0.06, 0.03, 0.02), Vector3(-0.3, 1.0, 0.09), Color(0.9, 0.3, 0.2))
	k.cyl(pal.metal, 0.12, 0.12, 0.13, Vector3(0.25, 0.9, -0.08), Color(0.75, 0.75, 0.78), 14)
	k.rod(pal.metal, Vector3(0.37, 1.0, -0.08), Vector3(0.5, 1.0, -0.08), 0.012, BLACK)
	k.cyl(pal.gloss, 0.08, 0.06, 0.03, Vector3(0.25, 1.03, -0.08), Color(0.2, 0.2, 0.2), 12)
	var lids := [Color(0.9, 0.3, 0.3), Color(0.3, 0.6, 0.9), Color(0.95, 0.8, 0.2)]
	for i in 3:
		k.cyl(pal.glass, 0.05, 0.05, 0.14, Vector3(i * 0.11 - 0.05, 0.9, -0.2), Color.WHITE, 10)
		k.cyl(pal.gloss, 0.052, 0.052, 0.02, Vector3(i * 0.11 - 0.05, 1.04, -0.2), lids[i], 10)
	return save_prop("kitchen_extras", k, [], Callable(), false)


static func lpg_tank() -> PackedScene:
	var k := HomeMeshKit.new()
	k.cyl(pal.gloss, 0.13, 0.13, 0.32, Vector3(0, 0.02, 0), Color(0.3, 0.6, 0.25), 14)
	k.sphere(pal.gloss, Vector3(0, 0.34, 0), Vector3(0.13, 0.06, 0.13), Color(0.3, 0.6, 0.25), 14, 4)
	k.cyl(pal.metal, 0.03, 0.03, 0.06, Vector3(0, 0.38, 0), CHROME, 8)
	k.cyl(pal.metal, 0.14, 0.14, 0.03, Vector3(0, 0, 0), Color(0.25, 0.4, 0.2), 14)
	return save_prop("lpg_tank", k, [[Vector3(0.28, 0.44, 0.28), Vector3(0, 0.22, 0)]])


# --- terrace, carport, garden -------------------------------------------------------

static func motorbike(name: String, body: Color) -> PackedScene:
	var k := HomeMeshKit.new()
	var dark := Color(0.08, 0.08, 0.09)
	for z in [0.66, -0.62]:
		k.rod(pal.paint, Vector3(-0.055, 0.24, z), Vector3(0.055, 0.24, z), 0.24, dark, 16)
		k.rod(pal.metal, Vector3(-0.06, 0.24, z), Vector3(0.06, 0.24, z), 0.13, CHROME, 12)
	# Floorboard, rear body with seat, front leg shield, fender, handlebar.
	k.box(pal.gloss, Vector3(0.34, 0.07, 0.5), Vector3(0, 0.34, 0.12), dark)
	k.box(pal.gloss, Vector3(0.36, 0.34, 0.78), Vector3(0, 0.56, -0.38), body)
	k.sphere(pal.gloss, Vector3(0, 0.6, -0.76), Vector3(0.18, 0.17, 0.12), body, 10, 6)
	k.box(pal.fabric, Vector3(0.3, 0.1, 0.72), Vector3(0, 0.78, -0.33), dark)
	k.box(pal.gloss, Vector3(0.4, 0.78, 0.12), Vector3(0, 0.67, 0.42), body, Vector3(-14, 0, 0))
	k.box(pal.gloss, Vector3(0.2, 0.1, 0.42), Vector3(0, 0.5, 0.66), body)
	k.beam(pal.metal, Vector3(0, 0.3, 0.66), Vector3(0, 0.98, 0.5), 0.04, CHROME)
	k.box(pal.gloss, Vector3(0.36, 0.17, 0.2), Vector3(0, 1.0, 0.5), body)
	k.box(pal.glow, Vector3(0.16, 0.07, 0.01), Vector3(0, 0.98, 0.605), Color(1.0, 0.96, 0.85))
	k.rod(pal.metal, Vector3(-0.36, 1.06, 0.46), Vector3(0.36, 1.06, 0.46), 0.014, CHROME)
	for x in [-0.33, 0.33]:
		k.rod(pal.paint, Vector3(x, 1.06, 0.46), Vector3(x * 1.15, 1.06, 0.46), 0.02, dark)
		k.beam(pal.metal, Vector3(x * 0.6, 1.08, 0.46), Vector3(x * 0.75, 1.3, 0.42), 0.012, dark)
		k.sphere(pal.gloss, Vector3(x * 0.75, 1.32, 0.42), Vector3(0.05, 0.035, 0.015), dark, 8, 4)
	k.box(pal.glow, Vector3(0.14, 0.05, 0.01), Vector3(0, 0.62, -0.88), Color(0.9, 0.1, 0.1))
	k.rod(pal.metal, Vector3(0.16, 0.3, -0.25), Vector3(0.16, 0.36, -0.85), 0.045, Color(0.45, 0.45, 0.47))
	k.box(pal.paint, Vector3(0.22, 0.08, 0.01), Vector3(0, 0.45, -0.86), dark)
	return save_prop(name, k, [[Vector3(0.6, 1.1, 1.85), Vector3(0, 0.55, 0)]])


static func bird_cage() -> PackedScene:
	var k := HomeMeshKit.new()
	var pole := Color(0.15, 0.13, 0.12)
	k.cyl(pal.stone, 0.22, 0.2, 0.08, Vector3.ZERO, Color(0.5, 0.5, 0.5), 14)
	k.cyl(pal.metal, 0.025, 0.025, 2.2, Vector3(0, 0.08, 0), pole, 8)
	var pts := [Vector3(0, 2.26, 0), Vector3(0.12, 2.34, 0), Vector3(0.28, 2.36, 0), Vector3(0.42, 2.3, 0)]
	for i in pts.size() - 1:
		k.beam(pal.metal, pts[i], pts[i + 1], 0.03, pole)
	k.beam(pal.metal, Vector3(0.42, 2.3, 0), Vector3(0.42, 1.92, 0), 0.01, pole)
	# Cage: tray, rings, bars, dome, perch and a bird.
	var c := Vector3(0.42, 1.25, 0)
	k.cyl(pal.wood, 0.2, 0.2, 0.05, c, WOOD_DARK, 16)
	for y in [0.05, 0.35, 0.58]:
		k.cyl(pal.wood, 0.195, 0.195, 0.015, c + Vector3(0, y, 0), WOOD_MED, 16, Vector3.ZERO, false)
	var bars := 16
	for i in bars:
		var a: float = TAU * i / bars
		var off := Vector3(sin(a) * 0.19, 0, cos(a) * 0.19)
		k.beam(pal.wood, c + off + Vector3(0, 0.05, 0), c + off + Vector3(0, 0.58, 0), 0.008, WOOD_LIGHT)
		k.beam(pal.wood, c + off + Vector3(0, 0.58, 0), c + Vector3(0, 0.67, 0), 0.008, WOOD_LIGHT)
	k.sphere(pal.wood, c + Vector3(0, 0.68, 0), Vector3(0.025, 0.025, 0.025), WOOD_DARK, 6, 4)
	k.rod(pal.wood, c + Vector3(-0.17, 0.22, 0), c + Vector3(0.17, 0.22, 0), 0.008, WOOD_LIGHT)
	var bird := Color(0.55, 0.7, 0.2)
	k.sphere(pal.paint, c + Vector3(0, 0.27, 0), Vector3(0.035, 0.045, 0.06), bird, 8, 5)
	k.sphere(pal.paint, c + Vector3(0, 0.32, 0.04), Vector3(0.03, 0.03, 0.03), bird.lightened(0.2), 8, 5)
	k.box(pal.paint, Vector3(0.012, 0.01, 0.02), c + Vector3(0, 0.32, 0.075), Color(0.95, 0.6, 0.1))
	k.box(pal.paint, Vector3(0.03, 0.01, 0.07), c + Vector3(0, 0.25, -0.07), bird.darkened(0.3), Vector3(-25, 0, 0))
	return save_prop("bird_cage", k, [[Vector3(0.4, 2.3, 0.4), Vector3(0, 1.15, 0)]])


static func terrace_set() -> PackedScene:
	## Two wooden armchairs (kursi teras) and a low table with tea.
	var k := HomeMeshKit.new()
	var w := pal.wood
	for side in [-1.0, 1.0]:
		k.push_at(Vector3(side * 0.62, 0, 0), -side * 20.0)
		k.box(w, Vector3(0.56, 0.05, 0.52), Vector3(0, 0.42, 0), WOOD_MED)
		for x in [-0.25, 0.25]:
			for z in [-0.22, 0.22]:
				k.box(w, Vector3(0.05, 0.42, 0.05), Vector3(x, 0.21, z), WOOD_MED)
			k.box(w, Vector3(0.05, 0.05, 0.56), Vector3(x, 0.64, 0), WOOD_MED)
			k.box(w, Vector3(0.05, 0.22, 0.05), Vector3(x, 0.53, 0.24), WOOD_MED)
		k.box(w, Vector3(0.56, 0.5, 0.04), Vector3(0, 0.72, -0.26), WOOD_MED, Vector3(-8, 0, 0))
		for i in 4:
			k.box(w, Vector3(0.04, 0.4, 0.045), Vector3(-0.18 + i * 0.12, 0.72, -0.255), WOOD_DARK, Vector3(-8, 0, 0))
		k.box(pal.fabric, Vector3(0.46, 0.05, 0.44), Vector3(0, 0.47, 0.02), Color(0.75, 0.35, 0.25))
		k.pop()
	k.box(w, Vector3(0.5, 0.04, 0.5), Vector3(0, 0.45, 0.05), WOOD_DARK)
	for x in [-0.21, 0.21]:
		for z in [-0.16, 0.26]:
			k.box(w, Vector3(0.04, 0.44, 0.04), Vector3(x, 0.22, z), WOOD_DARK)
	k.box(w, Vector3(0.46, 0.02, 0.46), Vector3(0, 0.12, 0.05), WOOD_DARK)
	# Teapot, two glasses of tea, a plate of fried snacks (gorengan).
	k.sphere(pal.gloss, Vector3(-0.08, 0.53, 0.05), Vector3(0.07, 0.06, 0.07), WHITE, 10, 6)
	k.beam(pal.gloss, Vector3(-0.02, 0.53, 0.05), Vector3(0.04, 0.58, 0.05), 0.015, WHITE)
	for x in [0.1, 0.17]:
		k.cyl(pal.glass, 0.025, 0.03, 0.08, Vector3(x, 0.47, 0.14), Color.WHITE, 10)
		k.cyl(pal.paint, 0.024, 0.028, 0.06, Vector3(x, 0.47, 0.14), Color(0.55, 0.25, 0.08), 10)
	k.cyl(pal.gloss, 0.09, 0.09, 0.015, Vector3(0.05, 0.47, -0.08), WHITE, 14)
	for i in 4:
		k.sphere(pal.paint, Vector3(0.02 + (i % 2) * 0.06, 0.495, -0.1 + (i / 2) * 0.05), Vector3(0.03, 0.015, 0.02), Color(0.8, 0.55, 0.2), 6, 4)
	return save_prop("terrace_set", k, [[Vector3(1.9, 0.9, 0.7), Vector3(0, 0.45, 0)]])


static func storage_shelf() -> PackedScene:
	var k := HomeMeshKit.new()
	var steel := Color(0.55, 0.57, 0.6)
	for x in [-0.58, 0.58]:
		for z in [-0.2, 0.2]:
			k.box(pal.metal, Vector3(0.035, 1.8, 0.035), Vector3(x, 0.9, z), steel)
	var levels := [0.15, 0.6, 1.05, 1.5]
	for y in levels:
		k.box(pal.metal, Vector3(1.2, 0.025, 0.44), Vector3(0, y, 0), steel)
	var r := _rng(3)
	for y in levels:
		var x := -0.55
		while x < 0.4:
			var bw: float = r.randf_range(0.22, 0.4)
			var bh: float = r.randf_range(0.16, 0.34)
			if r.randf() < 0.7:
				k.box(pal.paint, Vector3(bw, bh, 0.36), Vector3(x + bw * 0.5, y + 0.0125 + bh * 0.5, 0.0),
						Color(0.72, 0.55, 0.36).darkened(r.randf_range(0.0, 0.2)))
			else:
				k.cyl(pal.gloss, 0.09, 0.09, 0.2, Vector3(x + 0.1, y + 0.0125, 0.0), Color.from_hsv(r.randf(), 0.6, 0.8), 12)
				bw = 0.2
			x += bw + 0.04
	k.sphere(pal.gloss, Vector3(0.3, 1.66, 0), Vector3(0.13, 0.13, 0.15), Color(0.85, 0.15, 0.12), 12, 6)
	return save_prop("storage_shelf", k, [[Vector3(1.22, 1.8, 0.46), Vector3(0, 0.9, 0)]])


static func trellis_garden() -> PackedScene:
	## A raised vegetable bed under a bamboo para-para with climbing beans,
	## chillies and tomatoes, and a watering can. 3.0 x 1.2 m.
	var k := HomeMeshKit.new()
	var w := pal.wood
	var plank := WOOD_LIGHT.darkened(0.15)
	k.box(w, Vector3(3.0, 0.3, 0.06), Vector3(0, 0.15, 0.6), plank)
	k.box(w, Vector3(3.0, 0.3, 0.06), Vector3(0, 0.15, -0.6), plank)
	k.box(w, Vector3(0.06, 0.3, 1.2), Vector3(1.5, 0.15, 0), plank)
	k.box(w, Vector3(0.06, 0.3, 1.2), Vector3(-1.5, 0.15, 0), plank)
	k.box(pal.soil, Vector3(2.94, 0.26, 1.14), Vector3(0, 0.13, 0))
	var posts: Array[Vector3] = []
	for x in [-1.4, -0.47, 0.47, 1.4]:
		for z in [-0.5, 0.5]:
			posts.append(Vector3(x, 0, z))
			k.cyl(w, 0.025, 0.022, 1.9, Vector3(x, 0.25, z), BAMBOO, 8)
	for z in [-0.5, 0.5]:
		k.rod(w, Vector3(-1.45, 2.1, z), Vector3(1.45, 2.1, z), 0.022, BAMBOO)
	for x in [-1.4, -0.47, 0.47, 1.4]:
		k.rod(w, Vector3(x, 2.12, -0.55), Vector3(x, 2.12, 0.55), 0.02, BAMBOO)
	for i in 7:
		var bx: float = -1.35 + i * 0.45
		k.rod(w, Vector3(bx, 2.15, -0.55), Vector3(bx, 2.15, 0.55), 0.012, BAMBOO.darkened(0.1))
	var r := _rng(17)
	for p in posts:
		var y := 0.3
		while y < 2.05:
			k.sphere(pal.foliage, p + Vector3(r.randf_range(-0.07, 0.07), y, r.randf_range(-0.07, 0.07)),
					Vector3(0.11, 0.09, 0.11) * r.randf_range(0.8, 1.3), LEAF if r.randf() < 0.5 else LEAF_LIGHT, 7, 4)
			y += r.randf_range(0.14, 0.22)
	for i in 34:
		var top := Vector3(r.randf_range(-1.45, 1.45), 2.18 + r.randf_range(-0.03, 0.06), r.randf_range(-0.55, 0.55))
		k.sphere(pal.foliage, top, Vector3(0.18, 0.07, 0.16) * r.randf_range(0.8, 1.4), LEAF if r.randf() < 0.6 else LEAF_LIGHT, 7, 4)
		if r.randf() < 0.45:
			k.box(pal.foliage, Vector3(0.012, 0.22, 0.012), top + Vector3(0, -0.15, 0), Color(0.45, 0.65, 0.2))
	for i in 12:
		var p := Vector3(-1.3 + (i % 6) * 0.52, 0.26, -0.28 if i < 6 else 0.28)
		k.sphere(pal.foliage, p + Vector3(0, 0.14, 0), Vector3(0.17, 0.15, 0.17), LEAF_DARK if i % 2 == 0 else LEAF, 8, 5)
		for j in 3:
			var fruit: Color = Color(0.85, 0.12, 0.08) if i % 3 != 0 else Color(0.95, 0.45, 0.1)
			k.sphere(pal.gloss, p + Vector3(r.randf_range(-0.12, 0.12), r.randf_range(0.08, 0.24), r.randf_range(-0.12, 0.12)),
					Vector3(0.025, 0.025, 0.025), fruit, 6, 4)
	var can := Vector3(1.75, 0, 0.45)
	k.cyl(pal.gloss, 0.1, 0.09, 0.22, can, Color(0.2, 0.6, 0.3), 12)
	k.beam(pal.gloss, can + Vector3(0.05, 0.08, 0), can + Vector3(0.24, 0.26, 0), 0.025, Color(0.2, 0.6, 0.3))
	k.rod(pal.gloss, can + Vector3(-0.08, 0.26, 0), can + Vector3(0.06, 0.26, 0), 0.012, Color(0.2, 0.6, 0.3))
	return save_prop("trellis_garden", k, [[Vector3(3.0, 0.3, 1.2), Vector3(0, 0.15, 0)],
			[Vector3(0.25, 0.3, 0.25), Vector3(1.75, 0.15, 0.45)]])


static func saung() -> PackedScene:
	## Wooden gazebo (saung) by the pond: a low deck, four posts, a hip roof
	## (separate "Roof" node that HomeCutaway hides when Bapak is under it)
	## and a low table with floor cushions (lesehan). Deck 4.0 x 3.4 m,
	## open on its east side.
	var k := HomeMeshKit.new()
	var w := pal.wood
	var deck_y := 0.06
	for i in 17:
		var z: float = -1.6 + i * 0.2
		k.box(w, Vector3(4.0, deck_y, 0.19), Vector3(0, deck_y * 0.5, z), WOOD_MED.darkened(0.05 * (i % 3)))
	for x in [-1.85, 1.85]:
		for z in [-1.55, 1.55]:
			k.box(w, Vector3(0.14, 2.45, 0.14), Vector3(x, deck_y + 1.22, z), WOOD_DARK)
	for z in [-1.55, 1.55]:
		k.box(w, Vector3(3.7, 0.06, 0.06), Vector3(-0.15, 0.62, z), WOOD_DARK)
		for i in 8:
			k.box(w, Vector3(0.04, 0.56, 0.04), Vector3(-1.75 + i * 0.4, 0.34, z), WOOD_DARK)
	k.box(w, Vector3(0.06, 0.06, 3.1), Vector3(-1.85, 0.62, 0), WOOD_DARK)
	for i in 8:
		k.box(w, Vector3(0.04, 0.56, 0.04), Vector3(-1.85, 0.34, -1.4 + i * 0.4), WOOD_DARK)
	k.box(w, Vector3(1.0, 0.04, 0.6), Vector3(-0.2, 0.36, 0), WOOD_DARK)
	for x in [-0.62, 0.22]:
		for z in [-0.24, 0.24]:
			k.box(w, Vector3(0.05, 0.3, 0.05), Vector3(x, 0.21, z), WOOD_DARK)
	k.box(pal.fabric, Vector3(0.5, 0.08, 0.5), Vector3(-0.2, 0.1, 0.65), Color(0.75, 0.35, 0.25))
	k.box(pal.fabric, Vector3(0.5, 0.08, 0.5), Vector3(-0.2, 0.1, -0.65), Color(0.85, 0.7, 0.3))
	k.box(pal.fabric, Vector3(0.5, 0.08, 0.5), Vector3(0.65, 0.1, 0.0), Color(0.3, 0.5, 0.4))
	k.cyl(pal.gloss, 0.06, 0.05, 0.1, Vector3(-0.2, 0.38, 0), WHITE, 10)
	k.beam(pal.gloss, Vector3(1.75, deck_y, 1.42), Vector3(1.6, 2.1, 1.3), 0.018, Color(0.15, 0.15, 0.15))
	var roof := func(root: Node3D) -> void:
		var rk := HomeMeshKit.new()
		rk.box(pal.wood, Vector3(4.0, 0.1, 0.1), Vector3(0, 2.52, -1.55), WOOD_DARK)
		rk.box(pal.wood, Vector3(4.0, 0.1, 0.1), Vector3(0, 2.52, 1.55), WOOD_DARK)
		rk.box(pal.wood, Vector3(0.1, 0.1, 3.2), Vector3(-1.85, 2.52, 0), WOOD_DARK)
		rk.box(pal.wood, Vector3(0.1, 0.1, 3.2), Vector3(1.85, 2.52, 0), WOOD_DARK)
		rk.hip_roof(pal.roof_tile, -2.4, -2.05, 2.4, 2.05, 2.56, 1.15, Color(0.42, 0.3, 0.22))
		var mi := MeshInstance3D.new()
		mi.name = "Roof"
		mi.mesh = save_mesh(rk.commit(), "saung_roof")
		mi.add_to_group(&"no_merge", true)   # HomeCutaway hides it
		root.add_child(mi)
		mi.owner = root
	return save_prop("saung", k, [[Vector3(4.0, deck_y, 3.4), Vector3(0, deck_y * 0.5, 0)],
			[Vector3(3.8, 1.0, 0.1), Vector3(-0.1, 0.5, -1.6)], [Vector3(3.8, 1.0, 0.1), Vector3(-0.1, 0.5, 1.6)],
			[Vector3(0.1, 1.0, 3.2), Vector3(-1.88, 0.5, 0)]], roof)


static func street_lamp() -> PackedScene:
	var k := HomeMeshKit.new()
	var grey := Color(0.42, 0.44, 0.46)
	k.cyl(pal.stone, 0.18, 0.16, 0.3, Vector3.ZERO, Color(0.6, 0.6, 0.58), 10)
	k.cyl(pal.metal, 0.07, 0.05, 6.2, Vector3(0, 0.3, 0), grey, 10)
	k.beam(pal.metal, Vector3(0, 6.3, 0), Vector3(-0.3, 6.6, 0), 0.05, grey)
	k.beam(pal.metal, Vector3(-0.3, 6.6, 0), Vector3(-1.4, 6.65, 0), 0.05, grey)
	k.box(pal.metal, Vector3(0.5, 0.1, 0.24), Vector3(-1.5, 6.6, 0), grey)
	k.box(pal.glow, Vector3(0.42, 0.02, 0.18), Vector3(-1.5, 6.54, 0), Color(1.0, 0.92, 0.75))
	return save_prop("street_lamp", k, [[Vector3(0.3, 2.0, 0.3), Vector3(0, 1.0, 0)]])


static func power_pole() -> PackedScene:
	var k := HomeMeshKit.new()
	k.cyl(pal.stone, 0.15, 0.1, 8.5, Vector3.ZERO, Color(0.66, 0.65, 0.62), 10)
	k.box(pal.metal, Vector3(0.08, 0.08, 1.6), Vector3(0, 7.9, 0), Color(0.3, 0.3, 0.3))
	k.box(pal.metal, Vector3(0.08, 0.08, 1.2), Vector3(0, 7.3, 0), Color(0.3, 0.3, 0.3))
	for z in [-0.7, -0.25, 0.25, 0.7]:
		k.cyl(pal.gloss, 0.03, 0.03, 0.1, Vector3(0, 7.94, z), Color(0.85, 0.85, 0.8), 6)
	k.box(pal.gloss, Vector3(0.3, 0.4, 0.3), Vector3(0.25, 6.6, 0), Color(0.5, 0.52, 0.5))
	k.box(pal.paint, Vector3(0.32, 0.6, 0.02), Vector3(0, 2.2, 0.16), Color(0.95, 0.8, 0.1))
	return save_prop("power_pole", k, [[Vector3(0.3, 2.0, 0.3), Vector3(0, 1.0, 0)]])


static func garden_lamp() -> PackedScene:
	var k := HomeMeshKit.new()
	k.cyl(pal.metal, 0.08, 0.06, 0.1, Vector3.ZERO, IRON, 8)
	k.cyl(pal.metal, 0.03, 0.03, 1.4, Vector3(0, 0.1, 0), IRON, 8)
	k.box(pal.metal, Vector3(0.2, 0.03, 0.2), Vector3(0, 1.5, 0), IRON)
	k.box(pal.glow, Vector3(0.14, 0.2, 0.14), Vector3(0, 1.62, 0), WARM_LIGHT)
	k.cyl(pal.metal, 0.15, 0.02, 0.12, Vector3(0, 1.72, 0), IRON, 4, Vector3(0, 45, 0))
	return save_prop("garden_lamp", k, [[Vector3(0.18, 1.6, 0.18), Vector3(0, 0.8, 0)]])
