@tool
class_name UnderwaterEnvironment
extends Node3D
## The living lake bottom under the fishing spot, generated in code (so it is
## visible in the editor and needs no asset files):
## lakebed terrain with depth variation, rocks, eelgrass meadows, waterweed,
## pebbles, sunken branches, lily pad stems, the water surface seen from
## below, and sun shafts. Fish and the camera ask it for the bottom height.
##
## Coordinates match the lake: water surface at y = 0, jetty end at z = 0,
## open water toward -Z.

@export_group("Area")
## Lake-bottom area covered (x, z), in meters.
@export var area_min: Vector2 = Vector2(-18.0, -44.0)
@export var area_max: Vector2 = Vector2(18.0, 4.0)
@export var cell_size: float = 0.6
## Depth near the jetty and far out, in meters below the surface.
@export var shallow_depth: float = 1.55
@export var deep_depth: float = 2.9
## The old flat lake bed sits here; the terrain blends into it at the edges.
@export var bed_floor: float = -3.02
@export var random_seed: int = 11
## 1.0: the bed shape (WaterDepthProfile sets these; the defaults are the
## original lake). Depth goes shallow -> deep between shallow_z and deep_z,
## or follows depth_curve between curve_z_start and curve_z_end.
@export var shallow_z: float = 1.0
@export var deep_z: float = -24.0
@export var depth_curve: Curve
@export var curve_z_start: float = 1.0
@export var curve_z_end: float = -24.0
@export var noise_amplitude: float = 0.38
@export var detail_amplitude: float = 0.05
## The bed is never shallower than this (m).
@export var min_depth: float = 1.2
## Blend width (m) into bed_floor at the area edges; 0 = none.
@export var edge_blend: float = 4.0
## 1.0: hotspot bowls / shoals: [{"center": Vector2, "radius": float,
## "offset": float (m, + = deeper)}].
var depth_dents: Array = []
## 1.0: obstacles from the scenery (boulders in a river), added to the
## rocks fish swim around: [{"center": Vector3, "radius": float}].
var extra_obstacles: Array = []

@export_group("Life")
@export var rock_count: int = 24
@export var eelgrass_clumps: int = 40
@export var blades_per_clump: int = 26
@export var weed_count: int = 150
@export var pebble_count: int = 260
@export var branch_count: int = 5
## Node whose "LilyPad..." children get stems down to the bottom.
@export var lily_pad_parent: NodePath
## Keep tall plants and rocks out of this strip in front of the jetty, so the
## underwater camera can see the bait (x half-width, z from, z to).
@export var clear_lane: Vector3 = Vector3(2.6, -28.0, -1.5)

@export_group("Surface and light")
@export var water_size: Vector2 = Vector2(80.0, 106.0)
@export var water_center: Vector3 = Vector3(0.0, 0.0, -47.0)
@export var shaft_count: int = 9
## Visual layer for underwater-only effects (the surface camera hides it).
@export_flags_3d_render var underwater_layer: int = 2

@export_group("Materials")
@export var lakebed_material: Material
@export var rock_material: Material
@export var eelgrass_material: Material
@export var weed_material: Material
@export var branch_material: Material
@export var stem_material: Material
@export var underside_material: Material
@export var shaft_material: Material

var _noise := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _obstacles: Array = []
var _plant_spots: Array[Vector3] = []
var _shafts: Node3D
var _generated: Node3D


func _ready() -> void:
	_setup_noise()
	rebuild()


## Height of the lake bottom (world y) at world x, z.
func get_height(x: float, z: float) -> float:
	var depth_t: float
	if depth_curve != null:
		depth_t = clampf(depth_curve.sample(clampf(inverse_lerp(curve_z_start, curve_z_end, z), 0.0, 1.0)), 0.0, 1.0)
	else:
		depth_t = smoothstep(shallow_z, deep_z, z)
	var h: float = -lerpf(shallow_depth, deep_depth, depth_t)
	h += _noise.get_noise_2d(x, z) * noise_amplitude
	h += _detail.get_noise_2d(x, z) * detail_amplitude
	for d in depth_dents:
		var dist: float = Vector2(x, z).distance_to(d["center"])
		var r: float = d["radius"]
		if dist < r:
			h -= float(d["offset"]) * (1.0 - smoothstep(r * 0.25, r, dist))
	if edge_blend > 0.0:
		var edge: float = minf(minf(x - area_min.x, area_max.x - x), minf(z - area_min.y, area_max.y - z))
		h = lerpf(bed_floor, h, smoothstep(0.0, edge_blend, edge))
	return clampf(h, bed_floor, -min_depth)


