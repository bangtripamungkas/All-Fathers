extends SceneTree
## Turns the Blender fish (tools/fish_builder/blender/<id>.glb) into the game's
## mesh, materials and model scene. Run it after build_fish.py:
##
##   godot --headless --path . --import
##   godot --headless --path . -s res://tools/fish_builder/convert_fish.gd
##
## Writes assets/models/fish/<id>.res (with lower-detail versions for distant
## fish), assets/materials/fish/<id>_skin.tres and _fins.tres (kept if they
## exist, so Inspector tweaks survive; add "-- --reset-materials" to remake
## them) and scenes/fishing/fish/<id>.tscn.

const GLB_DIR := "res://tools/fish_builder/blender/"
const BODY_SHADER := "res://assets/shaders/fish_textured_body.gdshader"
const FIN_SHADER := "res://assets/shaders/fish_textured_fin.gdshader"

## Swimming values as in FishSpeciesMeshes.material_defs, plus the look.
const SPECIES := {
	"ikan_mujair": {"idle": 1.5, "mouth": Vector3(0.0, -0.0105, 0.1225),
		"swim": {"head_z": 0.125, "tail_z": -0.125, "wave_count": 0.85, "wave_start": 0.5, "wave_amplitude": 0.09,
			"head_yaw": 0.1, "jaw_drop": 0.004, "pectoral_swing": 0.35},
		"skin": {"sheen_color": Color(0.80, 0.86, 0.84), "sheen_strength": 0.18}, "fins": {"translucency": 0.35}},
	"ikan_lele": {"idle": 1.6, "mouth": Vector3(0.0, -0.0045, 0.1715),
		"swim": {"head_z": 0.175, "tail_z": -0.175, "wave_count": 1.25, "wave_start": 0.18, "wave_amplitude": 0.11,
			"head_yaw": 0.12, "jaw_drop": 0.004, "pectoral_swing": 0.25, "fin_ripple": 0.09},
		"skin": {"sheen_color": Color(0.62, 0.64, 0.68), "sheen_strength": 0.16}, "fins": {"translucency": 0.15}},
	"ikan_sapu_sapu": {"idle": 1.0, "mouth": Vector3(0.0, -0.019, 0.145),
		"swim": {"head_z": 0.17, "tail_z": -0.17, "wave_count": 0.7, "wave_start": 0.5, "wave_amplitude": 0.075,
			"head_yaw": 0.05, "jaw_drop": 0.0, "pectoral_swing": 0.15, "fin_ripple": 0.04, "turn_curve": 0.17},
		"skin": {"sheen_strength": 0.05}, "fins": {"translucency": 0.3}},
}


func _initialize() -> void:
	var reset := OS.get_cmdline_user_args().has("--reset-materials")
	var failed := 0
	for id: String in SPECIES:
		failed += 0 if _convert(id, SPECIES[id], reset) else 1
	quit(failed)


func _convert(id: String, def: Dictionary, reset: bool) -> bool:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(GLB_DIR + id + ".glb"), state)
	if err != OK or state.meshes.is_empty():
		push_error("%s: cannot read the glb (%d)" % [id, err])
		return false
	var source: ImporterMesh = state.meshes[0].mesh
	var mats := [_material(id, "skin", BODY_SHADER, def, reset), _material(id, "fins", FIN_SHADER, def, reset)]
	var out := ImporterMesh.new()
	for i in source.get_surface_count():
		var st := SurfaceTool.new()
		st.create_from_arrays(source.get_surface_arrays(i))
		st.generate_tangents()
		var fins: bool = source.get_surface_name(i).contains("fin") or i == 1
		out.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, mats[1 if fins else 0], "fin" if fins else "body")
	out.generate_lods(60.0, 25.0, [])
	var mesh: ArrayMesh = out.get_mesh()
	# The swimming wave moves vertices sideways: grow the bounds so the fish is
	# never culled while it is still on screen.
	var length: float = def["swim"]["head_z"] - def["swim"]["tail_z"]
	mesh.custom_aabb = mesh.get_aabb().grow(length * 0.15)
	var path: String = "res://assets/models/fish/%s.res" % id
	err = ResourceSaver.save(mesh, path)
	mesh.take_over_path(path)

	var root := Node3D.new()
	root.name = id.trim_prefix("ikan_").to_pascal_case()
	root.set_script(load("res://scripts/fishing/fish_model.gd"))
	root.set("idle_tail_frequency", def["idle"])
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	root.add_child(mi)
	mi.owner = root
	var mouth := Marker3D.new()
	mouth.name = "Mouth"
	mouth.position = def["mouth"]
	root.add_child(mouth)
	mouth.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	var scene_err := ResourceSaver.save(packed, "res://scenes/fishing/fish/%s.tscn" % id)
	root.free()
	var verts := 0
	for i in mesh.get_surface_count():
		verts += mesh.surface_get_array_len(i)
	print("convert_fish: %s  %d surfaces, %d vertices, LODs %d (mesh %d, scene %d)" % [id, mesh.get_surface_count(), verts, out.get_surface_lod_count(0), err, scene_err])
	return err == OK and scene_err == OK


func _material(id: String, kind: String, shader: String, def: Dictionary, reset: bool) -> ShaderMaterial:
	var path := "res://assets/materials/fish/%s_%s.tres" % [id, kind]
	if not reset and ResourceLoader.exists(path):
		return load(path)
	var mat := ShaderMaterial.new()
	mat.shader = load(shader)
	for group in ["swim", kind]:
		for param in def[group]:
			mat.set_shader_parameter(param, def[group][param])
	for map in ["albedo", "normal", "orm"]:
		mat.set_shader_parameter(map + "_texture", load("res://assets/textures/fish/%s_%s.png" % [id, map]))
	ResourceSaver.save(mat, path)
	mat.take_over_path(path)
	return mat
