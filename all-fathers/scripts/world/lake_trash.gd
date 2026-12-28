class_name LakeTrash
extends Node3D
## Everyday litter in the lake (0.6.1): plastic bottles, kresek bags, a soggy
## cardboard flap, sandal jepit, a toy duck, a styrofoam food box, snack
## wrappers, plastic cups, cans. Environmental storytelling - quiet and
## believable, not a joke: most of the lake is clean, and the litter gathers
## where it really does - against the jetty posts, in the reeds and lily
## corners, around water plants and on the bottom below the jetty.
##
## Decoration only: no collision, no physics, fish ignore it, it cannot be
## hooked. Cheap on phones: one shared low-poly mesh and one MultiMesh per
## kind (about a dozen draw calls in all, no shadows); floating pieces bob,
## drift and turn by updating a few transforms per frame.

## Kinds of litter (each one mesh).
enum Kind { BOTTLE, CUP, CAN, BAG, CARDBOARD, SANDAL, DUCK, BALL, STYROFOAM, WRAPPER }
const KIND_NAMES := ["bottle", "cup", "can", "bag", "cardboard", "sandal", "duck", "ball", "styrofoam", "wrapper"]
## Where a piece is.
enum Place { FLOATING, SUSPENDED, LAKEBED }

@export var environment: UnderwaterEnvironment
@export var water_height: float = 0.0
@export var random_seed: int = 7
@export_group("Amounts")
## Floating pieces gathered against the jetty.
@export var dock_floating: int = 7
## Pieces on the bottom under and beside the jetty.
@export var dock_bed: int = 8
## Floating pieces in each dirty corner (reeds, lily pads).
@export var corner_floating: int = 4
## Pieces on the bottom around water plants.
@export var plant_bed: int = 10
## Plastic bags hanging under the surface.
@export var suspended_bags: int = 3
## Lone pieces anywhere (keeps "clean" areas from looking spotless-fake).
@export var scattered: int = 5
## Dirty corners: (x, z, radius). Everywhere else stays clean.
@export var dirty_corners: Array[Vector3] = [Vector3(-9.0, -6.0, 3.5), Vector3(8.5, -13.0, 3.0), Vector3(-5.5, -24.0, 3.0)]
## Floating litter is kept out of this box around the casting lane
## (|x| < x, z between y and z), so it never crowds the float.
@export var keep_clear: Vector3 = Vector3(2.6, -28.0, -1.6)
@export_group("Motion")
@export var bob_height: float = 0.012
@export var drift_radius: float = 0.25
@export var drift_speed: float = 0.05
@export var turn_speed: float = 0.06
@export_group("Rendering")
## Beyond this distance from the camera the litter is not drawn (m).
@export var draw_distance: float = 60.0

## For tests: counts per place.
var counts := {"floating": 0, "suspended": 0, "lakebed": 0}

var _rng := RandomNumberGenerator.new()
var _meshes: Array[Mesh] = []
var _multimeshes: Array[MultiMesh] = []
var _mmis: Array[MultiMeshInstance3D] = []
var _items: Array[Dictionary] = []  # {kind, place, anchor, basis, color, phase, kick, kick_dir}
var _moving: Array[int] = []  # indices of floating / suspended items
var _opaque: StandardMaterial3D
var _clear: StandardMaterial3D
var _time: float = 0.0


func _ready() -> void:
	add_to_group("lake_trash")
	_rng.seed = random_seed
	_make_materials()
	_meshes = [_bottle_mesh(), _cup_mesh(), _can_mesh(), _bag_mesh(), _cardboard_mesh(), _sandal_mesh(),
			_duck_mesh(), _ball_mesh(), _styrofoam_mesh(), _wrapper_mesh()]
	_place_all()
	_build_instances()
	_update_moving(0.0)


func _process(delta: float) -> void:
	_time += delta
	_update_moving(delta)