## Water depth (m) at world x, z (the surface is at y = 0).
func get_depth(x: float, z: float) -> float:
	return -get_height(x, z)


## Rocks fish should swim around: [{"center": Vector3, "radius": float}, ...]
func get_obstacles() -> Array:
	return _obstacles


## Centres of the eelgrass clumps on the lake bed (0.6.1: litter collects
## around plants). Read-only; fish do not use it.
func get_plant_spots() -> Array[Vector3]:
	return _plant_spots


## Moves the sun shafts around a point (the bait), so they are always in view.
func set_focus(point: Vector3) -> void:
	if _shafts != null:
		_shafts.global_position = Vector3(point.x, 0.0, point.z)


func rebuild() -> void:
	if _generated != null:
		_generated.queue_free()
	_generated = Node3D.new()
	_generated.name = "Generated"
	add_child(_generated)
	_obstacles.clear()
	_obstacles.append_array(extra_obstacles)
	_plant_spots.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	_build_terrain()
	_build_rocks(rng)
	_build_eelgrass(rng)
	_build_weed(rng)
	_build_pebbles(rng)
	_build_branches(rng)
	_build_lily_stems()
	_build_underside()
	_build_shafts(rng)


# ------------------------------------------------------------------ terrain
func _setup_noise() -> void:
	_noise.seed = random_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.07
	_noise.fractal_octaves = 3
	_detail.seed = random_seed + 5
	_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_detail.frequency = 0.9
	_detail.fractal_octaves = 1


func _build_terrain() -> void:
	var nx: int = int(ceil((area_max.x - area_min.x) / cell_size))
	var nz: int = int(ceil((area_max.y - area_min.y) / cell_size))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var e: float = cell_size * 0.5
	for iz in nz + 1:
		for ix in nx + 1:
			var x: float = area_min.x + ix * cell_size
			var z: float = area_min.y + iz * cell_size
			var y := get_height(x, z)
			var n := Vector3(get_height(x - e, z) - get_height(x + e, z), 2.0 * e,
					get_height(x, z - e) - get_height(x, z + e)).normalized()
			st.set_normal(n)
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
	mi.name = "Lakebed"
	mi.mesh = st.commit()
	mi.material_override = _mat(lakebed_material, "res://assets/shaders/lakebed.gdshader")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_generated.add_child(mi)


# ------------------------------------------------------------------ rocks
func _rock_mesh(rng: RandomNumberGenerator, detail: int) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radial_segments = detail * 2
	sphere.rings = detail
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bumps := FastNoiseLite.new()
	bumps.seed = rng.randi()
	bumps.frequency = 1.6
	var squash: float = rng.randf_range(0.5, 0.8)
	for i in verts.size():
		var v: Vector3 = verts[i]
		v *= 1.0 + bumps.get_noise_3dv(v * 1.3) * 0.45
		v.y *= squash
		if v.y < -0.15:
			v.y = lerpf(v.y, -0.15, 0.7)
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


