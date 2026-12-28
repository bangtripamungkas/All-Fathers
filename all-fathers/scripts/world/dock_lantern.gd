class_name DockLantern
extends Node3D
## A warm lantern on a short pole for the jetty. It lights the rod, the
## planks and the water right around it at night, with a faint glow pool on
## the water below. It follows the time of day (DayNightLighting): off and
## hidden in daylight, fading in at dusk, gently flickering at night.
## Cheap for mobile: one OmniLight3D without shadows and a short range.
##
## The node's origin is the foot of the pole (stand it on the planks).

@export var lighting: DayNightLighting
@export var light_color: Color = Color(1.0, 0.7, 0.38)
## Light strength at full night.
@export var max_energy: float = 1.7
## How far the light reaches (m): enough for the jetty and nearby water only.
@export var light_range: float = 6.0
@export var attenuation: float = 1.6
## Pole height (m) from its foot to the lamp.
@export var pole_height: float = 1.25
## The lamp switches on below this daylight (0 = night, 1 = midday)...
@export_range(0.0, 1.0) var on_below_daylight: float = 0.36
## ...and is at full strength below this.
@export_range(0.0, 1.0) var full_below_daylight: float = 0.12
@export var flicker: float = 0.06
## Water surface height (for the glow pool).
@export var water_height: float = 0.0
## Glow pool on the water: visual layer 3 (bit 4) = seen from above only.
@export_flags_3d_render var glow_layer: int = 4

## 0 = off .. 1 = fully on (for tests and other scripts).
var intensity: float = 0.0

var _light: OmniLight3D
var _glass_mat: StandardMaterial3D
var _glow: MeshInstance3D
var _glow_mat: StandardMaterial3D
var _lamp_parts: Array[Node3D] = []
var _time: float = 0.0


func _ready() -> void:
	_time = randf() * 10.0
	_build()
	_apply(0.0)


func _process(delta: float) -> void:
	_time += delta
	_apply(delta)


func _apply(_delta: float) -> void:
	var day: float = lighting.get_daylight() if lighting != null else 1.0
	intensity = 1.0 - smoothstep(full_below_daylight, on_below_daylight, day)
	var on: bool = intensity > 0.01
	_light.visible = on
	_glow.visible = on
	var f: float = 1.0 + (sin(_time * 7.3) * 0.5 + sin(_time * 12.9 + 1.3) * 0.3 + sin(_time * 2.1) * 0.2) * flicker
	_light.light_energy = max_energy * intensity * f
	_glass_mat.emission_energy_multiplier = 2.2 * intensity * f
	_glass_mat.albedo_color = Color(0.35, 0.3, 0.22).lerp(light_color, intensity)
	_glow_mat.albedo_color = Color(light_color, 0.16 * intensity * f)


func _build() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.28, 0.2, 0.13)
	wood.roughness = 0.85
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.12, 0.12, 0.11)
	metal.metallic = 0.6
	metal.roughness = 0.45
	_glass_mat = StandardMaterial3D.new()
	_glass_mat.albedo_color = Color(0.35, 0.3, 0.22)
	_glass_mat.emission_enabled = true
	_glass_mat.emission = light_color
	_glass_mat.roughness = 0.2

	var pole := MeshInstance3D.new()
	var pole_mesh := BoxMesh.new()
	pole_mesh.size = Vector3(0.07, pole_height, 0.07)
	pole_mesh.material = wood
	pole.mesh = pole_mesh
	pole.position = Vector3(0.0, pole_height * 0.5, 0.0)
	add_child(pole)
	# A short arm with the lantern hanging from it.
	var arm := MeshInstance3D.new()
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(0.05, 0.05, 0.3)
	arm_mesh.material = wood
	arm.mesh = arm_mesh
	arm.position = Vector3(0.0, pole_height - 0.03, -0.13)
	add_child(arm)
	var lamp := Node3D.new()
	lamp.position = Vector3(0.0, pole_height - 0.2, -0.24)
	add_child(lamp)
	var cap := MeshInstance3D.new()
	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 0.025
	cap_mesh.bottom_radius = 0.085
	cap_mesh.height = 0.06
	cap_mesh.radial_segments = 8
	cap_mesh.material = metal
	cap.mesh = cap_mesh
	cap.position = Vector3(0.0, 0.11, 0.0)
	lamp.add_child(cap)
	var glass := MeshInstance3D.new()
	var glass_mesh := CylinderMesh.new()
	glass_mesh.top_radius = 0.06
	glass_mesh.bottom_radius = 0.06
	glass_mesh.height = 0.16
	glass_mesh.radial_segments = 8
	glass_mesh.material = _glass_mat
	glass.mesh = glass_mesh
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.add_child(glass)
	var base := MeshInstance3D.new()
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.07
	base_mesh.bottom_radius = 0.06
	base_mesh.height = 0.03
	base_mesh.radial_segments = 8
	base_mesh.material = metal
	base.mesh = base_mesh
	base.position = Vector3(0.0, -0.09, 0.0)
	lamp.add_child(base)

	_light = OmniLight3D.new()
	_light.light_color = light_color
	_light.omni_range = light_range
	_light.omni_attenuation = attenuation
	_light.shadow_enabled = false
	_light.light_specular = 0.8
	lamp.add_child(_light)

	# Soft warm pool on the water below (the reflection of the lamp light).
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow_mat.albedo_texture = _radial_texture()
	_glow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var plane := PlaneMesh.new()
	plane.size = Vector2(4.0, 4.0)
	plane.material = _glow_mat
	_glow = MeshInstance3D.new()
	_glow.mesh = plane
	_glow.layers = glow_layer
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.top_level = true
	add_child(_glow)
	_glow.global_position = Vector3(lamp.global_position.x, water_height + 0.015, lamp.global_position.z)


func _radial_texture() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.45))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t