## A splash nearby: floating litter bobs and is pushed outward a little.
func disturb(at: Vector3, strength: float) -> void:
	var reach: float = 0.8 + strength * 2.0
	for i in _moving:
		var it: Dictionary = _items[i]
		var off := Vector2(it["anchor"].x - at.x, it["anchor"].z - at.z)
		var d: float = off.length()
		if d < reach:
			var k: float = (1.0 - d / reach) * clampf(strength * 2.0, 0.3, 1.0)
			if k > it["kick"]:
				it["kick"] = k
				it["kick_dir"] = off.normalized() if d > 0.01 else Vector2.RIGHT


## For tests: world positions of the pieces in a place.
func get_positions(place: Place) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in _items.size():
		if _items[i]["place"] == place:
			out.append(_current_transform(i).origin)
	return out


## For tests: the anchor (rest point) of each moving piece, with its position.
func get_moving_state() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in _moving:
		out.append({"anchor": _items[i]["anchor"], "origin": _current_transform(i).origin,
				"basis": _current_transform(i).basis, "place": _items[i]["place"]})
	return out


## For tests: distinct meshes and materials used.
func get_shared_resources() -> Dictionary:
	var meshes := {}
	var mats := {}
	for mmi in _mmis:
		meshes[mmi.multimesh.mesh] = true
		mats[mmi.material_override] = true
	return {"meshes": meshes.size(), "materials": mats.size(), "draw_nodes": _mmis.size(), "pieces": _items.size()}


# ================================================================ placement
func _place_all() -> void:
	# Against the jetty: floating pieces caught by the posts and the lee of
	# the boards, and a drift of things on the bottom just below.
	for i in dock_floating:
		var side: float = -1.0 if _rng.randf() < 0.55 else 1.0
		var p := Vector2(side * _rng.randf_range(1.05, 2.4), _rng.randf_range(-1.5, 3.4))
		_add(_pick([Kind.BOTTLE, Kind.BOTTLE, Kind.STYROFOAM, Kind.WRAPPER, Kind.CUP, Kind.BAG, Kind.SANDAL, Kind.DUCK]), Place.FLOATING, p)
	for i in dock_bed:
		var p := Vector2(_rng.randf_range(-2.2, 2.0), _rng.randf_range(-1.6, 3.6))
		_add(_pick([Kind.BOTTLE, Kind.CAN, Kind.CAN, Kind.BAG, Kind.SANDAL, Kind.CUP, Kind.WRAPPER, Kind.CARDBOARD]), Place.LAKEBED, p)
	# Dirty corners: reeds and lily pads hold floating litter.
	for c in dirty_corners:
		for i in corner_floating:
			var a: float = _rng.randf() * TAU
			var r: float = sqrt(_rng.randf()) * c.z
			var p := Vector2(c.x + cos(a) * r, c.y + sin(a) * r)
			_add(_pick([Kind.BOTTLE, Kind.BAG, Kind.STYROFOAM, Kind.CUP, Kind.WRAPPER, Kind.BALL, Kind.CARDBOARD, Kind.SANDAL]), Place.FLOATING, p)
	# Around water plants on the bottom.
	var plants: Array[Vector3] = []
	if environment != null:
		plants = environment.get_plant_spots()
	if not plants.is_empty():
		var chosen: Array[Vector3] = []
		for i in mini(4, plants.size()):
			chosen.append(plants[_rng.randi() % plants.size()])
		for i in plant_bed:
			var c: Vector3 = chosen[i % chosen.size()]
			var a: float = _rng.randf() * TAU
			var r: float = _rng.randf_range(0.4, 1.6)
			_add(_pick([Kind.BOTTLE, Kind.CAN, Kind.BAG, Kind.SANDAL, Kind.CUP, Kind.WRAPPER]), Place.LAKEBED, Vector2(c.x + cos(a) * r, c.z + sin(a) * r))
	# Kresek bags drifting under the surface.
	for i in suspended_bags:
		var c: Vector3 = dirty_corners[i % dirty_corners.size()] if not dirty_corners.is_empty() else Vector3(-6.0, -10.0, 3.0)
		var p := Vector2(c.x + _rng.randf_range(-2.5, 2.5), c.y + _rng.randf_range(-2.5, 2.5))
		_add(Kind.BAG, Place.SUSPENDED, p)
	# A few lone pieces in the open lake.
	for i in scattered:
		var p := Vector2(_rng.randf_range(-14.0, 14.0), _rng.randf_range(-38.0, -4.0))
		var place: Place = Place.LAKEBED if _rng.randf() < 0.7 else Place.FLOATING
		_add(_pick([Kind.BOTTLE, Kind.CAN, Kind.SANDAL, Kind.BAG]), place, p)