func _build_rocks(rng: RandomNumberGenerator) -> void:
	var meshes: Array[ArrayMesh] = []
	for k in 4:
		meshes.append(_rock_mesh(rng, 9))
	var material := _mat(rock_material, "res://assets/shaders/lakebed.gdshader",
			{"sand_color": Color(0.36, 0.35, 0.31), "mud_color": Color(0.22, 0.22, 0.19),
			"algae_amount": 0.7, "pattern_scale": 1.6})
	var placed := 0
	var tries := 0
	while placed < rock_count and tries < rock_count * 20:
		tries += 1
		var x := rng.randf_range(area_min.x + 3.0, area_max.x - 3.0)
		var z := rng.randf_range(area_min.y + 3.0, area_max.y - 4.0)
		if _in_lane(x, z, 0.8):
			continue
		var size: float = rng.randf_range(0.25, 0.9) if rng.randf() < 0.8 else rng.randf_range(0.9, 1.6)
		var mi := MeshInstance3D.new()
		mi.name = "Rock%d" % placed
		mi.mesh = meshes[placed % meshes.size()]
		mi.material_override = material
		var y := get_height(x, z)
		mi.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), Vector3(x, y + size * 0.05, z))
		_generated.add_child(mi)
		_obstacles.append({"center": Vector3(x, y + size * 0.25, z), "radius": size * 1.05})
		placed += 1
		# A few small stones around bigger rocks.
		if size > 0.6:
			for s in rng.randi_range(1, 3):
				var a: float = rng.randf() * TAU
				var px := x + cos(a) * size * rng.randf_range(1.0, 1.6)
				var pz := z + sin(a) * size * rng.randf_range(1.0, 1.6)
				var small := MeshInstance3D.new()
				small.mesh = meshes[(placed + s) % meshes.size()]
				small.material_override = material
				var ss: float = size * rng.randf_range(0.2, 0.4)
				small.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * ss),
						Vector3(px, get_height(px, pz), pz))
				_generated.add_child(small)


# ------------------------------------------------------------------ plants
func _blade_mesh() -> ArrayMesh:
	# A curved ribbon 1 m tall; instances scale it.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 7
	for i in segments + 1:
		var t: float = float(i) / segments
		var width: float = 0.03 * (1.0 - t * 0.6)
		var bend := Vector3(0.0, 0.0, t * t * 0.18)
		var twist: float = t * 0.9
		var side := Vector3(cos(twist), 0.0, sin(twist)) * width * 0.5
		var center := Vector3(0.0, t, 0.0) + bend
		var n := Vector3(-sin(twist), 0.0, cos(twist))
		st.set_normal(n)
		st.set_uv(Vector2(0.0, t))
		st.add_vertex(center - side)
		st.set_normal(n)
		st.set_uv(Vector2(1.0, t))
		st.add_vertex(center + side)
	for i in segments:
		var a: int = i * 2
		for idx in [a, a + 2, a + 1, a + 1, a + 2, a + 3]:
			st.add_index(idx)
	return st.commit()


func _weed_mesh() -> ArrayMesh:
	# A waterweed sprig: a thin stem with whorls of small leaves, 1 m tall.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	var whorls := 14
	for w in whorls:
		var t: float = (float(w) + 0.5) / whorls
		var y: float = t
		for k in 5:
			var a: float = TAU * float(k) / 5.0 + w * 0.6
			var dir := Vector3(cos(a), 0.55, sin(a)).normalized()
			var length: float = 0.06 * (1.0 - t * 0.4)
			var base := Vector3(0.0, y, 0.0)
			var tip := base + dir * length
			var side := dir.cross(Vector3.UP).normalized() * 0.008
			var n := side.cross(dir).normalized()
			for p in [base - side, base + side, tip]:
				st.set_normal(n)
				st.set_uv(Vector2(0.5, t))
				st.add_vertex(p)
			st.add_index(count)
			st.add_index(count + 2)
			st.add_index(count + 1)
			count += 3
	# Stem.
	for i in 2:
		var off := Vector3(0.004, 0.0, 0.0) if i == 0 else Vector3(0.0, 0.0, 0.004)
		for p in [Vector3.ZERO - off, Vector3.ZERO + off, Vector3(0, 1, 0) + off, Vector3(0, 1, 0) - off]:
			st.set_normal(Vector3(0, 0, 1) if i == 0 else Vector3(1, 0, 0))
			st.set_uv(Vector2(0.5, p.y))
			st.add_vertex(p)
		for idx in [0, 2, 1, 0, 3, 2]:
			st.add_index(count + idx)
		count += 4
	return st.commit()


func _multimesh(name: String, mesh: Mesh, transforms: Array, material: Material, shadows: bool = false) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = name
	mmi.multimesh = mm
	mmi.material_override = material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_generated.add_child(mmi)


