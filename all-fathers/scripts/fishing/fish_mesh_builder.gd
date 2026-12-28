@tool
class_name FishMeshBuilder
extends RefCounted
## Builds the procedural fish meshes (body from profile curves, fins, eyes,
## armour plates, teeth, barbels) and their materials.
##
## The results are saved as files, so this only runs when you want to rebuild
## them: open res://tools/rebuild_fish_meshes.gd and use File > Run.
##
## Conventions: head toward +Z, back toward +Y, sizes in meters at real scale.
## Per-vertex COLOR carries animation data (see fish_swim.gdshaderinc).

const MESH_DIR := "res://assets/models/fish/"
const MAT_DIR := "res://assets/materials/fish/"
const BODY_SHADER := "res://assets/shaders/fish_body.gdshader"
const FIN_SHADER := "res://assets/shaders/fish_fin.gdshader"
const EYE_SHADER := "res://assets/shaders/fish_eye.gdshader"

const PART_BODY := 0.0
const PART_PECTORAL := 0.2
const PART_PELVIC := 0.4
const PART_DORSAL := 0.6
const PART_TAIL := 0.8
const PART_EYE := 1.0
const LEFT := 0.0
const CENTER := 0.5
const RIGHT := 1.0

var head_z: float = 0.15
var tail_z: float = -0.15
var body_tail_z: float = -0.1
## Body profile control points: [s, half_height, half_width, center_y],
## s = 0 at the tail end of the body, 1 at the snout.
var profile: Array = []
var squareness: float = 2.2
var belly: float = 0.95
var jaw_start: float = 0.93
var mouth_level: float = -0.2

## Mouth position of the mesh built last (set by commit()).
static var last_mouth: Vector3 = Vector3.ZERO

var _tools: Dictionary = {}
var _counts: Dictionary = {}
var _materials: Dictionary = {}
var _order: Array[String] = []


# ================================================================ public API
## Rebuilds every fish mesh. Materials are only created if missing (so your
## Inspector tweaks survive), unless overwrite_materials is true.
static func rebuild_all(overwrite_materials: bool = false) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MESH_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MAT_DIR))
	for species in ["ikan_nila", "lapisbaja_purba", "ikan_wader"]:
		var mats := species_materials(species, overwrite_materials)
		var mesh: ArrayMesh
		match species:
			"ikan_nila":
				mesh = build_tilapia(mats)
			"lapisbaja_purba":
				mesh = build_armorfish(mats)
			"ikan_wader":
				mesh = build_wader(mats)
		var path: String = MESH_DIR + species + ".res"
		var err := ResourceSaver.save(mesh, path)
		print("FishMeshBuilder: saved %s (%d surfaces, error %d)" % [path, mesh.get_surface_count(), err])


## Loads (or creates) the materials of one species.
static func species_materials(species: String, overwrite: bool = false) -> Dictionary:
	var defs := _material_defs(species)
	var result := {}
	for key in defs:
		var path: String = MAT_DIR + "%s_%s.tres" % [species, key]
		if not overwrite and ResourceLoader.exists(path):
			result[key] = load(path)
			continue
		var def: Dictionary = defs[key]
		var mat := ShaderMaterial.new()
		mat.shader = load(def["shader"])
		for param in def["params"]:
			mat.set_shader_parameter(param, def["params"][param])
		ResourceSaver.save(mat, path)
		mat.take_over_path(path)
		result[key] = mat
	return result


# ================================================================ species
## Nile tilapia (Oreochromis niloticus): deep, laterally compressed body,
## long spiny dorsal fin, squared-off tail with dark vertical stripes. 30 cm.
static func build_tilapia(mats: Dictionary) -> ArrayMesh:
	var b := FishMeshBuilder.new()
	b.head_z = 0.15
	b.tail_z = -0.15
	b.body_tail_z = -0.097
	b.squareness = 2.3
	b.belly = 0.93
	b.jaw_start = 0.955
	b.mouth_level = -0.25
	b.profile = [
		[0.00, 0.0150, 0.0060, 0.000], [0.08, 0.0190, 0.0080, 0.001],
		[0.20, 0.0300, 0.0120, 0.003], [0.35, 0.0430, 0.0160, 0.005],
		[0.50, 0.0505, 0.0180, 0.005], [0.62, 0.0515, 0.0190, 0.004],
		[0.72, 0.0490, 0.0190, 0.002], [0.82, 0.0430, 0.0180, -0.001],
		[0.90, 0.0330, 0.0150, -0.005], [0.95, 0.0230, 0.0110, -0.007],
		[0.985, 0.0120, 0.0070, -0.008], [1.00, 0.0040, 0.0035, -0.008],
	]
	b._materials = mats
	b.add_body("body", 48, 30)
	# Long dorsal fin: soft rear part is taller and swept back, spiny front part low.
	b.add_fin_along("fin", 0.20, 0.80, 0.0, [[0.0, 0.020, 62.0], [0.15, 0.034, 50.0], [0.35, 0.030, 35.0],
			[0.45, 0.022, 28.0], [0.85, 0.021, 24.0], [1.0, 0.010, 20.0]], PART_DORSAL, 22)
	b.add_fin_along("fin", 0.14, 0.36, PI, [[0.0, 0.016, 60.0], [0.3, 0.027, 48.0], [0.8, 0.020, 30.0],
			[1.0, 0.010, 25.0]], PART_DORSAL, 10)
	for side in [-1.0, 1.0]:
		# Pectoral fins: low on the side, behind the gill cover.
		b.add_paired_fin("fin", 0.745, 0.62, side, Vector3(0.0, 0.010, 0.004),
				Vector3(side * 0.45, -0.15, -1.0), 0.034, 0.9, PART_PECTORAL, 9)
		# Pelvic fins: under the chest, pointing back and down.
		b.add_paired_fin("fin", 0.70, 0.86, side, Vector3(0.0, 0.003, 0.012),
				Vector3(side * 0.25, -0.75, -1.0), 0.036, 0.5, PART_PELVIC, 7)
		b.add_eye("eye", 0.875, 0.42, side, 0.0058)
	b.add_tail("fin", 0.016, 0.044, [[-1.0, 0.93], [-0.6, 1.0], [0.0, 0.97], [0.6, 1.0], [1.0, 0.93]], 17)
	return b.commit()


