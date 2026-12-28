class_name HomePalette
extends RefCounted
## Materials for the 1.1 home, saved in res://assets/materials/home/.
## Most use vertex colours, so one material covers many colours (one draw
## call): the builder tints each shape. Existing files are kept unless
## `overwrite` is true, so hand tweaks in the editor survive a rebuild.

const DIR := "res://assets/materials/home/"

var overwrite: bool = false

var plaster: Material      # walls, fences, pillars (tinted)
var wood: Material         # all wood (tinted light .. dark)
var fabric: Material       # beds, cushions, curtains, rugs (tinted)
var floral: Material       # the master bed's batik-like sheet
var paint: Material        # matte painted things, books, toys, pictures
var gloss: Material        # ceramic, plastic, lacquer, motorbike bodies
var metal: Material        # iron, chrome, zinc roofs (tinted)
var foliage: Material      # leaves, grass tufts, flowers (tinted)
var bark: Material
var stone: Material        # concrete, stepping stones, kerbs (tinted)
var roof_tile: Material    # clay genteng (tinted)
var asphalt: Material
var soil: Material
var glass: Material
var pond_water: Material
var tank_water: Material
var glow: Material         # lamps, screens (unshaded, tinted)
var grass: Material
var floor_living: Material
var floor_kitchen: Material
var floor_terrace: Material
var floor_bath: Material
var floor_bedroom: Material
var bath_wall_tile: Material
var sidewalk: Material


func load_all(overwrite_files: bool = false) -> void:
	overwrite = overwrite_files
	DirAccess.make_dir_recursive_absolute(DIR)
	plaster = _noise("plaster", Color(1, 1, 1), 0.92, 0.012, 0.45, 0.25, Color(0.9, 0.9, 0.9), 0.0, true)
	wood = _noise("wood", Color(1, 1, 1), 0.55, 0.05, 1.4, 0.25, Color(0.78, 0.78, 0.78), 0.0, true, Vector3(1, 8, 1))
	fabric = _noise("fabric", Color(1, 1, 1), 0.95, 0.2, 2.0, 0.35, Color(0.86, 0.86, 0.86), 0.0, true)
	floral = _floral()
	paint = _plain("paint", 0.75, 0.0)
	gloss = _plain("gloss", 0.28, 0.0)
	metal = _plain("metal", 0.4, 0.65)
	foliage = _noise("foliage", Color(1, 1, 1), 0.85, 0.15, 1.5, 0.5, Color(0.75, 0.75, 0.75), 0.0, true)
	(foliage as BaseMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	_save(foliage, "foliage")
	bark = load("res://assets/materials/bark_material.tres")
	stone = _noise("stone", Color(1, 1, 1), 0.95, 0.08, 0.8, 0.35, Color(0.82, 0.82, 0.82), 0.0, true)
	roof_tile = _noise("roof_tile", Color(1, 1, 1), 0.8, 0.06, 1.2, 0.4, Color(0.8, 0.8, 0.8), 0.0, true, Vector3(1, 1, 6))
	asphalt = _noise("asphalt", Color(0.25, 0.25, 0.26), 0.9, 0.3, 1.5, 0.3, Color(0.85, 0.85, 0.85), 0.0, false)
	soil = _noise("soil", Color(0.33, 0.24, 0.16), 1.0, 0.2, 1.2, 0.6, Color(0.75, 0.75, 0.75), 0.0, false)
	glass = load("res://assets/materials/glass_material.tres")
	grass = _noise("grass", Color(0.36, 0.5, 0.24), 1.0, 0.09, 0.6, 0.6, Color(0.78, 0.78, 0.78), 0.0, false)
	pond_water = _water("pond_water", Color(0.16, 0.3, 0.26, 0.82), 0.06)
	tank_water = _water("tank_water", Color(0.45, 0.78, 0.92, 0.35), 0.05)
	glow = _glow()
	floor_living = _tile("floor_living", Color(0.86, 0.8, 0.7), Color(0.86, 0.8, 0.7), 0.0, Color(0.6, 0.55, 0.47), 0.6, 0.2)
	floor_kitchen = _tile("floor_kitchen", Color(0.9, 0.88, 0.84), Color(0.62, 0.6, 0.56), 0.0, Color(0.6, 0.58, 0.54), 0.4, 0.25)
	floor_terrace = _tile("floor_terrace", Color(0.74, 0.55, 0.42), Color(0.66, 0.47, 0.36), 0.5, Color(0.5, 0.42, 0.36), 0.4, 0.5)
	floor_bath = _tile("floor_bath", Color(0.62, 0.68, 0.72), Color(0.55, 0.6, 0.65), 0.5, Color(0.8, 0.82, 0.82), 0.2, 0.25)
	floor_bedroom = _tile("floor_bedroom", Color(0.82, 0.74, 0.62), Color(0.82, 0.74, 0.62), 0.0, Color(0.58, 0.52, 0.44), 0.6, 0.22)
	bath_wall_tile = _tile("bath_wall_tile", Color(0.86, 0.92, 0.95), Color(0.62, 0.78, 0.86), 0.15, Color(0.75, 0.8, 0.82), 0.2, 0.12, true)
	sidewalk = _tile("sidewalk", Color(0.62, 0.6, 0.57), Color(0.55, 0.53, 0.5), 0.3, Color(0.42, 0.4, 0.38), 0.4, 0.9)


func _path(name: String) -> String:
	return DIR + name + ".tres"


func _existing(name: String) -> Material:
	if not overwrite and ResourceLoader.exists(_path(name)):
		return load(_path(name)) as Material
	return null


func _save(mat: Material, name: String) -> Material:
	ResourceSaver.save(mat, _path(name))
	mat.take_over_path(_path(name))
	return mat


func _noise(name: String, color: Color, rough: float, freq: float, uv_scale: float, normal_scale: float,
		dark: Color, metallic: float, vertex_colors: bool, stretch: Vector3 = Vector3.ONE) -> Material:
	var found := _existing(name)
	if found != null:
		return found
	var noise := FastNoiseLite.new()
	noise.frequency = freq
	noise.fractal_octaves = 4
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	grad.colors = PackedColorArray([dark, Color.WHITE])
	var albedo := NoiseTexture2D.new()
	albedo.width = 256
	albedo.height = 256
	albedo.seamless = true
	albedo.noise = noise
	albedo.color_ramp = grad
	var normal := NoiseTexture2D.new()
	normal.width = 256
	normal.height = 256
	normal.seamless = true
	normal.as_normal_map = true
	normal.bump_strength = 1.5
	normal.noise = noise
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.albedo_texture = albedo
	m.roughness = rough
	m.metallic = metallic
	m.normal_enabled = true
	m.normal_scale = normal_scale
	m.normal_texture = normal
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale) * stretch
	if vertex_colors:
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
	return _save(m, name)