func _build_eelgrass(rng: RandomNumberGenerator) -> void:
	var transforms: Array = []
	for c in eelgrass_clumps:
		var cx := rng.randf_range(area_min.x + 2.0, area_max.x - 2.0)
		var cz := rng.randf_range(area_min.y + 2.0, area_max.y - 3.0)
		var in_lane := _in_lane(cx, cz, 0.0)
		_plant_spots.append(Vector3(cx, get_height(cx, cz), cz))
		var tall: float = rng.randf_range(0.5, 1.5) if not in_lane else rng.randf_range(0.25, 0.55)
		for b in blades_per_clump:
			var r: float = sqrt(rng.randf()) * 1.1
			var a: float = rng.randf() * TAU
			var x := cx + cos(a) * r
			var z := cz + sin(a) * r
			var h: float = tall * rng.randf_range(0.55, 1.1) * (1.0 - r * 0.25)
			var basis := Basis(Vector3.UP, rng.randf() * TAU)
			basis = basis.rotated(Vector3.RIGHT, rng.randf_range(-0.15, 0.15))
			basis = basis.scaled(Vector3(1.0, h, 1.0))
			transforms.append(Transform3D(basis, Vector3(x, get_height(x, z) - 0.03, z)))
	_multimesh("Eelgrass", _blade_mesh(), transforms, _mat(eelgrass_material, "res://assets/shaders/aquatic_plant.gdshader"))


func _build_weed(rng: RandomNumberGenerator) -> void:
	var transforms: Array = []
	for i in weed_count:
		var x := rng.randf_range(area_min.x + 2.0, area_max.x - 2.0)
		var z := rng.randf_range(area_min.y + 2.0, area_max.y - 3.0)
		var h: float = rng.randf_range(0.25, 0.6) if _in_lane(x, z, 0.0) else rng.randf_range(0.35, 0.95)
		# Weeds grow in loose patches: add a neighbour or two.
		for k in rng.randi_range(1, 4):
			var px := x + rng.randf_range(-0.4, 0.4)
			var pz := z + rng.randf_range(-0.4, 0.4)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.FORWARD, rng.randf_range(-0.25, 0.25))
			transforms.append(Transform3D(basis.scaled(Vector3(1.0, h * rng.randf_range(0.7, 1.1), 1.0)),
					Vector3(px, get_height(px, pz) - 0.02, pz)))
	_multimesh("Waterweed", _weed_mesh(), transforms, _mat(weed_material, "res://assets/shaders/aquatic_plant.gdshader",
			{"root_color": Color(0.08, 0.14, 0.06), "tip_color": Color(0.22, 0.38, 0.12), "sway_amount": 0.06}))


func _build_pebbles(rng: RandomNumberGenerator) -> void:
	var transforms: Array = []
	for i in pebble_count:
		var x := rng.randf_range(area_min.x + 1.0, area_max.x - 1.0)
		var z := rng.randf_range(area_min.y + 1.0, area_max.y - 2.0)
		var s: float = rng.randf_range(0.03, 0.1)
		transforms.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, get_height(x, z), z)))
	_multimesh("Pebbles", _rock_mesh(rng, 5), transforms, _mat(rock_material, "res://assets/shaders/lakebed.gdshader",
			{"sand_color": Color(0.40, 0.38, 0.33), "mud_color": Color(0.25, 0.24, 0.21), "pattern_scale": 3.0}))


# ------------------------------------------------------------------ branches and stems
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
			st.set_normal(n)
			st.set_uv(Vector2(float(j) / segs, float(i) / maxf(points.size() - 1, 1)))
			st.add_vertex(points[i] + n * float(radii[i]))
	for i in points.size() - 1:
		for j in segs:
			var a: int = start + i * (segs + 1) + j
			var b: int = a + segs + 1
			for idx in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(idx)
	st.set_meta("count", start + points.size() * (segs + 1))