## Ancient Armorfish (fictional): long armoured body with bony scutes, head
## shields, lobed fins, a three-lobed tail, teeth and barbels. ~1.5 m.
static func build_armorfish(mats: Dictionary) -> ArrayMesh:
	var b := FishMeshBuilder.new()
	b.head_z = 0.75
	b.tail_z = -0.80
	b.body_tail_z = -0.47
	b.squareness = 2.7
	b.belly = 0.9
	b.jaw_start = 0.93
	b.mouth_level = -0.3
	b.profile = [
		[0.00, 0.045, 0.035, 0.000], [0.10, 0.060, 0.046, 0.005],
		[0.25, 0.085, 0.070, 0.010], [0.40, 0.105, 0.090, 0.012],
		[0.55, 0.118, 0.100, 0.012], [0.68, 0.120, 0.105, 0.010],
		[0.78, 0.112, 0.102, 0.004], [0.86, 0.094, 0.092, -0.004],
		[0.92, 0.070, 0.074, -0.012], [0.96, 0.048, 0.056, -0.018],
		[0.985, 0.027, 0.034, -0.023], [1.00, 0.008, 0.010, -0.025],
	]
	b._materials = mats
	b.add_body("body", 56, 32)
	# Bony keeled scutes: one row along the back, one along each flank.
	for k in 11:
		var s0: float = 0.18 + k * 0.058
		b.add_patch("plate", s0, s0 + 0.042, -0.2, 0.2, 0.022, true)
	for side_theta in [1.32, TAU - 1.32]:
		for k in 9:
			var s1: float = 0.14 + k * 0.066
			b.add_patch("plate", s1, s1 + 0.045, side_theta - 0.16, side_theta + 0.16, 0.013, true)
	# Head shields and gill-cover plates.
	for row in 3:
		var hs: float = 0.81 + row * 0.055
		b.add_patch("plate", hs, hs + 0.05, -0.62, -0.03, 0.010, false)
		b.add_patch("plate", hs, hs + 0.05, 0.03, 0.62, 0.010, false)
	for side_theta in [1.25, TAU - 1.25]:
		b.add_patch("plate", 0.775, 0.865, side_theta - 0.55, side_theta + 0.45, 0.008, false)
	# Lobed fins (fleshy base + fan), placed far back like ancient lobe-finned fish.
	b.add_fin_along("fin", 0.24, 0.40, 0.0, [[0.0, 0.07, 60.0], [0.4, 0.15, 42.0], [1.0, 0.07, 30.0]], PART_DORSAL, 10)
	b.add_fin_along("fin", 0.20, 0.34, PI, [[0.0, 0.05, 60.0], [0.4, 0.11, 45.0], [1.0, 0.05, 30.0]], PART_DORSAL, 9)
	for side in [-1.0, 1.0]:
		b.add_lobed_fin("body", "fin", 0.76, 0.66, side, Vector3(side * 0.7, -0.35, -0.65), 0.09, 0.17, PART_PECTORAL)
		b.add_lobed_fin("body", "fin", 0.45, 0.88, side, Vector3(side * 0.35, -0.7, -0.65), 0.06, 0.12, PART_PELVIC)
		b.add_eye("eye", 0.905, 0.5, side, 0.021)
		b.add_teeth("teeth", side, 0.935, 0.992, 7, 0.016)
		b.add_barbel("plate", side)
	# Three-lobed tail: the body runs into a small middle lobe.
	b.add_tail("fin", 0.046, 0.21, [[-1.0, 0.92], [-0.65, 0.78], [-0.3, 0.52], [-0.12, 0.6], [0.0, 0.98],
			[0.12, 0.6], [0.3, 0.52], [0.65, 0.78], [1.0, 0.92]], 25)
	b.add_tube("body", [Vector3(0, 0, b.body_tail_z + 0.02), Vector3(0, 0, b.body_tail_z - 0.12),
			Vector3(0, 0, b.body_tail_z - 0.24)], [0.03, 0.02, 0.004], PART_TAIL, CENTER, 0.0, 0.8, 8)
	return b.commit()


