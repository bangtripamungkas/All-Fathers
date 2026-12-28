@tool
class_name RiverBanks
extends Node3D
## The Forest River's scenery (1.0), generated in code (visible in the
## editor, no asset files): both banks as one terrain (with the river bed
## beyond the UnderwaterEnvironment's area), the angler's rock ledge with a
## bamboo rod rest and a creel, bank stones, boulders in the stream with
## white water, bamboo groves, forest trees, an old fig leaning over the far
## bank, reeds, bushes, a dense forest backdrop and hills.
##
## Mobile friendly: vegetation and stones are MultiMeshes (a few draw calls
## for hundreds of plants) with visibility ranges, no collision anywhere
## (the angler never walks here), small stuff casts no shadows.
## vegetation_density scales every count (LocationEnvironment.is_low_quality
## halves it on the low quality profile).
##
## Frame: water surface y = 0, the river flows toward +X, the angler's
## ledge at the near bank (z ~ +2.5) faces -Z, the far bank is at
## far_waterline. Both ends of the reach bend away (bend_start) behind trees.

@export var depth_profile: WaterDepthProfile
@export var random_seed: int = 5
@export_group("Banks")
@export var extent_min: Vector2 = Vector2(-62.0, -64.0)
@export var extent_max: Vector2 = Vector2(62.0, 28.0)
@export var cell: float = 1.0
@export var near_waterline: float = 2.0
@export var far_waterline: float = -24.2
## Beyond this |x| the river bends away from the angler.
@export var bend_start: float = 36.0
@export var bend_strength: float = 0.012
## Where the UnderwaterEnvironment builds the bed (|x|): the terrain stays
## a little below it there.
@export var underwater_half_width: float = 33.0
@export_group("Vegetation")
@export_range(0.1, 2.0) var vegetation_density: float = 1.0
@export var broadleaf_scene: PackedScene
@export var palm_scene: PackedScene
@export var bamboo_scene: PackedScene
@export var reed_scene: PackedScene
@export var far_trees: int = 52
@export var near_trees: int = 20
@export var bamboo_groves: int = 26
@export var palms: int = 5
@export var reeds: int = 40
@export var bushes: int = 120
@export var bank_stones: int = 46
## Plants farther than this from the camera are not drawn (m).
@export var draw_distance: float = 110.0
## Size of a scatter chunk (m): one MultiMesh each, culled separately.
@export var chunk_size: float = 45.0
## Low quality profile: chunks this many times bigger (fewer draw calls).
@export var low_quality_chunk_scale: float = 2.0
@export_group("Materials")
@export var rock_material: Material
@export var bark_material: Material
@export var bamboo_material: Material
@export var leaf_material: Material
@export var dark_leaf_material: Material
@export var mountain_material: Material
@export var foam_shader: Shader = preload("res://assets/shaders/river_foam.gdshader")
@export var terrain_shader: Shader = preload("res://assets/shaders/riverbank.gdshader")

@export_tool_button("Rebuild") var rebuild_button: Callable = rebuild

var _gen: Node3D
var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	if _gen != null:
		_gen.queue_free()
	_gen = Node3D.new()
	_gen.name = "Generated"
	add_child(_gen)
	_noise.seed = random_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.06
	_noise.fractal_octaves = 3
	_rng.seed = random_seed
	var density: float = vegetation_density
	if not Engine.is_editor_hint() and LocationEnvironment.is_low_quality():
		density *= 0.55
	_build_terrain()
	_build_ledge()
	_build_boulders()
	_build_bank_stones(int(bank_stones * density))
	_build_trees(density)
	_build_fig()
	_build_bushes(int(bushes * density))
	_build_backdrop()


# ================================================================ shape
func _bend(x: float) -> float:
	var d: float = maxf(absf(x) - bend_start, 0.0)
	return d * d * bend_strength


## z of the near (angler's) waterline at x.
func near_line(x: float) -> float:
	return near_waterline + 0.7 * sin(x * 0.09 + 0.5) + 0.35 * sin(x * 0.23) - _bend(x)