func _pick(kinds: Array) -> Kind:
	return kinds[_rng.randi() % kinds.size()]


func _add(kind: Kind, place: Place, p: Vector2) -> void:
	if place != Place.LAKEBED and _in_keep_clear(p):
		p.x = signf(p.x if p.x != 0.0 else 1.0) * (keep_clear.x + _rng.randf_range(0.3, 1.2))
	var bed: float = environment.get_height(p.x, p.y) if environment != null else -2.0
	if place != Place.LAKEBED and bed > water_height - 0.25:
		return  # too shallow to float here (shore)
	var yaw: float = _rng.randf() * TAU
	var b := Basis(Vector3.UP, yaw)
	var y: float = water_height
	match place:
		Place.FLOATING:
			b = b * _float_pose(kind)
			y = water_height + _float_offset(kind)
		Place.SUSPENDED:
			# Hangs roughly upright, opening up, slowly turning.
			b = b * Basis(Vector3.RIGHT, _rng.randf_range(-0.5, 0.5)) * Basis(Vector3.FORWARD, _rng.randf_range(-0.4, 0.4))
			b = b.scaled(Vector3(1.25, 1.35, 1.6))
			y = _rng.randf_range(maxf(bed + 0.5, water_height - 0.9), water_height - 0.25)
		Place.LAKEBED:
			b = b * _bed_pose(kind)
			y = bed + _bed_offset(kind)
	var col: Color = _color_for(kind)
	if place == Place.LAKEBED:
		# Settled, silted, a little algae.
		col = col * Color(0.62, 0.68, 0.55)
	elif place == Place.SUSPENDED:
		col = col * Color(0.85, 0.9, 0.85)
	_items.append({"kind": kind, "place": place, "anchor": Vector3(p.x, y, p.y), "basis": b, "color": col,
			"phase": _rng.randf() * TAU, "kick": 0.0, "kick_dir": Vector2.RIGHT, "spin": _rng.randf_range(-1.0, 1.0)})
	counts[["floating", "suspended", "lakebed"][place]] += 1


func _in_keep_clear(p: Vector2) -> bool:
	return absf(p.x) < keep_clear.x and p.y > keep_clear.y and p.y < keep_clear.z


## Floating: bottles, cans and cups lie on their side; flat things lie flat.
func _float_pose(kind: Kind) -> Basis:
	match kind:
		Kind.BOTTLE, Kind.CUP, Kind.CAN:
			return Basis(Vector3.FORWARD, PI * 0.5 + _rng.randf_range(-0.12, 0.12))
		Kind.DUCK, Kind.STYROFOAM:
			return Basis(Vector3.RIGHT, _rng.randf_range(-0.08, 0.08))
		Kind.BAG:
			return Basis(Vector3.RIGHT, PI * 0.5 + _rng.randf_range(-0.1, 0.1)).scaled(Vector3(1.0, 1.0, 0.7))
		Kind.CARDBOARD, Kind.WRAPPER, Kind.SANDAL:
			return Basis(Vector3.RIGHT, _rng.randf_range(-0.05, 0.05))
	return Basis.IDENTITY


