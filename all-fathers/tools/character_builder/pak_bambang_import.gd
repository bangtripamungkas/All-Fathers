@tool
extends EditorScenePostImport
## Import script for assets/models/father/pak_bambang.glb (made by
## tools/character_builder/blender/build_pak_bambang.py).
## Finishes the materials the glTF export can't describe: alpha-tested hair,
## brows and lashes, the beard's soft (texture) edge, the clear
## lenses, and no shadows from the small face parts.

const ALPHA_SCISSOR := ["Hair", "Eyebrows", "Eyelashes"]
const NO_SHADOW := ["Eyebrows", "Eyelashes", "Eyes", "Teeth", "Tongue", "Beard", "Lenses", "Print"]


func _post_import(scene: Node) -> Object:
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.name in NO_SHADOW:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if mat == null:
				continue
			_finish(mat)
	return scene


func _finish(mat: StandardMaterial3D) -> void:
	var name := mat.resource_name
	if name in ALPHA_SCISSOR:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.45
		mat.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	elif name == "Beard":
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		mat.cull_mode = BaseMaterial3D.CULL_BACK
	elif name == "Print":
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.5
	elif name == "Lens":
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.metallic_specular = 0.8
		mat.roughness = 0.05
	elif name in ["Sarung", "Shirt", "Straw"]:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	else:
		# Opaque parts: nothing the export flagged as blended should stay so.
		if mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and mat.albedo_color.a >= 0.999:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