## z of the far waterline at x.
func far_line(x: float) -> float:
	return far_waterline + 1.0 * sin(x * 0.07 + 1.3) + 0.5 * sin(x * 0.19) - _bend(x)


func _bank(d: float) -> float:
	if d < 0.0:
		return d * 0.55
	return 1.45 * (1.0 - exp(-d / 1.4)) + d * 0.055


func _bed_depth(x: float, z: float) -> float:
	var zz: float = z + _bend(x)
	var depth: float = depth_profile.get_base_depth(zz) if depth_profile != null else 2.0
	# Inside the UnderwaterEnvironment area its bed is the real one: stay below.
	var inside: float = 1.0 - smoothstep(underwater_half_width - 1.0, underwater_half_width + 3.0, absf(x))
	inside *= smoothstep(-26.0, -24.5, zz) * (1.0 - smoothstep(2.0, 3.0, zz))
	return depth + 0.32 * inside


## Ground height (world y) at x, z.
func height(x: float, z: float) -> float:
	var h: float = maxf(-_bed_depth(x, z), maxf(_bank(z - near_line(x)), _bank(far_line(x) - z)))
	if h > 0.05:
		h += _noise.get_noise_2d(x, z) * 0.45 * clampf(h, 0.0, 1.0) + maxf(_noise.get_noise_2d(x * 0.3, z * 0.3), 0.0) * clampf(h - 1.0, 0.0, 3.0)
	var e: float = absf(x) - (extent_max.x - 9.0)
	if e > 0.0:
		h = maxf(h, e * 0.7)
	return h


## How far inland (m) a point is from the nearest waterline (< 0: in water).
func inland(x: float, z: float) -> float:
	return maxf(z - near_line(x), far_line(x) - z)


# ================================================================ terrain
func _build_terrain() -> void:
	var nx: int = int(ceil((extent_max.x - extent_min.x) / cell))
	var nz: int = int(ceil((extent_max.y - extent_min.y) / cell))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var e: float = cell * 0.5
	for iz in nz + 1:
		for ix in nx + 1:
			var x: float = extent_min.x + ix * cell
			var z: float = extent_min.y + iz * cell
			var y: float = height(x, z)
			var n := Vector3(height(x - e, z) - height(x + e, z), 2.0 * e, height(x, z - e) - height(x, z + e)).normalized()
			st.set_normal(n)
			st.set_color(_ground_color(x, y, z, n))
			st.set_uv(Vector2(x, z) * 0.25)
			st.add_vertex(Vector3(x, y, z))
	for iz in nz:
		for ix in nx:
			var a: int = iz * (nx + 1) + ix
			var b: int = a + 1
			var c: int = a + nx + 1
			var d: int = c + 1
			for idx in [a, b, c, b, d, c]:
				st.add_index(idx)
	var mi := MeshInstance3D.new()
	mi.name = "Banks"
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = terrain_shader
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gen.add_child(mi)


func _ground_color(x: float, y: float, z: float, n: Vector3) -> Color:
	var v: float = _noise.get_noise_2d(x * 2.3 + 40.0, z * 2.3) * 0.5 + 0.5
	if y < -0.05:
		return Color(0.31, 0.29, 0.24).lerp(Color(0.4, 0.37, 0.3), v)  # wet gravel
	if y < 0.45:
		var sand := Color(0.5, 0.45, 0.35).lerp(Color(0.36, 0.33, 0.28), v)  # sand / gravel bar
		var mud := Color(0.34, 0.27, 0.19)
		return sand.lerp(mud, smoothstep(0.15, 0.45, y) * 0.6)
	var grass := Color(0.2, 0.3, 0.12).lerp(Color(0.27, 0.36, 0.15), v)
	var litter := Color(0.33, 0.26, 0.16)
	var c := grass.lerp(litter, smoothstep(0.35, 0.75, _noise.get_noise_2d(x * 0.7, z * 0.7 + 9.0) * 0.5 + 0.5) * 0.7)
	if n.y < 0.8:
		c = c.lerp(Color(0.36, 0.27, 0.18), smoothstep(0.8, 0.6, n.y))  # steep earth
	return c