## Height of the piece's origin over the water: most of each piece rides low.
func _float_offset(kind: Kind) -> float:
	match kind:
		Kind.BOTTLE:
			return -0.01
		Kind.CUP:
			return -0.025
		Kind.CAN:
			return -0.028
		Kind.BAG:
			return -0.015
		Kind.CARDBOARD:
			return -0.008
		Kind.SANDAL:
			return -0.01
		Kind.DUCK:
			return -0.025
		Kind.BALL:
			return -0.02
		Kind.STYROFOAM:
			return -0.022
		Kind.WRAPPER:
			return -0.004
	return 0.0


func _bed_pose(kind: Kind) -> Basis:
	match kind:
		Kind.BOTTLE, Kind.CUP, Kind.CAN:
			return Basis(Vector3.FORWARD, PI * 0.5 + _rng.randf_range(-0.2, 0.2)) * Basis(Vector3.UP, _rng.randf_range(-0.3, 0.3))
		Kind.BAG:
			return Basis(Vector3.RIGHT, PI * 0.5 + _rng.randf_range(-0.15, 0.15)).scaled(Vector3(1.0, 1.0, 0.45))
	return Basis(Vector3.RIGHT, _rng.randf_range(-0.15, 0.15)) * Basis(Vector3.FORWARD, _rng.randf_range(-0.15, 0.15))


## Partly sunk into the silt.
func _bed_offset(kind: Kind) -> float:
	match kind:
		Kind.BOTTLE:
			return 0.018
		Kind.CUP:
			return 0.022
		Kind.CAN:
			return 0.02
		Kind.BAG:
			return 0.012
		Kind.SANDAL:
			return 0.004
	return 0.006


## Muted, real-world colours (no brands, no text).
func _color_for(kind: Kind) -> Color:
	var r := _rng.randf()
	match kind:
		Kind.BOTTLE:
			return [Color(0.82, 0.92, 0.98, 0.6), Color(0.75, 0.92, 0.8, 0.6), Color(0.9, 0.95, 1.0, 0.55)][int(r * 3.0) % 3]
		Kind.CUP:
			return Color(0.95, 0.97, 1.0, 0.5)
		Kind.CAN:
			return [Color(0.95, 0.95, 0.95), Color(0.9, 0.85, 0.8), Color(0.8, 0.85, 0.9)][int(r * 3.0) % 3]
		Kind.BAG:
			# The everyday kresek: red, black, white, blue.
			return [Color(0.72, 0.12, 0.1), Color(0.09, 0.09, 0.1), Color(0.88, 0.88, 0.84), Color(0.2, 0.32, 0.62)][int(r * 4.0) % 4]
		Kind.SANDAL:
			return [Color(0.2, 0.35, 0.7), Color(0.25, 0.55, 0.3), Color(0.75, 0.2, 0.2), Color(0.15, 0.15, 0.16)][int(r * 4.0) % 4]
		Kind.WRAPPER:
			return [Color(0.95, 0.55, 0.15), Color(0.3, 0.55, 0.9), Color(0.85, 0.2, 0.25), Color(0.95, 0.85, 0.2)][int(r * 4.0) % 4]
		Kind.BALL:
			return [Color(1.0, 0.9, 0.9), Color(0.9, 0.95, 1.0)][int(r * 2.0) % 2]
	return Color(1, 1, 1)


# ================================================================ rendering
func _make_materials() -> void:
	_opaque = StandardMaterial3D.new()
	_opaque.vertex_color_use_as_albedo = true
	_opaque.roughness = 0.75
	_opaque.cull_mode = BaseMaterial3D.CULL_DISABLED  # thin sheets: bags, wrappers, cups
	_clear = StandardMaterial3D.new()
	_clear.vertex_color_use_as_albedo = true
	_clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_clear.roughness = 0.2
	_clear.metallic_specular = 0.7
	_clear.cull_mode = BaseMaterial3D.CULL_DISABLED