## Ikan wader (Rasbora-like minnow): small, slender, silver with a dark
## stripe, forked tail. Ambient school fish, not catchable. 8 cm.
static func build_wader(mats: Dictionary) -> ArrayMesh:
	var b := FishMeshBuilder.new()
	b.head_z = 0.04
	b.tail_z = -0.04
	b.body_tail_z = -0.024
	b.squareness = 2.1
	b.jaw_start = 0.95
	b.profile = [
		[0.00, 0.0030, 0.0016, 0.0], [0.15, 0.0045, 0.0022, 0.0002],
		[0.40, 0.0075, 0.0038, 0.0006], [0.60, 0.0085, 0.0045, 0.0005],
		[0.80, 0.0075, 0.0042, 0.0], [0.93, 0.0050, 0.0030, -0.0004],
		[1.00, 0.0010, 0.0010, -0.0006],
	]
	b._materials = mats
	b.add_body("body", 22, 14)
	b.add_fin_along("fin", 0.45, 0.58, 0.0, [[0.0, 0.004, 50.0], [0.7, 0.008, 30.0], [1.0, 0.003, 20.0]], PART_DORSAL, 5)
	b.add_fin_along("fin", 0.28, 0.40, PI, [[0.0, 0.003, 50.0], [0.7, 0.005, 35.0], [1.0, 0.002, 20.0]], PART_DORSAL, 5)
	for side in [-1.0, 1.0]:
		b.add_paired_fin("fin", 0.8, 0.65, side, Vector3(0.0, 0.002, 0.001),
				Vector3(side * 0.5, -0.2, -1.0), 0.008, 0.6, PART_PECTORAL, 5)
		b.add_eye("eye", 0.89, 0.3, side, 0.0019)
	b.add_tail("fin", 0.0028, 0.0105, [[-1.0, 1.0], [-0.5, 0.72], [0.0, 0.42], [0.5, 0.72], [1.0, 1.0]], 11)
	return b.commit()