# ================================================================ rocks
func _rock_mesh(detail: int, squash: float, flat_top: float = 9.0) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radial_segments = detail * 2
	sphere.rings = detail
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bumps := FastNoiseLite.new()
	bumps.seed = _rng.randi()
	bumps.frequency = 1.5
	for i in verts.size():
		var v: Vector3 = verts[i] * 2.0  # SphereMesh has radius 0.5: make it 1
		v *= 1.0 + bumps.get_noise_3dv(v * 1.3) * 0.4
		v.y *= squash
		v.y = minf(v.y, flat_top)
		verts[i] = v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in verts.size():
		st.set_uv(uvs[i])
		st.add_vertex(verts[i])
	for idx in indices:
		st.add_index(idx)
	st.generate_normals()
	return st.commit()


func _rock_mat(tint: Color = Color(0.43, 0.42, 0.38)) -> Material:
	if rock_material != null:
		return rock_material
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.9
	return m


## The flat rock the angler stands on (top ~0.5 m above the water) and a
## stepping stone behind it to the bank.
func _build_ledge() -> void:
	var ledge := MeshInstance3D.new()
	ledge.name = "AnglerLedge"
	ledge.mesh = _rock_mesh(12, 0.6, 0.36)
	ledge.material_override = _rock_mat()
	ledge.transform = Transform3D(Basis(Vector3.UP, 0.25).scaled(Vector3(2.5, 1.2, 2.1)), Vector3(0.0, 0.06, 2.55))
	ledge.add_to_group("fishing_solid")
	_gen.add_child(ledge)
	var step := MeshInstance3D.new()
	step.name = "SteppingStone"
	step.mesh = _rock_mesh(9, 0.55, 0.3)
	step.material_override = ledge.material_override
	step.transform = Transform3D(Basis(Vector3.UP, -0.6).scaled(Vector3(1.4, 1.1, 1.2)), Vector3(1.1, 0.12, 4.9))
	_gen.add_child(step)
	_build_ledge_props()


## A bamboo rod rest wedged in a crack and a woven creel: the angler's spot.
func _build_ledge_props() -> void:
	var top: float = 0.49
	var bamboo: Material = bamboo_material if bamboo_material != null else _plain(Color(0.55, 0.52, 0.3), 0.6)
	var stick := CylinderMesh.new()
	stick.top_radius = 0.016
	stick.bottom_radius = 0.02
	stick.height = 0.8
	stick.radial_segments = 6
	stick.rings = 1
	stick.material = bamboo
	for k in 2:
		var mi := MeshInstance3D.new()
		mi.name = "RodRest%d" % k
		mi.mesh = stick
		var b := Basis(Vector3.FORWARD, 0.42 * (1.0 if k == 0 else -1.0)).rotated(Vector3.UP, 0.3)
		mi.transform = Transform3D(b, Vector3(-0.95, top + 0.3, 1.25))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_gen.add_child(mi)
	var tie := TorusMesh.new()
	tie.inner_radius = 0.02
	tie.outer_radius = 0.032
	tie.rings = 8
	tie.ring_segments = 4
	tie.material = _plain(Color(0.42, 0.33, 0.2), 0.9)
	var knot := MeshInstance3D.new()
	knot.name = "RodRestTie"
	knot.mesh = tie
	knot.position = Vector3(-0.95, top + 0.33, 1.25)
	_gen.add_child(knot)
	# Creel (kepis): a woven bamboo basket with a lid and a rope.
	var basket := CylinderMesh.new()
	basket.top_radius = 0.12
	basket.bottom_radius = 0.17
	basket.height = 0.3
	basket.radial_segments = 12
	basket.rings = 3
	basket.material = _plain(Color(0.6, 0.49, 0.3), 0.85)
	var creel := MeshInstance3D.new()
	creel.name = "Creel"
	creel.mesh = basket
	creel.position = Vector3(-1.25, top + 0.15, 2.35)
	_gen.add_child(creel)
	var lid := CylinderMesh.new()
	lid.top_radius = 0.07
	lid.bottom_radius = 0.135
	lid.height = 0.06
	lid.radial_segments = 12
	lid.rings = 1
	lid.material = basket.material
	var lid_mi := MeshInstance3D.new()
	lid_mi.mesh = lid
	lid_mi.position = Vector3(-1.25, top + 0.33, 2.35)
	_gen.add_child(lid_mi)
	var rope := TorusMesh.new()
	rope.inner_radius = 0.1
	rope.outer_radius = 0.115
	rope.rings = 14
	rope.ring_segments = 4
	rope.material = tie.material
	var rope_mi := MeshInstance3D.new()
	rope_mi.mesh = rope
	rope_mi.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-1.25, top + 0.36, 2.35))
	_gen.add_child(rope_mi)