func _build_instances() -> void:
	for kind in _meshes.size():
		var idx: Array[int] = []
		for i in _items.size():
			if _items[i]["kind"] == kind:
				idx.append(i)
		if idx.is_empty():
			_multimeshes.append(null)
			_mmis.append(null)
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _meshes[kind]
		mm.instance_count = idx.size()
		var mmi := MultiMeshInstance3D.new()
		mmi.name = KIND_NAMES[kind].capitalize()
		mmi.multimesh = mm
		mmi.material_override = _clear if kind in [Kind.BOTTLE, Kind.CUP] else _opaque
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = draw_distance
		mmi.visibility_range_end_margin = 4.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		add_child(mmi)
		for j in idx.size():
			var it: Dictionary = _items[idx[j]]
			it["mm"] = mm
			it["slot"] = j
			mm.set_instance_color(j, it["color"])
			mm.set_instance_transform(j, _current_transform(idx[j]))
			if it["place"] != Place.LAKEBED:
				_moving.append(idx[j])
		_multimeshes.append(mm)
		_mmis.append(mmi)
	# Skip the empty slots so tests and loops only see real nodes.
	_mmis = _mmis.filter(func(m: MultiMeshInstance3D) -> bool: return m != null)


func _update_moving(delta: float) -> void:
	for i in _moving:
		var it: Dictionary = _items[i]
		if it["kick"] > 0.0:
			it["kick"] = maxf(0.0, it["kick"] - delta * 0.7)
		var mm: MultiMesh = it.get("mm")
		if mm != null:
			mm.set_instance_transform(it["slot"], _current_transform(i))


## Where a piece is now (floating ones bob, drift and slowly turn).
func _current_transform(i: int) -> Transform3D:
	var it: Dictionary = _items[i]
	var b: Basis = it["basis"]
	var p: Vector3 = it["anchor"]
	if it["place"] == Place.LAKEBED:
		return Transform3D(b, p)
	var ph: float = it["phase"]
	var t: float = _time
	var kick: float = it["kick"]
	var drift := Vector2(sin(t * drift_speed + ph), cos(t * drift_speed * 0.87 + ph * 1.3)) * drift_radius
	var push: Vector2 = it["kick_dir"] * kick * kick * 0.25
	if it["place"] == Place.FLOATING:
		var bob: float = sin(t * 1.3 + ph) * bob_height + sin(t * 0.71 + ph * 2.0) * bob_height * 0.5
		bob += sin(t * 9.0) * kick * 0.03
		var yaw: float = t * turn_speed * it["spin"]
		var tilt := Basis(Vector3.RIGHT, sin(t * 1.1 + ph) * 0.05 + kick * 0.12 * sin(t * 7.0)) * Basis(Vector3.FORWARD, cos(t * 0.9 + ph) * 0.05)
		return Transform3D(Basis(Vector3.UP, yaw) * tilt * b, p + Vector3(drift.x + push.x, bob, drift.y + push.y))
	# Suspended bags sway slowly in the water.
	var sway := Basis(Vector3.RIGHT, sin(t * 0.4 + ph) * 0.25) * Basis(Vector3.FORWARD, sin(t * 0.33 + ph * 1.7) * 0.2)
	var rise: float = sin(t * 0.25 + ph) * 0.06
	return Transform3D(Basis(Vector3.UP, t * turn_speed * 0.5 * it["spin"]) * sway * b, p + Vector3(drift.x * 0.6, rise, drift.y * 0.6))