# ================================================================ materials
static func _material_defs(species: String) -> Dictionary:
	var defs_101 := FishSpeciesMeshes.material_defs(species)
	if not defs_101.is_empty():
		return defs_101
	match species:
		"ikan_nila":
			var swim := {"head_z": 0.15, "tail_z": -0.15, "wave_count": 0.85, "wave_start": 0.5,
				"wave_amplitude": 0.09, "head_yaw": 0.1, "jaw_drop": 0.006, "pectoral_swing": 0.35}
			return {
				"body": {"shader": BODY_SHADER, "params": _merge(swim, {
					"back_color": Color(0.30, 0.33, 0.27), "side_color": Color(0.60, 0.63, 0.56),
					"belly_color": Color(0.86, 0.86, 0.80), "bar_color": Color(0.24, 0.27, 0.22),
					"bar_count": 8.5, "bar_strength": 0.4, "throat_color": Color(0.78, 0.55, 0.52),
					"throat_strength": 0.3, "scale_style": 0.0, "scales_along": 30.0, "scales_around": 36.0,
					"scale_contrast": 0.16, "scale_relief": 0.55, "head_start": 0.79, "lateral_line": 0.2,
					"mouth_level": -0.25, "metallic_value": 0.35, "roughness_value": 0.32,
					"sheen_color": Color(0.72, 0.82, 0.86), "sheen_strength": 0.3})},
				"fin": {"shader": FIN_SHADER, "params": _merge(swim, {
					"base_color": Color(0.42, 0.44, 0.40), "edge_color": Color(0.66, 0.40, 0.36),
					"ray_color": Color(0.24, 0.25, 0.23), "ray_count": 16.0, "tail_stripes": 0.85,
					"stripe_count": 7.0, "dorsal_spots": 0.55, "stripe_color": Color(0.13, 0.14, 0.13),
					"edge_raggedness": 0.07})},
				"eye": {"shader": EYE_SHADER, "params": _merge(swim, {
					"iris_color": Color(0.82, 0.66, 0.34), "iris_inner_color": Color(0.38, 0.30, 0.18)})},
			}
		"lapisbaja_purba":
			var swim := {"head_z": 0.75, "tail_z": -0.80, "wave_count": 0.65, "wave_start": 0.2,
				"wave_amplitude": 0.065, "head_yaw": 0.06, "jaw_drop": 0.05, "pectoral_swing": 0.22,
				"turn_curve": 0.18, "fin_ripple": 0.04}
			var skin := {
				"back_color": Color(0.17, 0.17, 0.11), "side_color": Color(0.33, 0.31, 0.20),
				"belly_color": Color(0.60, 0.55, 0.42), "bar_strength": 0.0, "throat_strength": 0.1,
				"throat_color": Color(0.55, 0.40, 0.30), "scale_style": 1.0, "scales_along": 34.0,
				"scales_around": 26.0, "scale_contrast": 0.3, "scale_relief": 0.8, "head_start": 0.995,
				"mottle_color": Color(0.58, 0.52, 0.30), "mottle_strength": 0.55, "mottle_scale": 7.0,
				"lateral_line": 0.0, "mouth_level": -0.3, "metallic_value": 0.4, "roughness_value": 0.3,
				"sheen_color": Color(0.55, 0.65, 0.45), "sheen_strength": 0.2}
			return {
				"body": {"shader": BODY_SHADER, "params": _merge(swim, skin)},
				"plate": {"shader": BODY_SHADER, "params": _merge(swim, _merge(skin, {
					"back_color": Color(0.36, 0.31, 0.21), "side_color": Color(0.44, 0.38, 0.26),
					"belly_color": Color(0.52, 0.46, 0.33), "scales_along": 140.0, "scales_around": 90.0,
					"scale_contrast": 0.25, "mottle_strength": 0.3, "metallic_value": 0.3,
					"roughness_value": 0.42, "sheen_strength": 0.1}))},
				"fin": {"shader": FIN_SHADER, "params": _merge(swim, {
					"base_color": Color(0.24, 0.22, 0.15), "edge_color": Color(0.48, 0.27, 0.13),
					"ray_color": Color(0.13, 0.12, 0.08), "ray_count": 11.0, "ray_strength": 0.6,
					"tail_stripes": 0.0, "dorsal_spots": 0.3, "stripe_color": Color(0.1, 0.09, 0.06),
					"edge_raggedness": 0.12, "translucency": 0.2})},
				"eye": {"shader": EYE_SHADER, "params": _merge(swim, {
					"iris_color": Color(0.95, 0.62, 0.16), "iris_inner_color": Color(0.55, 0.25, 0.06),
					"pupil_size": 0.34, "glow": 0.5})},
				"teeth": {"shader": BODY_SHADER, "params": _merge(swim, {
					"back_color": Color(0.86, 0.82, 0.70), "side_color": Color(0.86, 0.82, 0.70),
					"belly_color": Color(0.78, 0.74, 0.62), "bar_strength": 0.0, "scale_contrast": 0.0,
					"scale_relief": 0.0, "throat_strength": 0.0, "lateral_line": 0.0, "head_start": 0.0,
					"metallic_value": 0.0, "roughness_value": 0.3, "sheen_strength": 0.0, "mouth_level": -5.0})},
			}
		_:
			var swim := {"head_z": 0.04, "tail_z": -0.04, "wave_count": 0.95, "wave_start": 0.4,
				"wave_amplitude": 0.1, "head_yaw": 0.1, "jaw_drop": 0.001}
			return {
				"body": {"shader": BODY_SHADER, "params": _merge(swim, {
					"back_color": Color(0.40, 0.42, 0.32), "side_color": Color(0.78, 0.80, 0.76),
					"belly_color": Color(0.92, 0.92, 0.88), "bar_strength": 0.0, "scale_style": 0.0,
					"scales_along": 26.0, "scales_around": 24.0, "scale_contrast": 0.1, "scale_relief": 0.3, "head_start": 0.82,
					"lateral_line": 0.0, "band_strength": 0.75, "band_level": 0.1, "band_width": 0.14,
					"throat_strength": 0.0, "metallic_value": 0.7, "roughness_value": 0.22,
					"sheen_color": Color(0.8, 0.9, 1.0), "sheen_strength": 0.5})},
				"fin": {"shader": FIN_SHADER, "params": _merge(swim, {
					"base_color": Color(0.70, 0.66, 0.48), "edge_color": Color(0.80, 0.55, 0.30),
					"ray_count": 9.0, "ray_strength": 0.3, "edge_raggedness": 0.03})},
				"eye": {"shader": EYE_SHADER, "params": _merge(swim, {
					"iris_color": Color(0.85, 0.86, 0.82), "iris_inner_color": Color(0.5, 0.5, 0.45)})},
			}


static func _merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate()
	out.merge(b, true)
	return out


# ================================================================ geometry
## Body half-height, half-width and centre height at body position s.
func sample_profile(s: float) -> Vector3:
	s = clampf(s, 0.0, 1.0)
	var n: int = profile.size()
	for i in n - 1:
		var a: Array = profile[i]
		var b: Array = profile[i + 1]
		if s <= b[0] or i == n - 2:
			var t: float = (s - a[0]) / maxf(b[0] - a[0], 0.0001)
			var p0: Array = profile[maxi(i - 1, 0)]
			var p3: Array = profile[mini(i + 2, n - 1)]
			var out := Vector3()
			for k in 3:
				out[k] = _catmull(p0[k + 1], a[k + 1], b[k + 1], p3[k + 1], t)
			out.x = maxf(out.x, 0.0003)
			out.y = maxf(out.y, 0.0003)
			return out
	return Vector3(0.001, 0.001, 0.0)


func body_z(s: float) -> float:
	return lerpf(body_tail_z, head_z, s)