func _build_branches(rng: RandomNumberGenerator) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in branch_count:
		var x := rng.randf_range(area_min.x + 4.0, area_max.x - 4.0)
		var z := rng.randf_range(area_min.y + 4.0, area_max.y - 6.0)
		if _in_lane(x, z, 1.0):
			x += signf(x if x != 0.0 else 1.0) * (clear_lane.x + 2.0)
		var a: float = rng.randf() * TAU
		var dir := Vector3(cos(a), 0.0, sin(a))
		var length: float = rng.randf_range(1.6, 3.2)
		var pts: Array = []
		var radii: Array = []
		for k in 6:
			var t: float = float(k) / 5.0
			var p := Vector3(x, 0.0, z) + dir * (t - 0.5) * length
			p.y = get_height(p.x, p.z) + 0.06 + sin(t * PI) * 0.12
			pts.append(p)
			radii.append(lerpf(0.09, 0.03, t))
		_tube(st, pts, radii, 7)
		# A side twig rising from the middle.
		var mid: Vector3 = pts[2]
		var twig_dir := (dir.rotated(Vector3.UP, rng.randf_range(0.5, 1.0)) + Vector3.UP * 0.5).normalized()
		_tube(st, [mid, mid + twig_dir * 0.5, mid + twig_dir * 0.9 + Vector3.UP * 0.1], [0.04, 0.025, 0.01], 5)
		_obstacles.append({"center": mid, "radius": 0.35})
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.name = "SunkenBranches"
	mi.mesh = st.commit()
	mi.material_override = branch_material if branch_material != null else load("res://assets/materials/bark_material.tres")
	_generated.add_child(mi)


func _build_lily_stems() -> void:
	var parent := get_node_or_null(lily_pad_parent)
	if parent == null:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for pad in parent.get_children():
		if not pad.name.begins_with("LilyPad") or not pad is Node3D:
			continue
		var top: Vector3 = to_local((pad as Node3D).global_position) + Vector3(0.0, -0.01, 0.0)
		var bottom_y := get_height(top.x, top.z)
		var drift := Vector3(sin(top.x) * 0.3, 0.0, cos(top.z) * 0.3)
		var pts: Array = []
		for k in 6:
			var t: float = float(k) / 5.0
			pts.append(Vector3(top.x, lerpf(top.y, bottom_y, t), top.z) + drift * sin(t * PI))
		_tube(st, pts, [0.008, 0.009, 0.009, 0.01, 0.01, 0.012], 5)
		count += 1
	if count == 0:
		return
	var mi := MeshInstance3D.new()
	mi.name = "LilyStems"
	mi.mesh = st.commit()
	if stem_material != null:
		mi.material_override = stem_material
	else:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.28, 0.33, 0.16)
		m.roughness = 0.8
		mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_generated.add_child(mi)


# ------------------------------------------------------------------ surface and light
func _build_underside() -> void:
	var plane := PlaneMesh.new()
	plane.size = water_size
	var mi := MeshInstance3D.new()
	mi.name = "WaterUnderside"
	mi.mesh = plane
	mi.material_override = _mat(underside_material, "res://assets/shaders/water_underside.gdshader")
	mi.position = water_center + Vector3(0.0, -0.01, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = underwater_layer
	_generated.add_child(mi)


func _build_shafts(rng: RandomNumberGenerator) -> void:
	_shafts = Node3D.new()
	_shafts.name = "LightShafts"
	_generated.add_child(_shafts)
	_shafts.position = Vector3(0.0, 0.0, -12.0)
	var material := _mat(shaft_material, "res://assets/shaders/light_shaft.gdshader")
	for i in shaft_count:
		var cyl := CylinderMesh.new()
		cyl.top_radius = rng.randf_range(0.15, 0.35)
		cyl.bottom_radius = cyl.top_radius * rng.randf_range(1.6, 2.4)
		cyl.height = 5.0
		cyl.radial_segments = 10
		cyl.rings = 1
		cyl.cap_top = false
		cyl.cap_bottom = false
		var mi := MeshInstance3D.new()
		mi.mesh = cyl
		mi.material_override = material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = underwater_layer
		var a: float = rng.randf() * TAU
		var r: float = rng.randf_range(0.5, 7.0)
		# Slanted slightly, like sunlight bent by the surface.
		mi.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(10.0), deg_to_rad(-35.0), 0.0)),
				Vector3(cos(a) * r, -2.3, sin(a) * r))
		_shafts.add_child(mi)


# ------------------------------------------------------------------ helpers
func _in_lane(x: float, z: float, margin: float) -> bool:
	return absf(x) < clear_lane.x + margin and z > clear_lane.y - margin and z < clear_lane.z + margin


func _mat(material: Material, shader_path: String, params: Dictionary = {}) -> Material:
	if material != null:
		return material
	var m := ShaderMaterial.new()
	m.shader = load(shader_path)
	for key in params:
		m.set_shader_parameter(key, params[key])
	return m
