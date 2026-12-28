@tool
class_name FishSpeciesMeshes
extends RefCounted
## 1.0.1: the procedural meshes, materials and model scenes of the fish added
## in Prototype 1.0.1, built with FishMeshBuilder. Every species has its own
## body profile, fins, tail and head (not a recoloured copy), readable at
## gameplay distance: silhouettes first, small details second.
##
## Rebuild: res://tools/rebuild_fish_meshes.gd (File > Run) or the headless
## command in FISHING_GAMEPLAY.md. Materials that already exist are kept.
##
## Sizes are real (metres), head toward +Z. model length = head_z - tail_z.

const SCENE_DIR := "res://scenes/fishing/fish/"
const BODY := FishMeshBuilder.BODY_SHADER
const FIN := FishMeshBuilder.FIN_SHADER
const EYE := FishMeshBuilder.EYE_SHADER
## Mujair, Lele and Sapu-sapu are NOT here: they are textured Blender models
## now (tools/fish_builder/), and listing them would overwrite those.
const SPECIES: Array[String] = ["ikan_gurame", "ikan_mas", "ikan_patin",
		"ikan_gabus", "ikan_tawes", "ikan_baung", "ikan_toman"]
## Idle tail beat of the model on its own (catch screen, thumbnails).
const IDLE_TAIL := {"ikan_mujair": 1.5, "ikan_gurame": 0.9, "ikan_lele": 1.6, "ikan_mas": 1.0,
		"ikan_patin": 1.1, "ikan_gabus": 1.2, "ikan_tawes": 2.0, "ikan_baung": 1.2, "ikan_toman": 0.8}