## A point on the body surface. theta = 0 on the back, PI/2 on the fish's
## +X side, PI on the belly.
func body_point(s: float, theta: float) -> Vector3:
	var p := sample_profile(s)
	var c := cos(theta)
	var sn := sin(theta)
	var e: float = 2.0 / squareness
	var y: float = signf(c) * pow(absf(c), e) * p.x * (1.0 if c >= 0.0 else belly)
	var x: float = signf(sn) * pow(absf(sn), e) * p.y
	return Vector3(x, p.z + y, body_z(s))


func body_normal(s: float, theta: float) -> Vector3:
	var ds := 0.004
	var dt := 0.02
	var a := body_point(s + ds, theta) - body_point(s - ds, theta)
	var b := body_point(s, theta + dt) - body_point(s, theta - dt)
	var n := b.cross(a).normalized()
	var p := body_point(s, theta)
	var outward := p - Vector3(0.0, sample_profile(s).z, p.z)
	if n.dot(outward) < 0.0:
		n = -n
	return n


func add_body(surface: String, rings: int, sides: int) -> void:
	var P: Array = []
	var UV: Array = []
	var C: Array = []
	var len_total: float = head_z - tail_z
	# Closing rings at both ends (tiny radius) so the body is watertight.
	var s_values: Array = [-0.01]
	for i in rings + 1:
		s_values.append(0.5 - 0.5 * cos(PI * float(i) / float(rings)))
	s_values.append(1.004)
	for s in s_values:
		var row: Array = []
		var uv_row: Array = []
		var col_row: Array = []
		for j in sides + 1:
			var theta: float = TAU * float(j) / float(sides)
			var p: Vector3
			if s < 0.0:
				p = Vector3(0.0, sample_profile(0.0).z, body_tail_z - 0.004 * len_total)
			elif s > 1.0:
				p = Vector3(0.0, sample_profile(1.0).z, head_z)
			else:
				p = body_point(s, theta)
			row.append(p)
			uv_row.append(Vector2(clampf(s, 0.0, 1.0), float(j) / float(sides)))
			var jaw: float = 0.0
			if s > jaw_start:
				jaw = smoothstep(jaw_start, 1.0, minf(s, 1.0)) * clampf((mouth_level - cos(theta)) / 0.35, 0.0, 1.0)
			col_row.append(Color(0.0, PART_BODY, jaw, CENTER))
		P.append(row)
		UV.append(uv_row)
		C.append(col_row)
	var cy_at := func(p: Vector3) -> Vector3:
		var s: float = clampf((p.z - body_tail_z) / (head_z - body_tail_z), 0.0, 1.0)
		var out: Vector3 = p - Vector3(0.0, sample_profile(s).z, p.z)
		if out.length_squared() < 1e-10:
			return Vector3(0.0, 0.0, 1.0 if s > 0.5 else -1.0)
		return out
	_grid(surface, P, UV, C, true, cy_at)


## A raised plate following the body surface (armour, scutes, head shields).
func add_patch(surface: String, s0: float, s1: float, th0: float, th1: float, thickness: float, keel: bool, res: int = 5) -> void:
	var P: Array = []
	var UV: Array = []
	var C: Array = []
	var lift: float = (head_z - tail_z) * 0.0012
	for i in res + 1:
		var u: float = float(i) / res
		var row: Array = []
		var uv_row: Array = []
		var col_row: Array = []
		for j in res + 1:
			var v: float = float(j) / res
			var s: float = lerpf(s0, s1, u)
			var th: float = lerpf(th0, th1, v)
			# Rounded-square outline; outside it the plate sinks into the body.
			var q := Vector2(absf(2.0 * u - 1.0), absf(2.0 * v - 1.0))
			var r: float = pow(pow(q.x, 4.0) + pow(q.y, 4.0), 0.25)
			var dome: float = smoothstep(1.0, 0.72, r)
			var height: float = dome
			if keel:
				height *= (1.0 - absf(2.0 * v - 1.0) * 0.85) * (0.55 + 0.45 * u)
			var offset: float = lift + thickness * height - (1.0 - dome) * lift * 4.0
			row.append(body_point(s, th) + body_normal(s, th) * offset)
			uv_row.append(Vector2(s, th / TAU))
			col_row.append(Color(0.0, PART_BODY, 0.0, CENTER))
		P.append(row)
		UV.append(uv_row)
		C.append(col_row)
	var center_s: float = (s0 + s1) * 0.5
	var center_th: float = (th0 + th1) * 0.5
	var n_center: Vector3 = body_normal(center_s, center_th)
	_grid(surface, P, UV, C, false, func(_p: Vector3) -> Vector3: return n_center)