## Boulders standing in the stream (the LocationEnvironment's obstacles),
## with white water around and behind them.
func _build_boulders() -> void:
	var env := get_parent() as LocationEnvironment
	if env == null:
		return
	var mesh := _rock_mesh(11, 1.0)
	var mat := _rock_mat()
	var foam := ShaderMaterial.new()
	foam.shader = foam_shader
	foam.set_shader_parameter("flow", Vector2(0.45, 0.0))
	for i in env.obstacles.size():
		var o: Vector4 = env.obstacles[i]
		var bottom: float = -(_bed_depth(o.x, o.y) + 0.2)
		var half: float = (o.w - bottom) * 0.5
		var mi := MeshInstance3D.new()
		mi.name = "Boulder%d" % i
		mi.mesh = mesh
		mi.material_override = mat
		mi.transform = Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(o.z, half, o.z * 0.85)),
				Vector3(o.x, bottom + half, o.y))
		_gen.add_child(mi)
		var plane := PlaneMesh.new()
		plane.size = Vector2(o.z * 4.2, o.z * 2.6)
		var f := MeshInstance3D.new()
		f.name = "WhiteWater%d" % i
		f.mesh = plane
		f.material_override = foam
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.position = Vector3(o.x + o.z * 0.9, 0.012, o.y)
		_gen.add_child(f)
	# A riffle line along the far bank downstream, and foam at the ledge.
	for spot in [Vector4(20.0, far_line(20.0) + 2.0, 12.0, 2.2), Vector4(-2.6, 0.9, 2.0, 1.0)]:
		var plane := PlaneMesh.new()
		plane.size = Vector2(spot.z, spot.w)
		var f := MeshInstance3D.new()
		f.mesh = plane
		f.material_override = foam
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.position = Vector3(spot.x, 0.012, spot.y)
		_gen.add_child(f)


func _build_bank_stones(count: int) -> void:
	var meshes: Array[ArrayMesh] = [_rock_mesh(7, 0.6), _rock_mesh(7, 0.75), _rock_mesh(6, 0.5)]
	var sets: Array = [[], [], []]
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 12:
		tries += 1
		var x: float = _rng.randf_range(extent_min.x + 8.0, extent_max.x - 8.0)
		var near: bool = _rng.randf() < 0.5
		var d: float = _rng.randf_range(-1.6, 2.2)
		var z: float = near_line(x) + d if near else far_line(x) - d
		if near and absf(x) < 3.2 and z < 6.0:
			continue  # keep the ledge clear
		var s: float = _rng.randf_range(0.2, 0.7) if _rng.randf() < 0.8 else _rng.randf_range(0.7, 1.3)
		var y: float = height(x, z)
		sets[placed % 3].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, y - s * 0.15, z)))
		placed += 1
	for k in 3:
		_multimesh("BankStones%d" % k, meshes[k], sets[k], _rock_mat(), true, draw_distance)