# ================================================================ meshes
## Surface of revolution around +y from (radius, height) points, one colour
## per point (lets a bottle have a coloured cap).
func _lathe(profile: Array, colors: Array, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in profile.size() - 1:
		var a: Vector2 = profile[k]
		var b: Vector2 = profile[k + 1]
		var ca: Color = colors[k]
		var cb: Color = colors[k + 1]
		var slope := Vector2(b.y - a.y, -(b.x - a.x)).normalized()
		for s in segs:
			var t0: float = TAU * s / segs
			var t1: float = TAU * (s + 1) / segs
			var d0 := Vector3(cos(t0), 0.0, sin(t0))
			var d1 := Vector3(cos(t1), 0.0, sin(t1))
			var n0 := (d0 * slope.x + Vector3.UP * slope.y).normalized()
			var n1 := (d1 * slope.x + Vector3.UP * slope.y).normalized()
			var v := [d0 * a.x + Vector3.UP * a.y, d1 * a.x + Vector3.UP * a.y, d1 * b.x + Vector3.UP * b.y, d0 * b.x + Vector3.UP * b.y]
			var n := [n0, n1, n1, n0]
			var c := [ca, ca, cb, cb]
			for q in [0, 1, 2, 0, 2, 3]:
				st.set_color(c[q])
				st.set_normal(n[q])
				st.add_vertex(v[q])
	return st.commit()


## Lathe with the middle at the origin (lying pieces roll around their axis).
func _centered(mesh: ArrayMesh, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.create_from(mesh, 0)
	var out := st.commit_to_arrays()
	var verts: PackedVector3Array = out[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		verts[i].y -= height * 0.5
	out[Mesh.ARRAY_VERTEX] = verts
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return m


func _bottle_mesh() -> ArrayMesh:
	var clear := Color(1, 1, 1, 1)
	var cap := Color(0.15, 0.35, 0.8, 1.0)
	var p := [Vector2(0.0, 0.0), Vector2(0.028, 0.0), Vector2(0.032, 0.012), Vector2(0.031, 0.06), Vector2(0.033, 0.075),
			Vector2(0.032, 0.13), Vector2(0.024, 0.165), Vector2(0.012, 0.19), Vector2(0.012, 0.2), Vector2(0.014, 0.2),
			Vector2(0.014, 0.222), Vector2(0.0, 0.222)]
	var c := [clear, clear, clear, clear, clear, clear, clear, clear, clear, cap, cap, cap]
	return _centered(_lathe(p, c, 10), 0.222)


func _cup_mesh() -> ArrayMesh:
	var w := Color(1, 1, 1, 1)
	var rim := Color(0.55, 0.75, 0.95, 1.0)
	var p := [Vector2(0.0, 0.0), Vector2(0.028, 0.0), Vector2(0.039, 0.085), Vector2(0.042, 0.092), Vector2(0.04, 0.094)]
	return _centered(_lathe(p, [w, w, w, rim, rim], 12), 0.094)


func _can_mesh() -> ArrayMesh:
	var metal := Color(0.62, 0.62, 0.64)
	var band := Color(0.6, 0.18, 0.15)
	var rust := Color(0.45, 0.3, 0.2)
	var p := [Vector2(0.0, 0.0), Vector2(0.03, 0.0), Vector2(0.033, 0.008), Vector2(0.033, 0.03), Vector2(0.033, 0.09),
			Vector2(0.033, 0.112), Vector2(0.028, 0.12), Vector2(0.0, 0.118)]
	return _centered(_lathe(p, [rust, rust, metal, band, band, metal, metal, metal], 10), 0.12)


## A kresek (thin plastic shopping bag): a crumpled pouch gathered at the
## top, with its two handle loops. Upright = +y; lies flat when floating.
func _bag_mesh() -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.frequency = 5.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	var rings := 7
	var segs := 10
	var pts: Array = []
	for r in rings + 1:
		var v: float = float(r) / rings  # 0 bottom .. 1 neck
		var width: float = sin(clampf(v * 1.15, 0.0, 1.0) * PI * 0.5 + 0.35) * lerpf(1.0, 0.25, smoothstep(0.65, 1.0, v))
		var row: Array = []
		for k in segs:
			var th: float = TAU * k / segs
			var d := Vector3(cos(th), 0.0, sin(th))
			var crumple: float = 1.0 + noise.get_noise_3d(d.x * 2.0, v * 3.0, d.z * 2.0) * 0.3
			row.append(Vector3(d.x * 0.1 * width * crumple, v * 0.17, d.z * 0.06 * width * crumple))
		pts.append(row)
	for r in rings:
		for k in segs:
			var a: Vector3 = pts[r][k]
			var b: Vector3 = pts[r][(k + 1) % segs]
			var c: Vector3 = pts[r + 1][(k + 1) % segs]
			var d: Vector3 = pts[r + 1][k]
			_tri(st, a, c, b)
			_tri(st, a, d, c)
	# Bottom cap.
	for k in segs:
		_tri(st, Vector3.ZERO, pts[0][k], pts[0][(k + 1) % segs])
	# Two handle loops over the gathered neck.
	for sgn in [-1.0, 1.0]:
		var prev := Vector3(sgn * 0.012, 0.165, 0.0)
		for i in 7:
			var a: float = PI * (i + 1) / 7.0
			var q := Vector3(sgn * (0.012 + 0.03 * sin(a)), 0.165 + 0.05 * sin(a * 0.5) * (1.0 - cos(a)) * 0.6, 0.035 * cos(a) - 0.0)
			var xf := Transform3D(Basis.looking_at(q - prev, Vector3.UP if absf((q - prev).normalized().y) < 0.95 else Vector3.RIGHT), (prev + q) * 0.5)
			_box(st, xf, Vector3(0.012, 0.003, (q - prev).length() + 0.002), Color.WHITE)
			prev = q
	return st.commit()


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	st.set_normal(n)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


func _box(st: SurfaceTool, xf: Transform3D, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)],
		[Vector3(1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1)],
		[Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)],
		[Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1)],
		[Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1)],
		[Vector3(-1, -1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1)],
	]
	st.set_color(color)
	for f in faces:
		var v: Array = []
		for c in f:
			v.append(xf * (c * h))
		_tri(st, v[0], v[1], v[2])
		_tri(st, v[0], v[2], v[3])