func _plain(name: String, rough: float, metallic: float) -> Material:
	var found := _existing(name)
	if found != null:
		return found
	var m := StandardMaterial3D.new()
	m.roughness = rough
	m.metallic = metallic
	m.metallic_specular = 0.5
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	return _save(m, name)


func _floral() -> Material:
	var found := _existing("floral")
	if found != null:
		return found
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.06
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.55, 0.8, 1.0])
	grad.colors = PackedColorArray([Color(0.55, 0.2, 0.12), Color(0.85, 0.5, 0.25), Color(0.95, 0.88, 0.72),
			Color(0.93, 0.86, 0.7), Color(0.45, 0.55, 0.35)])
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	tex.color_ramp = grad
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.95
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(1.6, 1.6, 1.6)
	return _save(m, "floral")


func _water(name: String, color: Color, rough: float) -> Material:
	var found := _existing(name)
	if found != null:
		return found
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	m.roughness = rough
	m.metallic = 0.25
	m.metallic_specular = 0.8
	return _save(m, name)


func _glow() -> Material:
	var found := _existing("glow")
	if found != null:
		return found
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	return _save(m, "glow")


func _tile(name: String, a: Color, b: Color, checker: float, grout: Color, size: float, rough: float, on_walls: bool = false) -> Material:
	var found := _existing(name)
	if found != null:
		return found
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/ceramic_tile.gdshader")
	m.set_shader_parameter("tile_color", a)
	m.set_shader_parameter("tile_color_b", b)
	m.set_shader_parameter("checker_amount", checker)
	m.set_shader_parameter("grout_color", grout)
	m.set_shader_parameter("tile_size", size)
	m.set_shader_parameter("grout_width", 0.02 if size < 0.5 else 0.025)
	m.set_shader_parameter("variation", 0.05)
	m.set_shader_parameter("tile_roughness", rough)
	m.set_shader_parameter("wall_mode", on_walls)
	return _save(m, name)