# ================================================================ plants
func _build_trees(density: float) -> void:
	var broad: Array = []
	for i in int(far_trees * density):
		var x: float = _rng.randf_range(extent_min.x + 4.0, extent_max.x - 4.0)
		var d: float = 1.6 + pow(_rng.randf(), 1.6) * 30.0
		broad.append(_tree_xf(x, far_line(x) - d, _rng.randf_range(1.15, 2.2)))
	for i in int(near_trees * density):
		var x: float = _rng.randf_range(extent_min.x + 4.0, extent_max.x - 4.0)
		var d: float = 3.5 + pow(_rng.randf(), 1.3) * 20.0
		if absf(x) < 5.0 and d < 9.0:
			x += 7.0 * signf(x if x != 0.0 else 1.0)
		broad.append(_tree_xf(x, near_line(x) + d, _rng.randf_range(1.0, 1.9)))
	_scatter(broadleaf_scene, broad, "Broadleaf", true)
	var groves: Array = []
	for i in int(bamboo_groves * density):
		var side: float = -1.0 if _rng.randf() < 0.5 else 1.0
		var x: float = side * _rng.randf_range(6.0, extent_max.x - 6.0)
		var near: bool = _rng.randf() < 0.55
		var d: float = _rng.randf_range(1.2, 6.5)
		var z: float = near_line(x) + d if near else far_line(x) - d
		groves.append(_tree_xf(x, z, _rng.randf_range(0.9, 1.35), 0.06))
	_scatter(bamboo_scene, groves, "Bamboo", true)
	var palm_xf: Array = []
	for i in int(maxf(palms * density, 2)):
		var x: float = (-1.0 if i % 2 == 0 else 1.0) * _rng.randf_range(10.0, 34.0)
		palm_xf.append(_tree_xf(x, near_line(x) + _rng.randf_range(4.0, 12.0), _rng.randf_range(1.0, 1.3), 0.12))
	_scatter(palm_scene, palm_xf, "Palms", true)
	var reed_xf: Array = []
	for i in int(reeds * density):
		var x: float = _rng.randf_range(extent_min.x + 10.0, extent_max.x - 10.0)
		var near: bool = _rng.randf() < 0.5
		var d: float = _rng.randf_range(-0.7, 0.5)
		var z: float = near_line(x) + d if near else far_line(x) - d
		if near and absf(x) < 3.5:
			continue
		reed_xf.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.3)),
				Vector3(x, maxf(height(x, z), -0.25), z)))
	_scatter(reed_scene, reed_xf, "Reeds", false)


func _tree_xf(x: float, z: float, s: float, tilt: float = 0.08) -> Transform3D:
	var b := Basis(Vector3.UP, _rng.randf() * TAU)
	b = b.rotated(Vector3.RIGHT, _rng.randf_range(-tilt, tilt)).rotated(Vector3.FORWARD, _rng.randf_range(-tilt, tilt))
	return Transform3D(b.scaled(Vector3.ONE * s), Vector3(x, height(x, z) - 0.1, z))


## The old fig on the far bank, leaning out over the Fig Root Shade
## hotspot, with roots reaching into the water.
func _build_fig() -> void:
	var x: float = -7.5
	var z: float = far_line(x) - 1.2
	var base := Vector3(x, height(x, z) - 0.2, z)
	var lean := Basis(Vector3.RIGHT, 0.32)  # toward +Z, over the water
	_scatter(broadleaf_scene, [Transform3D(lean.scaled(Vector3(2.3, 1.9, 2.3)), base)], "OverhangingFig", true)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var root_count := 7
	for r in root_count:
		var a: float = lerpf(-0.9, 0.9, float(r) / (root_count - 1))
		var dir := Vector3(sin(a) * 0.8, 0.0, 1.0).normalized()
		var length: float = _rng.randf_range(1.6, 3.0)
		var pts: Array = []
		var radii: Array = []
		for k in 6:
			var t: float = float(k) / 5.0
			var p := base + Vector3(0.0, 0.6, 0.0) + dir * t * length
			p.y = lerpf(base.y + 0.7, -0.35 - t * 0.4, pow(t, 0.7))
			pts.append(p)
			radii.append(lerpf(0.14, 0.035, t))
		_tube(st, pts, radii, 6)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "FigRoots"
	mi.mesh = st.commit()
	mi.material_override = bark_material if bark_material != null else _plain(Color(0.3, 0.24, 0.17), 0.95)
	_gen.add_child(mi)