## A soggy cardboard flap, folded once.
func _cardboard_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var brown := Color(0.52, 0.38, 0.24)
	var dark := Color(0.4, 0.29, 0.18)
	_box(st, Transform3D(Basis.IDENTITY, Vector3(-0.07, 0.0, 0.0)), Vector3(0.14, 0.006, 0.16), brown)
	_box(st, Transform3D(Basis(Vector3.FORWARD, -0.35), Vector3(0.06, 0.02, 0.0)), Vector3(0.12, 0.006, 0.16), dark)
	return st.commit()


## Sandal jepit: a flat sole (wider at the toes) and a dark V strap.
func _sandal_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sole := Color(1, 1, 1)
	var side := Color(0.85, 0.85, 0.85)
	var outline: Array[Vector2] = []
	var n := 14
	for i in n:
		var a: float = TAU * i / n
		var z: float = cos(a) * 0.125
		var wide: float = lerpf(0.036, 0.047, (z + 0.125) / 0.25)
		outline.append(Vector2(sin(a) * wide, z))
	var th := 0.018
	for i in n:
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % n]
		st.set_color(sole)
		_tri(st, Vector3(0, th, 0), Vector3(b.x, th, b.y), Vector3(a.x, th, a.y))
		_tri(st, Vector3(0, 0, 0), Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y))
		st.set_color(side)
		_tri(st, Vector3(a.x, 0, a.y), Vector3(a.x, th, a.y), Vector3(b.x, th, b.y))
		_tri(st, Vector3(a.x, 0, a.y), Vector3(b.x, th, b.y), Vector3(b.x, 0, b.y))
	var strap := Color(0.12, 0.12, 0.12)
	var toe := Vector3(0.0, th + 0.004, 0.07)
	for sgn in [-1.0, 1.0]:
		var foot := Vector3(sgn * 0.04, th + 0.002, -0.005)
		var mid: Vector3 = (toe + foot) * 0.5 + Vector3(0, 0.018, 0)
		for seg in [[toe, mid], [mid, foot]]:
			var a: Vector3 = seg[0]
			var b: Vector3 = seg[1]
			var xf := Transform3D(Basis.looking_at(b - a, Vector3.UP), (a + b) * 0.5)
			_box(st, xf, Vector3(0.009, 0.004, (b - a).length()), strap)
	return st.commit()