## Builds and saves the mesh, materials and model scene of every 1.0.1
## species (or only those in `only`).
static func rebuild(overwrite_materials: bool = false, only: Array = []) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FishMeshBuilder.MESH_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FishMeshBuilder.MAT_DIR))
	for species in SPECIES:
		if not only.is_empty() and not only.has(species):
			continue
		var mats := FishMeshBuilder.species_materials(species, overwrite_materials)
		var mesh: ArrayMesh = build(species, mats)
		var mesh_path: String = FishMeshBuilder.MESH_DIR + species + ".res"
		var err := ResourceSaver.save(mesh, mesh_path)
		mesh.take_over_path(mesh_path)
		var scene_err := _save_scene(species, mesh, FishMeshBuilder.last_mouth)
		var verts := 0
		for i in mesh.get_surface_count():
			verts += (mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		print("FishSpeciesMeshes: %s  %d surfaces, %d vertices (mesh error %d, scene error %d)" % [species, mesh.get_surface_count(), verts, err, scene_err])


static func build(species: String, mats: Dictionary) -> ArrayMesh:
	match species:
		"ikan_mujair":
			return _mujair(mats)
		"ikan_gurame":
			return _gurame(mats)
		"ikan_lele":
			return _lele(mats)
		"ikan_mas":
			return _mas(mats)
		"ikan_patin":
			return _patin(mats)
		"ikan_gabus":
			return _gabus(mats)
		"ikan_tawes":
			return _tawes(mats)
		"ikan_baung":
			return _baung(mats)
		"ikan_toman":
			return _toman(mats)
	return null


## The model scene: FishModel root, the mesh and a Mouth marker.
static func _save_scene(species: String, mesh: ArrayMesh, mouth: Vector3) -> int:
	var root := Node3D.new()
	root.name = species.trim_prefix("ikan_").capitalize().replace(" ", "")
	root.set_script(load("res://scripts/fishing/fish_model.gd"))
	root.set("idle_tail_frequency", float(IDLE_TAIL.get(species, 1.3)))
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	root.add_child(mi)
	mi.owner = root
	var m := Marker3D.new()
	m.name = "Mouth"
	m.position = mouth
	root.add_child(m)
	m.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	var path: String = SCENE_DIR + species + ".tscn"
	var err := ResourceSaver.save(packed, path)
	root.free()
	return err


static func _new(head: float, tail: float, body_tail: float, profile: Array, mats: Dictionary) -> FishMeshBuilder:
	var b := FishMeshBuilder.new()
	b.head_z = head
	b.tail_z = tail
	b.body_tail_z = body_tail
	b.profile = profile
	b._materials = mats
	return b


# ================================================================ species
## Mozambique tilapia: like Nila but longer and lower, a pointed, slightly
## upturned snout, a dark body and a rounded tail without stripes. 25 cm.
static func _mujair(mats: Dictionary) -> ArrayMesh:
	var b := _new(0.125, -0.125, -0.08, [
		[0.00, 0.0115, 0.0050, 0.000], [0.10, 0.0160, 0.0068, 0.001],
		[0.25, 0.0260, 0.0100, 0.003], [0.40, 0.0340, 0.0135, 0.004],
		[0.55, 0.0375, 0.0150, 0.004], [0.68, 0.0370, 0.0155, 0.003],
		[0.78, 0.0330, 0.0150, 0.001], [0.87, 0.0255, 0.0130, 0.000],
		[0.93, 0.0175, 0.0100, 0.001], [0.975, 0.0095, 0.0065, 0.002],
		[1.00, 0.0035, 0.0030, 0.003]], mats)
	b.squareness = 2.25
	b.belly = 0.95
	b.jaw_start = 0.95
	b.mouth_level = -0.05
	b.add_body("body", 40, 24)
	b.add_fin_along("fin", 0.20, 0.80, 0.0, [[0.0, 0.010, 70.0], [0.12, 0.030, 55.0], [0.3, 0.026, 40.0],
			[0.5, 0.017, 30.0], [0.85, 0.016, 25.0], [1.0, 0.008, 20.0]], FishMeshBuilder.PART_DORSAL, 18)
	b.add_fin_along("fin", 0.15, 0.36, PI, [[0.0, 0.010, 65.0], [0.3, 0.022, 50.0], [1.0, 0.008, 25.0]], FishMeshBuilder.PART_DORSAL, 8)
	for side in [-1.0, 1.0]:
		b.add_paired_fin("fin", 0.74, 0.62, side, Vector3(0.0, 0.008, 0.003), Vector3(side * 0.45, -0.15, -1.0), 0.028, 0.9, FishMeshBuilder.PART_PECTORAL, 7)
		b.add_paired_fin("fin", 0.70, 0.86, side, Vector3(0.0, 0.002, 0.010), Vector3(side * 0.25, -0.75, -1.0), 0.030, 0.5, FishMeshBuilder.PART_PELVIC, 6)
		b.add_eye("eye", 0.87, 0.40, side, 0.0050)
	b.add_tail("fin", 0.012, 0.031, [[-1.0, 0.78], [-0.5, 0.96], [0.0, 1.0], [0.5, 0.96], [1.0, 0.78]], 13)
	return b.commit()


## Giant gourami: a tall oval, very flat body, a small head with a slight
## hump, a long anal fin and long thread-like pelvic fins. 45 cm.
static func _gurame(mats: Dictionary) -> ArrayMesh:
	var b := _new(0.225, -0.225, -0.15, [
		[0.00, 0.024, 0.008, 0.000], [0.10, 0.044, 0.012, 0.002],
		[0.25, 0.078, 0.020, 0.004], [0.40, 0.097, 0.026, 0.006],
		[0.55, 0.102, 0.028, 0.008], [0.68, 0.098, 0.028, 0.010],
		[0.78, 0.085, 0.026, 0.011], [0.87, 0.063, 0.022, 0.010],
		[0.93, 0.042, 0.017, 0.009], [0.975, 0.022, 0.011, 0.010],
		[1.00, 0.006, 0.005, 0.011]], mats)
	b.squareness = 2.4
	b.belly = 0.97
	b.jaw_start = 0.955
	b.mouth_level = 0.0
	b.add_body("body", 44, 26)
	b.add_fin_along("fin", 0.12, 0.66, 0.0, [[0.0, 0.050, 55.0], [0.25, 0.046, 50.0], [0.7, 0.030, 40.0],
			[1.0, 0.012, 30.0]], FishMeshBuilder.PART_DORSAL, 16)
	# The long anal fin from the belly almost to the tail.
	b.add_fin_along("fin", 0.03, 0.62, PI, [[0.0, 0.062, 50.0], [0.3, 0.058, 45.0], [0.8, 0.032, 35.0],
			[1.0, 0.012, 25.0]], FishMeshBuilder.PART_DORSAL, 18)
	for side in [-1.0, 1.0]:
		b.add_paired_fin("fin", 0.75, 0.58, side, Vector3(0.0, 0.016, 0.006), Vector3(side * 0.4, -0.1, -1.0), 0.052, 0.9, FishMeshBuilder.PART_PECTORAL, 7)
		# Thread-like pelvic fins, as long as half the fish.
		b.add_whisker("fin", 0.72, 0.93, side, Vector3(0.1, -0.32, -1.0), 0.2, 0.0028, 0.06, FishMeshBuilder.PART_PELVIC)
		b.add_eye("eye", 0.885, 0.42, side, 0.0085)
	b.add_tail("fin", 0.022, 0.058, [[-1.0, 0.82], [-0.5, 0.97], [0.0, 1.0], [0.5, 0.97], [1.0, 0.82]], 13)
	return b.commit()


## Walking catfish: long and slippery, a broad flat head, four pairs of
## barbels, long low dorsal and anal fins and a small rounded tail. 35 cm.
static func _lele(mats: Dictionary) -> ArrayMesh:
	var b := _new(0.175, -0.175, -0.14, [
		[0.00, 0.0100, 0.0040, 0.000], [0.10, 0.0155, 0.0068, 0.000],
		[0.25, 0.0195, 0.0098, 0.000], [0.45, 0.0215, 0.0135, 0.000],
		[0.62, 0.0215, 0.0160, 0.000], [0.76, 0.0195, 0.0190, -0.001],
		[0.86, 0.0160, 0.0210, -0.001], [0.93, 0.0120, 0.0205, -0.001],
		[0.975, 0.0080, 0.0150, -0.001], [1.00, 0.0030, 0.0060, -0.001]], mats)
	b.squareness = 2.6
	b.belly = 0.9
	b.jaw_start = 0.93
	b.mouth_level = -0.25
	b.add_body("body", 44, 22)
	b.add_fin_along("fin", 0.04, 0.68, 0.0, [[0.0, 0.010, 40.0], [0.5, 0.013, 35.0], [1.0, 0.008, 30.0]], FishMeshBuilder.PART_DORSAL, 22)
	b.add_fin_along("fin", 0.03, 0.50, PI, [[0.0, 0.009, 40.0], [0.5, 0.011, 35.0], [1.0, 0.007, 30.0]], FishMeshBuilder.PART_DORSAL, 16)
	for side in [-1.0, 1.0]:
		b.add_paired_fin("fin", 0.80, 0.70, side, Vector3(0.0, 0.004, 0.003), Vector3(side * 0.6, -0.25, -1.0), 0.020, 0.7, FishMeshBuilder.PART_PECTORAL, 6)
		b.add_paired_fin("fin", 0.50, 0.90, side, Vector3(0.0, 0.002, 0.006), Vector3(side * 0.35, -0.7, -1.0), 0.015, 0.5, FishMeshBuilder.PART_PELVIC, 5)
		b.add_eye("eye", 0.93, 0.35, side, 0.0028)
		# Four pairs of barbels: maxillary (long), nasal, two under the chin.
		b.add_whisker("body", 0.985, 0.62, side, Vector3(0.75, -0.1, -0.65), 0.060, 0.0017, 0.25)
		b.add_whisker("body", 0.975, 0.25, side, Vector3(0.45, 0.35, 0.2), 0.026, 0.0012, 0.2)
		b.add_whisker("body", 0.975, 0.86, side, Vector3(0.35, -0.6, 0.25), 0.032, 0.0013, 0.3)
		b.add_whisker("body", 0.955, 0.93, side, Vector3(0.2, -0.7, 0.1), 0.026, 0.0012, 0.3)
	b.add_tail("fin", 0.008, 0.019, [[-1.0, 0.72], [-0.5, 0.94], [0.0, 1.0], [0.5, 0.94], [1.0, 0.72]], 11)
	return b.commit()


## Common carp: a strong, high-backed body with big golden scales, one long
## dorsal fin with a tall front, two pairs of short barbels, forked tail. 40 cm.
static func _mas(mats: Dictionary) -> ArrayMesh:
	var b := _new(0.20, -0.20, -0.125, [
		[0.00, 0.018, 0.009, 0.000], [0.10, 0.025, 0.012, 0.001],
		[0.25, 0.042, 0.020, 0.004], [0.40, 0.058, 0.026, 0.008],
		[0.55, 0.064, 0.029, 0.009], [0.66, 0.063, 0.030, 0.008],
		[0.76, 0.056, 0.029, 0.005], [0.85, 0.045, 0.026, 0.001],
		[0.92, 0.033, 0.021, -0.003], [0.97, 0.019, 0.014, -0.005],
		[1.00, 0.006, 0.006, -0.006]], mats)
	b.squareness = 2.3
	b.belly = 0.93
	b.jaw_start = 0.95
	b.mouth_level = -0.3
	b.add_body("body", 42, 26)
	b.add_fin_along("fin", 0.30, 0.72, 0.0, [[0.0, 0.016, 30.0], [0.6, 0.024, 40.0], [0.85, 0.045, 40.0],
			[1.0, 0.040, 30.0]], FishMeshBuilder.PART_DORSAL, 16)
	b.add_fin_along("fin", 0.16, 0.28, PI, [[0.0, 0.016, 45.0], [0.6, 0.034, 40.0], [1.0, 0.030, 30.0]], FishMeshBuilder.PART_DORSAL, 6)
	for side in [-1.0, 1.0]:
		b.add_paired_fin("fin", 0.78, 0.72, side, Vector3(0.0, 0.006, 0.004), Vector3(side * 0.5, -0.4, -1.0), 0.040, 0.7, FishMeshBuilder.PART_PECTORAL, 7)
		b.add_paired_fin("fin", 0.56, 0.90, side, Vector3(0.0, 0.003, 0.010), Vector3(side * 0.3, -0.75, -1.0), 0.036, 0.6, FishMeshBuilder.PART_PELVIC, 6)
		b.add_eye("eye", 0.89, 0.38, side, 0.0062)
		b.add_whisker("body", 0.99, 0.72, side, Vector3(0.4, -0.5, 0.3), 0.016, 0.0016, 0.3)
		b.add_whisker("body", 0.975, 0.62, side, Vector3(0.5, -0.4, 0.1), 0.010, 0.0013, 0.3)
	b.add_tail("fin", 0.016, 0.060, [[-1.0, 1.0], [-0.5, 0.72], [0.0, 0.46], [0.5, 0.72], [1.0, 1.0]], 15)
	return b.commit()


## Pangasius catfish: shark-like and silver, a tall triangular dorsal, a
## small adipose fin, a big deeply forked tail, short barbels. 60 cm.
static func _patin(mats: Dictionary) -> ArrayMesh:
	var b := _new(0.30, -0.30, -0.18, [
		[0.00, 0.014, 0.008, 0.000], [0.10, 0.024, 0.013, 0.001],
		[0.25, 0.045, 0.025, 0.003], [0.42, 0.065, 0.035, 0.004],
		[0.58, 0.075, 0.040, 0.004], [0.70, 0.074, 0.041, 0.003],
		[0.80, 0.066, 0.040, 0.001], [0.88, 0.053, 0.036, -0.003],
		[0.94, 0.037, 0.029, -0.007], [0.98, 0.020, 0.018, -0.010],
		[1.00, 0.006, 0.007, -0.011]], mats)
	b.squareness = 2.15
	b.belly = 0.95
	b.jaw_start = 0.95
	b.mouth_level = -0.4
	b.add_body("body", 44, 26)
	b.add_fin_along("fin", 0.58, 0.67, 0.0, [[0.0, 0.092, 38.0], [0.35, 0.085, 42.0], [1.0, 0.018, 30.0]], FishMeshBuilder.PART_DORSAL, 8)
	b.add_fin_along("fin", 0.20, 0.26, 0.0, [[0.0, 0.006, 60.0], [0.5, 0.016, 45.0], [1.0, 0.010, 30.0]], FishMeshBuilder.PART_DORSAL, 5)
	b.add_fin_along("fin", 0.10, 0.45, PI, [[0.0, 0.020, 45.0], [0.6, 0.032, 40.0], [1.0, 0.024, 30.0]], FishMeshBuilder.PART_DORSAL, 12)
	for side in [-1.0, 1.0]:
		b.add_paired_fin("fin", 0.80, 0.70, side, Vector3(0.0, 0.008, 0.006), Vector3(side * 0.55, -0.35, -1.0), 0.075, 0.6, FishMeshBuilder.PART_PECTORAL, 7)
		b.add_paired_fin("fin", 0.52, 0.90, side, Vector3(0.0, 0.004, 0.012), Vector3(side * 0.3, -0.75, -1.0), 0.050, 0.6, FishMeshBuilder.PART_PELVIC, 6)
		b.add_eye("eye", 0.90, -0.05, side, 0.0095)
		b.add_whisker("body", 0.985, 0.66, side, Vector3(0.6, -0.3, -0.5), 0.028, 0.0022, 0.2)
		b.add_whisker("body", 0.97, 0.88, side, Vector3(0.3, -0.7, 0.1), 0.014, 0.0016, 0.2)
	b.add_tail("fin", 0.012, 0.090, [[-1.0, 1.0], [-0.6, 0.78], [-0.2, 0.40], [0.0, 0.32], [0.2, 0.40],
			[0.6, 0.78], [1.0, 1.0]], 17)
	return b.commit()


## Striped snakehead: a long round body, a flat snake-like head with a big
## mouth, very long even dorsal and anal fins, rounded tail. 45 cm.
static func _gabus(mats: Dictionary) -> ArrayMesh:
	var b := _new(0.225, -0.225, -0.17, [
		[0.00, 0.013, 0.008, 0.000], [0.10, 0.019, 0.012, 0.000],
		[0.25, 0.026, 0.017, 0.000], [0.45, 0.031, 0.022, 0.000],
		[0.62, 0.033, 0.025, 0.000], [0.76, 0.031, 0.026, 0.001],
		[0.86, 0.027, 0.026, 0.002], [0.93, 0.021, 0.023, 0.002],
		[0.975, 0.013, 0.016, 0.001], [1.00, 0.004, 0.006, 0.000]], mats)
	b.squareness = 2.5
	b.belly = 0.93
	b.jaw_start = 0.9
	b.mouth_level = -0.1
	b.add_body("body", 44, 24)
	b.add_fin_along("fin", 0.08, 0.74, 0.0, [[0.0, 0.017, 40.0], [0.5, 0.020, 40.0], [1.0, 0.013, 35.0]], FishMeshBuilder.PART_DORSAL, 22)
	b.add_fin_along("fin", 0.06, 0.54, PI, [[0.0, 0.015, 40.0], [0.5, 0.017, 40.0], [1.0, 0.011, 35.0]], FishMeshBuilder.PART_DORSAL, 16)
	for side in [-1.0, 1.0]:
		b.add_paired_fin("fin", 0.80, 0.62, side, Vector3(0.0, 0.010, 0.004), Vector3(side * 0.55, -0.1, -1.0), 0.030, 0.95, FishMeshBuilder.PART_PECTORAL, 8)
		b.add_paired_fin("fin", 0.74, 0.90, side, Vector3(0.0, 0.002, 0.006), Vector3(side * 0.3, -0.7, -1.0), 0.016, 0.6, FishMeshBuilder.PART_PELVIC, 5)
		b.add_eye("eye", 0.94, 0.48, side, 0.0052)
	b.add_tail("fin", 0.011, 0.030, [[-1.0, 0.80], [-0.5, 0.96], [0.0, 1.0], [0.5, 0.96], [1.0, 0.80]], 13)
	return b.commit()


## Silver barb: small and deep-bodied, a small head, a tall pointed dorsal
## on a short base and a deeply forked tail; silver with orange fins. 22 cm.
static func _tawes(mats: Dictionary) -> ArrayMesh:
	var b := _new(0.11, -0.11, -0.062, [
		[0.00, 0.0085, 0.0040, 0.000], [0.10, 0.0140, 0.0060, 0.001],
		[0.25, 0.0260, 0.0090, 0.003], [0.42, 0.0380, 0.0120, 0.006],
		[0.56, 0.0420, 0.0135, 0.007], [0.67, 0.0400, 0.0135, 0.005],
		[0.77, 0.0330, 0.0125, 0.002], [0.86, 0.0240, 0.0110, -0.001],
		[0.93, 0.0160, 0.0085, -0.002], [0.975, 0.0090, 0.0060, -0.003],
		[1.00, 0.0030, 0.0030, -0.003]], mats)
	b.squareness = 2.2
	b.belly = 0.92
	b.jaw_start = 0.955
	b.mouth_level = -0.15
	b.add_body("body", 36, 22)
	b.add_fin_along("fin", 0.50, 0.62, 0.0, [[0.0, 0.034, 28.0], [0.25, 0.033, 36.0], [1.0, 0.006, 25.0]], FishMeshBuilder.PART_DORSAL, 7)
	b.add_fin_along("fin", 0.20, 0.30, PI, [[0.0, 0.016, 40.0], [0.4, 0.018, 36.0], [1.0, 0.005, 25.0]], FishMeshBuilder.PART_DORSAL, 5)
	for side in [-1.0, 1.0]:
		b.add_paired_fin("fin", 0.78, 0.74, side, Vector3(0.0, 0.004, 0.002), Vector3(side * 0.5, -0.4, -1.0), 0.022, 0.6, FishMeshBuilder.PART_PECTORAL, 6)
		b.add_paired_fin("fin", 0.56, 0.90, side, Vector3(0.0, 0.002, 0.006), Vector3(side * 0.3, -0.75, -1.0), 0.020, 0.6, FishMeshBuilder.PART_PELVIC, 5)
		b.add_eye("eye", 0.88, 0.32, side, 0.0048)
	b.add_tail("fin", 0.007, 0.036, [[-1.0, 1.0], [-0.5, 0.66], [0.0, 0.34], [0.5, 0.66], [1.0, 1.0]], 13)
	return b.commit()


## Baung catfish: a broad flat head, very long whiskers, a tall spined
## dorsal, a long low adipose fin and a forked tail. 40 cm.
static func _baung(mats: Dictionary) -> ArrayMesh:
	var b := _new(0.20, -0.20, -0.13, [
		[0.00, 0.010, 0.006, 0.000], [0.10, 0.016, 0.009, 0.001],
		[0.25, 0.026, 0.015, 0.002], [0.42, 0.036, 0.022, 0.003],
		[0.58, 0.041, 0.027, 0.003], [0.70, 0.040, 0.030, 0.002],
		[0.80, 0.035, 0.031, 0.000], [0.88, 0.027, 0.030, -0.002],
		[0.94, 0.019, 0.026, -0.003], [0.98, 0.011, 0.017, -0.003],
		[1.00, 0.004, 0.007, -0.003]], mats)
	b.squareness = 2.4
	b.belly = 0.92
	b.jaw_start = 0.94
	b.mouth_level = -0.25
	b.add_body("body", 42, 24)
	b.add_fin_along("fin", 0.62, 0.70, 0.0, [[0.0, 0.056, 32.0], [0.3, 0.050, 42.0], [1.0, 0.012, 30.0]], FishMeshBuilder.PART_DORSAL, 7)
	b.add_fin_along("fin", 0.20, 0.47, 0.0, [[0.0, 0.004, 60.0], [0.3, 0.012, 45.0], [1.0, 0.010, 30.0]], FishMeshBuilder.PART_DORSAL, 10)
	b.add_fin_along("fin", 0.14, 0.25, PI, [[0.0, 0.016, 45.0], [0.5, 0.024, 40.0], [1.0, 0.016, 30.0]], FishMeshBuilder.PART_DORSAL, 6)
	for side in [-1.0, 1.0]:
		b.add_paired_fin("fin", 0.80, 0.72, side, Vector3(0.0, 0.006, 0.004), Vector3(side * 0.6, -0.3, -1.0), 0.040, 0.5, FishMeshBuilder.PART_PECTORAL, 6)
		b.add_paired_fin("fin", 0.52, 0.90, side, Vector3(0.0, 0.003, 0.008), Vector3(side * 0.35, -0.7, -1.0), 0.026, 0.6, FishMeshBuilder.PART_PELVIC, 5)
		b.add_eye("eye", 0.92, 0.45, side, 0.0045)
		# Very long maxillary whiskers sweeping back past the pectoral fins.
		b.add_whisker("body", 0.985, 0.55, side, Vector3(0.55, 0.0, -1.0), 0.13, 0.0020, 0.12)
		b.add_whisker("body", 0.975, 0.25, side, Vector3(0.4, 0.5, 0.1), 0.030, 0.0013, 0.2)
		b.add_whisker("body", 0.975, 0.86, side, Vector3(0.35, -0.6, 0.0), 0.036, 0.0014, 0.3)
		b.add_whisker("body", 0.955, 0.94, side, Vector3(0.2, -0.7, -0.2), 0.028, 0.0013, 0.3)
	b.add_tail("fin", 0.009, 0.052, [[-1.0, 0.95], [-0.5, 0.68], [0.0, 0.44], [0.5, 0.70], [1.0, 1.0]], 13)
	return b.commit()


## Giant snakehead: a big, heavy predator - thicker and deeper than Gabus,
## a long jaw with teeth, dark blue-black with pale mottling. 80 cm.
static func _toman(mats: Dictionary) -> ArrayMesh:
	var b := _new(0.40, -0.40, -0.30, [
		[0.00, 0.026, 0.015, 0.000], [0.10, 0.040, 0.023, 0.000],
		[0.25, 0.060, 0.035, 0.001], [0.45, 0.075, 0.047, 0.002],
		[0.62, 0.081, 0.053, 0.003], [0.75, 0.077, 0.056, 0.004],
		[0.85, 0.066, 0.057, 0.004], [0.92, 0.052, 0.052, 0.003],
		[0.97, 0.034, 0.038, 0.001], [1.00, 0.011, 0.014, -0.003]], mats)
	b.squareness = 2.45
	b.belly = 0.95
	b.jaw_start = 0.87
	b.mouth_level = -0.05
	b.add_body("body", 48, 26)
	b.add_fin_along("fin", 0.07, 0.72, 0.0, [[0.0, 0.034, 40.0], [0.5, 0.040, 40.0], [1.0, 0.026, 35.0]], FishMeshBuilder.PART_DORSAL, 22)
	b.add_fin_along("fin", 0.05, 0.52, PI, [[0.0, 0.030, 40.0], [0.5, 0.034, 40.0], [1.0, 0.022, 35.0]], FishMeshBuilder.PART_DORSAL, 16)
	for side in [-1.0, 1.0]:
		b.add_paired_fin("fin", 0.80, 0.62, side, Vector3(0.0, 0.020, 0.008), Vector3(side * 0.55, -0.1, -1.0), 0.060, 0.95, FishMeshBuilder.PART_PECTORAL, 8)
		b.add_paired_fin("fin", 0.74, 0.90, side, Vector3(0.0, 0.004, 0.012), Vector3(side * 0.3, -0.7, -1.0), 0.032, 0.6, FishMeshBuilder.PART_PELVIC, 5)
		b.add_eye("eye", 0.945, 0.46, side, 0.0090)
		b.add_teeth("teeth", side, 0.935, 0.99, 6, 0.007)
	b.add_tail("fin", 0.020, 0.064, [[-1.0, 0.80], [-0.5, 0.96], [0.0, 1.0], [0.5, 0.96], [1.0, 0.80]], 13)
	return b.commit()


# ================================================================ materials
static func material_defs(species: String) -> Dictionary:
	match species:
		"ikan_mujair":
			return _defs({"head_z": 0.125, "tail_z": -0.125, "wave_count": 0.85, "wave_start": 0.5,
					"wave_amplitude": 0.09, "head_yaw": 0.1, "jaw_drop": 0.005, "pectoral_swing": 0.35},
				{"back_color": Color(0.11, 0.12, 0.11), "side_color": Color(0.24, 0.26, 0.24),
					"belly_color": Color(0.52, 0.52, 0.48), "bar_color": Color(0.08, 0.09, 0.08), "bar_count": 6.0,
					"bar_strength": 0.18, "throat_color": Color(0.78, 0.78, 0.8), "throat_strength": 0.55,
					"scales_along": 28.0, "scales_around": 32.0, "scale_contrast": 0.2, "scale_relief": 0.6,
					"head_start": 0.8, "lateral_line": 0.15, "mouth_level": -0.05, "metallic_value": 0.25,
					"roughness_value": 0.35, "sheen_color": Color(0.5, 0.6, 0.7), "sheen_strength": 0.3},
				{"base_color": Color(0.16, 0.16, 0.15), "edge_color": Color(0.78, 0.22, 0.14),
					"ray_color": Color(0.08, 0.08, 0.08), "ray_count": 14.0, "dorsal_spots": 0.2,
					"stripe_color": Color(0.05, 0.05, 0.05), "edge_raggedness": 0.06},
				{"iris_color": Color(0.7, 0.45, 0.2), "iris_inner_color": Color(0.3, 0.18, 0.1)})
		"ikan_gurame":
			return _defs({"head_z": 0.225, "tail_z": -0.225, "wave_count": 0.7, "wave_start": 0.5,
					"wave_amplitude": 0.07, "head_yaw": 0.06, "jaw_drop": 0.007, "pectoral_swing": 0.3, "fin_ripple": 0.05},
				{"back_color": Color(0.34, 0.31, 0.27), "side_color": Color(0.60, 0.53, 0.47),
					"belly_color": Color(0.80, 0.74, 0.64), "bar_color": Color(0.30, 0.27, 0.24), "bar_count": 7.0,
					"bar_strength": 0.12, "throat_color": Color(0.85, 0.7, 0.6), "throat_strength": 0.25,
					"scales_along": 24.0, "scales_around": 30.0, "scale_contrast": 0.24, "scale_relief": 0.9,
					"head_start": 0.82, "lateral_line": 0.1, "mouth_level": 0.0, "metallic_value": 0.2,
					"roughness_value": 0.4, "sheen_color": Color(0.85, 0.75, 0.75), "sheen_strength": 0.25,
					"mottle_color": Color(0.42, 0.36, 0.30), "mottle_strength": 0.25, "mottle_scale": 6.0},
				{"base_color": Color(0.46, 0.41, 0.35), "edge_color": Color(0.62, 0.50, 0.40),
					"ray_color": Color(0.32, 0.28, 0.24), "ray_count": 18.0, "dorsal_spots": 0.25,
					"stripe_color": Color(0.2, 0.17, 0.14), "edge_raggedness": 0.05, "translucency": 0.3},
				{"iris_color": Color(0.75, 0.55, 0.3), "iris_inner_color": Color(0.35, 0.25, 0.15)})
		"ikan_lele":
			return _defs({"head_z": 0.175, "tail_z": -0.175, "wave_count": 1.25, "wave_start": 0.18,
					"wave_amplitude": 0.11, "head_yaw": 0.12, "jaw_drop": 0.004, "pectoral_swing": 0.25, "fin_ripple": 0.09},
				{"back_color": Color(0.11, 0.10, 0.09), "side_color": Color(0.24, 0.22, 0.20),
					"belly_color": Color(0.60, 0.56, 0.50), "bar_strength": 0.0, "throat_strength": 0.0,
					"scale_contrast": 0.0, "scale_relief": 0.0, "head_start": 0.0, "lateral_line": 0.15,
					"mouth_level": -0.25, "metallic_value": 0.1, "roughness_value": 0.22,
					"sheen_color": Color(0.6, 0.62, 0.65), "sheen_strength": 0.35,
					"mottle_color": Color(0.32, 0.30, 0.26), "mottle_strength": 0.35, "mottle_scale": 12.0},
				{"base_color": Color(0.14, 0.13, 0.12), "edge_color": Color(0.28, 0.24, 0.2),
					"ray_color": Color(0.08, 0.08, 0.07), "ray_count": 30.0, "ray_strength": 0.3,
					"edge_raggedness": 0.04, "translucency": 0.15},
				{"iris_color": Color(0.55, 0.5, 0.35), "iris_inner_color": Color(0.25, 0.22, 0.15)})
		"ikan_mas":
			return _defs({"head_z": 0.20, "tail_z": -0.20, "wave_count": 0.75, "wave_start": 0.45,
					"wave_amplitude": 0.075, "head_yaw": 0.07, "jaw_drop": 0.008, "pectoral_swing": 0.3},
				{"back_color": Color(0.55, 0.36, 0.10), "side_color": Color(0.88, 0.62, 0.20),
					"belly_color": Color(0.96, 0.86, 0.56), "bar_strength": 0.0, "throat_color": Color(0.95, 0.7, 0.4),
					"throat_strength": 0.2, "scales_along": 20.0, "scales_around": 24.0, "scale_contrast": 0.42,
					"scale_relief": 1.3, "head_start": 0.82, "lateral_line": 0.15, "mouth_level": -0.3,
					"metallic_value": 0.55, "roughness_value": 0.3, "sheen_color": Color(1.0, 0.85, 0.5), "sheen_strength": 0.4},
				{"base_color": Color(0.86, 0.50, 0.16), "edge_color": Color(0.92, 0.36, 0.12),
					"ray_color": Color(0.6, 0.32, 0.1), "ray_count": 16.0, "edge_raggedness": 0.05, "translucency": 0.35},
				{"iris_color": Color(0.9, 0.7, 0.3), "iris_inner_color": Color(0.45, 0.3, 0.1)})
		"ikan_patin":
			return _defs({"head_z": 0.30, "tail_z": -0.30, "wave_count": 0.8, "wave_start": 0.4,
					"wave_amplitude": 0.08, "head_yaw": 0.06, "jaw_drop": 0.01, "pectoral_swing": 0.25},
				{"back_color": Color(0.20, 0.23, 0.26), "side_color": Color(0.62, 0.66, 0.70),
					"belly_color": Color(0.92, 0.92, 0.93), "bar_strength": 0.0, "throat_strength": 0.0,
					"scale_contrast": 0.0, "scale_relief": 0.0, "head_start": 0.0, "lateral_line": 0.3,
					"band_strength": 0.3, "band_level": 0.4, "band_width": 0.12, "mouth_level": -0.4,
					"metallic_value": 0.55, "roughness_value": 0.22, "sheen_color": Color(0.8, 0.86, 0.95), "sheen_strength": 0.45},
				{"base_color": Color(0.34, 0.36, 0.40), "edge_color": Color(0.22, 0.24, 0.28),
					"ray_color": Color(0.2, 0.21, 0.24), "ray_count": 14.0, "edge_raggedness": 0.03, "translucency": 0.4},
				{"iris_color": Color(0.8, 0.8, 0.75), "iris_inner_color": Color(0.4, 0.4, 0.38), "pupil_size": 0.4})
		"ikan_gabus":
			return _defs({"head_z": 0.225, "tail_z": -0.225, "wave_count": 1.1, "wave_start": 0.22,
					"wave_amplitude": 0.1, "head_yaw": 0.1, "jaw_drop": 0.012, "pectoral_swing": 0.35, "fin_ripple": 0.08},
				{"back_color": Color(0.17, 0.15, 0.11), "side_color": Color(0.40, 0.36, 0.28),
					"belly_color": Color(0.86, 0.83, 0.74), "bar_color": Color(0.10, 0.09, 0.07), "bar_count": 11.0,
					"bar_strength": 0.5, "throat_strength": 0.0, "scales_along": 46.0, "scales_around": 30.0,
					"scale_contrast": 0.22, "scale_relief": 0.6, "head_start": 0.88, "lateral_line": 0.1,
					"mouth_level": -0.1, "metallic_value": 0.12, "roughness_value": 0.4, "sheen_strength": 0.15,
					"mottle_color": Color(0.12, 0.10, 0.08), "mottle_strength": 0.45, "mottle_scale": 9.0},
				{"base_color": Color(0.26, 0.23, 0.18), "edge_color": Color(0.40, 0.33, 0.24),
					"ray_color": Color(0.14, 0.12, 0.10), "ray_count": 40.0, "dorsal_spots": 0.5,
					"stripe_color": Color(0.1, 0.08, 0.06), "edge_raggedness": 0.04, "translucency": 0.15},
				{"iris_color": Color(0.85, 0.6, 0.25), "iris_inner_color": Color(0.4, 0.25, 0.1)})
		"ikan_tawes":
			return _defs({"head_z": 0.11, "tail_z": -0.11, "wave_count": 0.9, "wave_start": 0.45,
					"wave_amplitude": 0.1, "head_yaw": 0.1, "jaw_drop": 0.003, "pectoral_swing": 0.35},
				{"back_color": Color(0.38, 0.41, 0.34), "side_color": Color(0.82, 0.82, 0.76),
					"belly_color": Color(0.95, 0.94, 0.90), "bar_strength": 0.0, "throat_strength": 0.0,
					"scales_along": 24.0, "scales_around": 28.0, "scale_contrast": 0.3, "scale_relief": 0.85,
					"head_start": 0.82, "lateral_line": 0.2, "mouth_level": -0.15, "metallic_value": 0.75,
					"roughness_value": 0.2, "sheen_color": Color(0.95, 0.95, 0.8), "sheen_strength": 0.5},
				{"base_color": Color(0.86, 0.64, 0.28), "edge_color": Color(0.92, 0.48, 0.18),
					"ray_color": Color(0.6, 0.4, 0.18), "ray_count": 12.0, "edge_raggedness": 0.03, "translucency": 0.45},
				{"iris_color": Color(0.9, 0.85, 0.65), "iris_inner_color": Color(0.5, 0.45, 0.3)})
		"ikan_baung":
			return _defs({"head_z": 0.20, "tail_z": -0.20, "wave_count": 0.9, "wave_start": 0.35,
					"wave_amplitude": 0.085, "head_yaw": 0.08, "jaw_drop": 0.006, "pectoral_swing": 0.22},
				{"back_color": Color(0.24, 0.23, 0.17), "side_color": Color(0.47, 0.45, 0.39),
					"belly_color": Color(0.85, 0.82, 0.74), "bar_strength": 0.0, "throat_strength": 0.0,
					"scale_contrast": 0.0, "scale_relief": 0.0, "head_start": 0.0, "lateral_line": 0.35,
					"mouth_level": -0.25, "metallic_value": 0.3, "roughness_value": 0.28,
					"sheen_color": Color(0.75, 0.75, 0.65), "sheen_strength": 0.3},
				{"base_color": Color(0.38, 0.31, 0.24), "edge_color": Color(0.58, 0.34, 0.22),
					"ray_color": Color(0.22, 0.18, 0.14), "ray_count": 12.0, "edge_raggedness": 0.04, "translucency": 0.3},
				{"iris_color": Color(0.7, 0.65, 0.45), "iris_inner_color": Color(0.3, 0.28, 0.18)})
		"ikan_toman":
			var swim := {"head_z": 0.40, "tail_z": -0.40, "wave_count": 1.05, "wave_start": 0.25,
					"wave_amplitude": 0.09, "head_yaw": 0.08, "jaw_drop": 0.02, "pectoral_swing": 0.3, "fin_ripple": 0.07}
			var defs := _defs(swim,
				{"back_color": Color(0.06, 0.07, 0.10), "side_color": Color(0.20, 0.23, 0.29),
					"belly_color": Color(0.86, 0.86, 0.84), "bar_strength": 0.0, "throat_strength": 0.0,
					"scales_along": 56.0, "scales_around": 34.0, "scale_contrast": 0.2, "scale_relief": 0.6,
					"head_start": 0.87, "lateral_line": 0.0, "band_strength": 0.85, "band_level": 0.05,
					"band_width": 0.2, "mouth_level": -0.05, "metallic_value": 0.2, "roughness_value": 0.32,
					"sheen_color": Color(0.4, 0.5, 0.75), "sheen_strength": 0.35,
					"mottle_color": Color(0.55, 0.60, 0.64), "mottle_strength": 0.4, "mottle_scale": 14.0},
				{"base_color": Color(0.07, 0.08, 0.11), "edge_color": Color(0.30, 0.36, 0.48),
					"ray_color": Color(0.04, 0.05, 0.07), "ray_count": 40.0, "dorsal_spots": 0.35,
					"stripe_color": Color(0.35, 0.4, 0.45), "edge_raggedness": 0.04, "translucency": 0.12},
				{"iris_color": Color(0.85, 0.18, 0.1), "iris_inner_color": Color(0.4, 0.06, 0.04), "glow": 0.2})
			defs["teeth"] = {"shader": BODY, "params": FishMeshBuilder._merge(swim, {
				"back_color": Color(0.88, 0.85, 0.76), "side_color": Color(0.88, 0.85, 0.76),
				"belly_color": Color(0.8, 0.77, 0.66), "bar_strength": 0.0, "scale_contrast": 0.0,
				"scale_relief": 0.0, "throat_strength": 0.0, "lateral_line": 0.0, "head_start": 0.0,
				"metallic_value": 0.0, "roughness_value": 0.3, "sheen_strength": 0.0, "mouth_level": -5.0})}
			return defs
	return {}


static func _defs(swim: Dictionary, body: Dictionary, fin: Dictionary, eye: Dictionary) -> Dictionary:
	return {
		"body": {"shader": BODY, "params": FishMeshBuilder._merge(swim, body)},
		"fin": {"shader": FIN, "params": FishMeshBuilder._merge(swim, fin)},
		"eye": {"shader": EYE, "params": FishMeshBuilder._merge(swim, eye)},
	}