func _tube(st: SurfaceTool, points: Array, radii: Array, segs: int) -> void:
	var start: int = st.get_meta("count", 0)
	for i in points.size():
		var a: Vector3 = points[maxi(i - 1, 0)]
		var b: Vector3 = points[mini(i + 1, points.size() - 1)]
		var dir: Vector3 = (b - a).normalized()
		var ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
		var u := dir.cross(ref).normalized()
		var v := dir.cross(u).normalized()
		for j in segs + 1:
			var ang: float = TAU * float(j) / segs
			var n := u * cos(ang) + v * sin(ang)
			st.set_uv(Vector2(float(j) / segs, float(i) / maxf(points.size() - 1, 1)))
			st.add_vertex(points[i] + n * float(radii[i]))
	for i in points.size() - 1:
		for j in segs:
			var a: int = start + i * (segs + 1) + j
			var b: int = a + segs + 1
			for idx in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(idx)
	st.set_meta("count", start + points.size() * (segs + 1))


func _bush_mesh() -> ArrayMesh:
	# A low shrub / fern clump: a few squashed, bumpy blobs merged.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blob := SphereMesh.new()
	blob.radial_segments = 8
	blob.rings = 4
	var arrays := blob.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var offset := 0
	for k in 4:
		var c := Vector3(_rng.randf_range(-0.45, 0.45), _rng.randf_range(0.25, 0.45), _rng.randf_range(-0.45, 0.45))
		var s := Vector3(_rng.randf_range(0.45, 0.7), _rng.randf_range(0.35, 0.55), _rng.randf_range(0.45, 0.7))
		for v in verts:
			st.add_vertex(c + v * 2.0 * s * (1.0 + sin(v.x * 14.0 + v.z * 10.0) * 0.12))
		for idx in indices:
			st.add_index(offset + idx)
		offset += verts.size()
	st.generate_normals()
	return st.commit()


func _build_bushes(count: int) -> void:
	var xf: Array = []
	var tries := 0
	while xf.size() < count and tries < count * 6:
		tries += 1
		var x: float = _rng.randf_range(extent_min.x + 6.0, extent_max.x - 6.0)
		var near: bool = _rng.randf() < 0.45
		var d: float = _rng.randf_range(0.8, 14.0)
		var z: float = near_line(x) + d if near else far_line(x) - d
		if near and absf(x) < 3.0 and d < 5.0:
			continue
		var s: float = _rng.randf_range(0.6, 1.5)
		xf.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.7, 1.2), s)),
				Vector3(x, height(x, z) - 0.05, z)))
	var mat: Material = leaf_material if leaf_material != null else _plain(Color(0.22, 0.4, 0.18), 0.85)
	_multimesh("Bushes", _bush_mesh(), xf, mat, false, draw_distance * 0.75)