## A faded rubber duck.
func _duck_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var yellow := Color(0.95, 0.78, 0.22)
	_ellipsoid(st, Vector3(0, 0.03, 0), Vector3(0.055, 0.04, 0.07), yellow)
	_ellipsoid(st, Vector3(0, 0.08, 0.04), Vector3(0.032, 0.032, 0.032), yellow)
	_ellipsoid(st, Vector3(0, 0.075, 0.075), Vector3(0.014, 0.007, 0.016), Color(0.95, 0.45, 0.1))
	_ellipsoid(st, Vector3(0, 0.04, -0.06), Vector3(0.02, 0.025, 0.02), yellow)
	return st.commit()


## A small plastic ball, two colours.
func _ball_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 6
	var segs := 10
	var r := 0.06
	for i in rings:
		for s in segs:
			var p0 := _sph(i, s, rings, segs, r)
			var p1 := _sph(i, s + 1, rings, segs, r)
			var p2 := _sph(i + 1, s + 1, rings, segs, r)
			var p3 := _sph(i + 1, s, rings, segs, r)
			st.set_color(Color(0.85, 0.2, 0.2) if (s / 2) % 2 == 0 else Color(0.95, 0.85, 0.3))
			_tri(st, p0, p2, p1)
			_tri(st, p0, p3, p2)
	return st.commit()


func _sph(i: int, s: int, rings: int, segs: int, r: float) -> Vector3:
	var phi: float = PI * i / rings
	var th: float = TAU * s / segs
	return Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th)) * r


func _ellipsoid(st: SurfaceTool, center: Vector3, radii: Vector3, color: Color) -> void:
	st.set_color(color)
	var rings := 5
	var segs := 8
	for i in rings:
		for s in segs:
			var p0 := center + _sph(i, s, rings, segs, 1.0) * radii
			var p1 := center + _sph(i, s + 1, rings, segs, 1.0) * radii
			var p2 := center + _sph(i + 1, s + 1, rings, segs, 1.0) * radii
			var p3 := center + _sph(i + 1, s, rings, segs, 1.0) * radii
			_tri(st, p0, p2, p1)
			_tri(st, p0, p3, p2)


## A styrofoam food box, lid half open.
func _styrofoam_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var foam := Color(0.9, 0.88, 0.82)
	var seam := Color(0.75, 0.73, 0.68)
	_box(st, Transform3D(Basis.IDENTITY, Vector3(0, 0.022, 0)), Vector3(0.17, 0.044, 0.15), foam)
	_box(st, Transform3D(Basis.IDENTITY, Vector3(0, 0.045, 0)), Vector3(0.175, 0.004, 0.155), seam)
	var hinge := Vector3(0.0, 0.047, -0.075)
	var lid := Basis(Vector3.RIGHT, -0.5)
	_box(st, Transform3D(lid, hinge + lid * Vector3(0, 0.012, 0.075)), Vector3(0.17, 0.024, 0.15), foam)
	return st.commit()


## A snack sachet: a puffy pillow with crimped silver ends.
func _wrapper_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 4
	var nz := 3
	var w := 0.12
	var d := 0.085
	for side in [1.0, -1.0]:
		for ix in nx:
			for iz in nz:
				var q: Array = []
				for c in [[ix, iz], [ix + 1, iz], [ix + 1, iz + 1], [ix, iz + 1]]:
					var u: float = float(c[0]) / nx
					var v: float = float(c[1]) / nz
					var puff: float = sin(u * PI) * sin(v * PI) * 0.012 * side
					q.append(Vector3((u - 0.5) * w, puff, (v - 0.5) * d))
				var crimp: bool = ix == 0 or ix == nx - 1
				st.set_color(Color(0.8, 0.8, 0.82) if crimp else Color.WHITE)
				if side > 0.0:
					_tri(st, q[0], q[2], q[1])
					_tri(st, q[0], q[3], q[2])
				else:
					_tri(st, q[0], q[1], q[2])
					_tri(st, q[0], q[2], q[3])
	return st.commit()