## A fin attached along the body (dorsal or anal). heights: [t, height, sweep_degrees].
func add_fin_along(surface: String, s0: float, s1: float, theta: float, heights: Array, part: float, count: int, rows: int = 5) -> void:
	var base: Array = []
	var tips: Array = []
	var outward := Vector3.UP if cos(theta) > 0.0 else Vector3.DOWN
	for i in count:
		var t: float = float(i) / float(count - 1)
		var s: float = lerpf(s0, s1, t)
		var h_sweep := _interp(heights, t)
		var p := body_point(s, theta) - outward * 0.0015 * (head_z - tail_z)
		var sweep: float = deg_to_rad(h_sweep.y)
		var dir := outward * cos(sweep) + Vector3.BACK * -1.0 * sin(sweep)
		base.append(p)
		tips.append(p + dir * h_sweep.x)
	_fin_grid(surface, base, tips, part, CENTER, rows)


## A paired fin (pectoral / pelvic) on one side: a short base and a fan of rays.
func add_paired_fin(surface: String, s: float, theta_from_top: float, side: float, base_span: Vector3,
		direction: Vector3, length: float, roundness: float, part: float, count: int) -> void:
	var theta: float = theta_from_top * PI if side > 0.0 else TAU - theta_from_top * PI
	var attach := body_point(s, theta)
	var dir := direction.normalized()
	var fan_axis := base_span.normalized().cross(dir).normalized()
	var base: Array = []
	var tips: Array = []
	for i in count:
		var t: float = float(i) / float(count - 1)
		var p := attach + base_span * (t - 0.5) * 2.0
		var fan: float = (t - 0.5) * 0.6
		var d := dir.rotated(fan_axis, fan)
		var l: float = length * lerpf(1.0, 0.55 + 0.45 * sin(PI * t), roundness)
		base.append(p)
		tips.append(p + d.normalized() * l)
	_fin_grid(surface, base, tips, part, RIGHT if side > 0.0 else LEFT, 4)


## A lobed fin: a fleshy, scaled stalk with a fin fan at its end.
func add_lobed_fin(lobe_surface: String, fin_surface: String, s: float, theta_from_top: float, side: float,
		direction: Vector3, lobe_length: float, fin_length: float, part: float) -> void:
	var theta: float = theta_from_top * PI if side > 0.0 else TAU - theta_from_top * PI
	var attach := body_point(s, theta) - body_normal(s, theta) * 0.01
	var dir := direction.normalized()
	var side_tag: float = RIGHT if side > 0.0 else LEFT
	var lobe_end := attach + dir * lobe_length
	var r0: float = lobe_length * 0.32
	add_tube(lobe_surface, [attach, attach.lerp(lobe_end, 0.5), lobe_end], [r0, r0 * 0.8, r0 * 0.45],
			part, side_tag, 0.0, 0.35, 10)
	var up := Vector3.UP.cross(dir).cross(dir).normalized() * -1.0
	var base: Array = []
	var tips: Array = []
	var count := 9
	for i in count:
		var t: float = float(i) / float(count - 1)
		var p := lobe_end - dir * r0 * 0.6 + up * (t - 0.5) * r0 * 1.6
		var fan: float = (t - 0.5) * 1.1
		var d := (dir + up * fan).normalized()
		base.append(p)
		tips.append(p + d * fin_length * (0.7 + 0.3 * sin(PI * t)))
	_fin_grid(fin_surface, base, tips, part, side_tag, 4, 0.35)


## The tail fin. shape: [y from -1 (bottom) to 1 (top), fraction of the tail length reached].
func add_tail(surface: String, base_half_height: float, tip_half_height: float, shape: Array, count: int) -> void:
	var base: Array = []
	var tips: Array = []
	var cy: float = sample_profile(0.0).z
	var z0: float = body_tail_z + (head_z - tail_z) * 0.012
	var length: float = body_tail_z - tail_z
	for i in count:
		var t: float = float(i) / float(count - 1)
		var y_n: float = lerpf(-1.0, 1.0, t)
		var reach: float = _interp(shape, y_n, true).x
		base.append(Vector3(0.0, cy + y_n * base_half_height, z0))
		tips.append(Vector3(0.0, cy + y_n * tip_half_height, body_tail_z - length * reach))
	_fin_grid(surface, base, tips, PART_TAIL, CENTER, 6)


## An eye: a flattened sphere set into the side of the head.
func add_eye(surface: String, s: float, height: float, side: float, radius: float) -> void:
	var p := sample_profile(s)
	var target_y: float = p.z + p.x * height
	# Find the angle on this side whose height matches.
	var best_theta: float = PI * 0.5
	var best: float = INF
	for k in 64:
		var th: float = PI * float(k) / 63.0
		var d: float = absf(body_point(s, th).y - target_y)
		if d < best:
			best = d
			best_theta = th
	var theta: float = best_theta if side > 0.0 else TAU - best_theta
	var surface_point := body_point(s, theta)
	var n := body_normal(s, theta)
	var center := surface_point - n * radius * 0.35
	var flat := 0.72
	var axis := n
	var up := Vector3.UP - axis * axis.dot(Vector3.UP)
	up = up.normalized()
	var fwd := axis.cross(up).normalized()
	var P: Array = []
	var UV: Array = []
	var C: Array = []
	var side_tag: float = RIGHT if side > 0.0 else LEFT
	for i in 11:
		var a: float = PI * float(i) / 10.0
		var row: Array = []
		var uv_row: Array = []
		var col_row: Array = []
		for j in 17:
			var b: float = TAU * float(j) / 16.0
			var local := Vector3(cos(a) * flat, sin(a) * cos(b), sin(a) * sin(b)) * radius
			row.append(center + axis * local.x + up * local.y + fwd * local.z)
			uv_row.append(Vector2(0.5 + local.z / radius * 0.5 * side, 0.5 - local.y / radius * 0.5))
			col_row.append(Color(0.0, PART_EYE, 0.0, side_tag))
		P.append(row)
		UV.append(uv_row)
		C.append(col_row)
	_grid(surface, P, UV, C, true, func(q: Vector3) -> Vector3: return q - center)