## Distant forest (big dark canopy masses beyond the trees) and hills.
func _build_backdrop() -> void:
	var canopy := SphereMesh.new()
	canopy.radius = 1.0
	canopy.height = 2.0
	canopy.radial_segments = 10
	canopy.rings = 5
	var xf: Array = []
	for i in 70:
		var x: float = _rng.randf_range(extent_min.x, extent_max.x)
		var far: bool = i < 48
		var z: float = far_line(x) - _rng.randf_range(16.0, 38.0) if far else near_line(x) + _rng.randf_range(18.0, 26.0)
		var r: float = _rng.randf_range(4.0, 8.0)
		xf.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(r, r * 0.8, r)), Vector3(x, height(x, z) + r * 0.7, z)))
	for i in 16:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var x: float = side * _rng.randf_range(extent_max.x - 14.0, extent_max.x + 4.0)
		var z: float = _rng.randf_range(-40.0, 20.0)
		var r: float = _rng.randf_range(5.0, 9.0)
		xf.append(Transform3D(Basis.IDENTITY.scaled(Vector3(r, r * 0.9, r)), Vector3(x, height(x, z) + r * 0.6, z)))
	var dark: Material = dark_leaf_material if dark_leaf_material != null else _plain(Color(0.13, 0.25, 0.12), 0.9)
	_multimesh("ForestWall", canopy, xf, dark, false, 0.0)
	var hill_mat: Material = mountain_material if mountain_material != null else _plain(Color(0.24, 0.33, 0.28), 1.0)
	for h in [Vector4(-110.0, -190.0, 120.0, 60.0), Vector4(40.0, -230.0, 150.0, 80.0), Vector4(150.0, -170.0, 100.0, 50.0)]:
		var cone := CylinderMesh.new()
		cone.top_radius = 8.0
		cone.bottom_radius = h.z
		cone.height = h.w
		cone.radial_segments = 16
		cone.rings = 1
		cone.material = hill_mat
		var mi := MeshInstance3D.new()
		mi.mesh = cone
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(h.x, h.w * 0.5 - 6.0, h.y)
		_gen.add_child(mi)


# ================================================================ helpers
## Draws every mesh part of a scene (e.g. a tree) at all transforms with one
## MultiMesh per part.
func _scatter(scene: PackedScene, transforms: Array, label: String, shadows: bool) -> void:
	if scene == null or transforms.is_empty():
		return
	var root := scene.instantiate()
	var parts: Array = []
	_collect_parts(root, Transform3D.IDENTITY, parts, true)
	for k in parts.size():
		var part: Array = parts[k]
		var mesh: Mesh = part[0]
		var local: Transform3D = part[1]
		var xf: Array = []
		for t in transforms:
			xf.append((t as Transform3D) * local)
		_multimesh("%s_%d" % [label, k], mesh, xf, part[2], shadows, draw_distance)
	root.free()


func _collect_parts(node: Node, parent_xf: Transform3D, out: Array, is_root: bool) -> void:
	var xf: Transform3D = parent_xf
	if node is Node3D and not is_root:
		xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out.append([(node as MeshInstance3D).mesh, xf, (node as MeshInstance3D).material_override])
	for c in node.get_children():
		_collect_parts(c, xf, out, false)


## One MultiMesh per ~chunk_size area (so far / unseen chunks are culled
## and the visibility range works per chunk, not for the whole reach).
func _multimesh(label: String, mesh: Mesh, transforms: Array, material: Material, shadows: bool, visible_to: float) -> void:
	if transforms.is_empty():
		return
	# Low quality (Android 1.0.1): bigger chunks = fewer draw calls.
	var cs: float = chunk_size
	if not Engine.is_editor_hint() and LocationEnvironment.is_low_quality():
		cs *= low_quality_chunk_scale
	var chunks: Dictionary = {}
	for t in transforms:
		var o: Vector3 = (t as Transform3D).origin
		var key := Vector2i(floori((o.x + cs * 0.5) / cs), floori(o.z / cs))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(t)
	for key in chunks:
		var list: Array = chunks[key]
		var center := Vector3.ZERO
		for t in list:
			center += (t as Transform3D).origin
		center /= list.size()
		center.y = 0.0
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			var t: Transform3D = list[i]
			mm.set_instance_transform(i, Transform3D(t.basis, t.origin - center))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d_%d" % [label, key.x, key.y]
		mmi.multimesh = mm
		mmi.position = center
		if material != null:
			mmi.material_override = material
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if visible_to > 0.0:
			mmi.visibility_range_end = visible_to + cs * 0.7
			mmi.visibility_range_end_margin = 8.0
		_gen.add_child(mmi)


func _plain(color: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m