## Conical teeth along the jaw edge on one side.
func add_teeth(surface: String, side: float, s0: float, s1: float, count: int, length: float) -> void:
	for k in count:
		var s: float = lerpf(s0, s1, float(k) / float(count - 1))
		var size: float = length * (0.6 + 0.4 * sin(PI * float(k) / float(count - 1)))
		for jaw in [1.0, -1.0]:
			# Upper teeth sit just above the mouth line, lower teeth just below it.
			var theta: float = acos(clampf(mouth_level + 0.1 * jaw, -1.0, 1.0))
			theta = theta if side > 0.0 else TAU - theta
			var root := body_point(s, theta) - body_normal(s, theta) * size * 0.2
			var tip := root + Vector3(0.0, -size * jaw, 0.0) + body_normal(s, theta) * size * 0.15
			var weight: float = 1.0 if jaw < 0.0 else 0.0
			add_tube(surface, [root, tip], [size * 0.28, 0.0003], PART_BODY, CENTER, 0.0, 0.0, 6, weight)


## A barbel (whisker) hanging under the snout.
func add_barbel(surface: String, side: float) -> void:
	var root := body_point(0.975, PI * (0.82 if side > 0.0 else 1.18))
	var len_total: float = head_z - tail_z
	var mid := root + Vector3(side * 0.01, -0.045, 0.02) * len_total
	var tip := root + Vector3(side * 0.025, -0.075, -0.005) * len_total
	add_tube(surface, [root, mid, tip], [0.006, 0.004, 0.0015], PART_PELVIC, RIGHT if side > 0.0 else LEFT, 0.0, 1.0, 6)


## 1.0.1: a whisker / filament on one side: from body position s (angle
## from the top as a fraction of PI), along direction (x mirrored per side),
## sagging by droop. Catfish barbels, gourami pelvic threads.
func add_whisker(surface: String, s: float, theta_from_top: float, side: float, direction: Vector3,
		length: float, radius: float, droop: float = 0.3, part: float = PART_PELVIC) -> void:
	var theta: float = theta_from_top * PI if side > 0.0 else TAU - theta_from_top * PI
	var root := body_point(s, theta) - body_normal(s, theta) * radius
	var dir := Vector3(direction.x * side, direction.y, direction.z).normalized()
	var pts: Array = []
	var radii: Array = []
	for i in 5:
		var t: float = float(i) / 4.0
		pts.append(root + dir * length * t + Vector3(0.0, -droop * length * t * t, 0.0))
		radii.append(lerpf(radius, radius * 0.3, t))
	add_tube(surface, pts, radii, part, RIGHT if side > 0.0 else LEFT, 0.0, 1.0, 5)


## A tube along points (radius per point).
func add_tube(surface: String, points: Array, radii: Array, part: float, side: float,
		flex_from: float, flex_to: float, segs: int, jaw_weight: float = 0.0) -> void:
	var P: Array = []
	var UV: Array = []
	var C: Array = []
	var n: int = points.size()
	for i in n:
		var a: Vector3 = points[maxi(i - 1, 0)]
		var b: Vector3 = points[mini(i + 1, n - 1)]
		var dir: Vector3 = (b - a).normalized()
		var ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
		var u := dir.cross(ref).normalized()
		var v := dir.cross(u).normalized()
		var t: float = float(i) / float(n - 1)
		var row: Array = []
		var uv_row: Array = []
		var col_row: Array = []
		for j in segs + 1:
			var ang: float = TAU * float(j) / float(segs)
			row.append(points[i] + (u * cos(ang) + v * sin(ang)) * float(radii[i]))
			uv_row.append(Vector2(lerpf(0.3, 0.7, t), float(j) / float(segs)))
			col_row.append(Color(lerpf(flex_from, flex_to, t), part, jaw_weight, side))
		P.append(row)
		UV.append(uv_row)
		C.append(col_row)
	var pts := points
	_grid(surface, P, UV, C, true, func(q: Vector3) -> Vector3:
		var best: Vector3 = pts[0]
		for p in pts:
			if (p as Vector3).distance_squared_to(q) < best.distance_squared_to(q):
				best = p
		return q - best)


func commit() -> ArrayMesh:
	# Where the mouth is (for the FishModel's Mouth marker, 1.0.1).
	last_mouth = Vector3(0.0, sample_profile(1.0).z, head_z - (head_z - tail_z) * 0.01)
	var mesh := ArrayMesh.new()
	for surface in _order:
		var st: SurfaceTool = _tools[surface]
		if surface in ["body", "plate", "teeth"]:
			st.generate_tangents()
		if _materials.has(surface):
			st.set_material(_materials[surface])
		st.commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count() - 1, surface)
	# The swimming wave moves vertices sideways; grow the bounds so the fish
	# is never culled while it is still on screen.
	var aabb := mesh.get_aabb()
	mesh.custom_aabb = aabb.grow((head_z - tail_z) * 0.15)
	return mesh


# ================================================================ helpers
func _fin_grid(surface: String, base: Array, tips: Array, part: float, side: float, rows: int, flex_start: float = 0.0) -> void:
	var P: Array = []
	var UV: Array = []
	var C: Array = []
	for j in rows + 1:
		var f: float = float(j) / float(rows)
		var row: Array = []
		var uv_row: Array = []
		var col_row: Array = []
		for i in base.size():
			row.append((base[i] as Vector3).lerp(tips[i], f))
			uv_row.append(Vector2(f, float(i) / float(base.size() - 1)))
			col_row.append(Color(lerpf(flex_start, 1.0, f), part, 0.0, side))
		P.append(row)
		UV.append(uv_row)
		C.append(col_row)
	_grid(surface, P, UV, C, false, Callable())


## Emits a grid of quads with normals from neighbouring points. If outward is
## valid it returns, for a point, a direction the normal must face.
func _grid(surface: String, P: Array, UV: Array, C: Array, wrap: bool, outward: Callable) -> void:
	var st := _tool(surface)
	var rows: int = P.size()
	var cols: int = (P[0] as Array).size()
	var start: int = _counts[surface]
	var normals: Array = []
	for i in rows:
		for j in cols:
			var i0: int = maxi(i - 1, 0)
			var i1: int = mini(i + 1, rows - 1)
			var j0: int = j - 1
			var j1: int = j + 1
			if wrap:
				if j0 < 0:
					j0 = cols - 2
				if j1 > cols - 1:
					j1 = 1
			else:
				j0 = maxi(j0, 0)
				j1 = mini(j1, cols - 1)
			var du: Vector3 = P[i1][j] - P[i0][j]
			var dv: Vector3 = P[i][j1] - P[i][j0]
			var n := du.cross(dv)
			var p: Vector3 = P[i][j]
			if outward.is_valid():
				var out: Vector3 = outward.call(p)
				if n.length_squared() < 1e-14:
					n = out
				elif n.dot(out) < 0.0:
					n = -n
			if n.length_squared() < 1e-14:
				n = Vector3.UP
			n = n.normalized()
			normals.append(n)
			st.set_normal(n)
			st.set_uv(UV[i][j])
			st.set_color(C[i][j])
			st.add_vertex(p)
	_counts[surface] = start + rows * cols
	for i in rows - 1:
		for j in cols - 1:
			var a: int = i * cols + j
			var b: int = (i + 1) * cols + j
			var c: int = (i + 1) * cols + j + 1
			var d: int = i * cols + j + 1
			var avg: Vector3 = normals[a] + normals[b] + normals[c] + normals[d]
			_quad(st, start, P, cols, a, b, c, d, avg)


func _quad(st: SurfaceTool, start: int, P: Array, cols: int, a: int, b: int, c: int, d: int, facing: Vector3) -> void:
	var pa: Vector3 = P[a / cols][a % cols]
	var pb: Vector3 = P[b / cols][b % cols]
	var pc: Vector3 = P[c / cols][c % cols]
	var pd: Vector3 = P[d / cols][d % cols]
	# Godot treats clockwise triangles as front faces.
	var geometric := (pb - pa).cross(pc - pa) + (pc - pa).cross(pd - pa)
	if geometric.dot(facing) > 0.0:
		for idx in [a, c, b, a, d, c]:
			st.add_index(start + idx)
	else:
		for idx in [a, b, c, a, c, d]:
			st.add_index(start + idx)


func _tool(surface: String) -> SurfaceTool:
	if not _tools.has(surface):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[surface] = st
		_counts[surface] = 0
		_order.append(surface)
	return _tools[surface]


static func _catmull(p0: float, p1: float, p2: float, p3: float, t: float) -> float:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


## Linear interpolation in a table of [t, a, b] rows; returns Vector2(a, b).
static func _interp(table: Array, t: float, single: bool = false) -> Vector2:
	for i in table.size() - 1:
		var a: Array = table[i]
		var b: Array = table[i + 1]
		if t <= b[0] or i == table.size() - 2:
			var f: float = clampf((t - a[0]) / maxf(b[0] - a[0], 0.0001), 0.0, 1.0)
			if single:
				return Vector2(lerpf(a[1], b[1], f), 0.0)
			return Vector2(lerpf(a[1], b[1], f), lerpf(a[2], b[2], f))
	return Vector2.ZERO
