shader_type spatial;
// Skin of the Blender-made fish: painted colour, normal and ORM (occlusion,
// roughness, metallic) textures on top of the shared swimming deformation.
// Made by tools/fish_builder/. The procedural fish use fish_body.gdshader.

render_mode cull_back;

#include "res://assets/shaders/fish_swim.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_texture : filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
// Below 1 = wetter, shinier skin.
uniform float roughness_scale : hint_range(0.0, 2.0) = 1.0;
// Silvery shine where the skin turns away from the camera.
uniform vec4 sheen_color : source_color = vec4(0.75, 0.85, 0.95, 1.0);
uniform float sheen_strength : hint_range(0.0, 1.0) = 0.15;

varying float v_jaw;

void vertex() {
	fish_deform(VERTEX, NORMAL, COLOR);
	v_jaw = COLOR.b;
}

void fragment() {
	vec3 orm = texture(orm_texture, UV).rgb;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 col = texture(albedo_texture, UV).rgb * tint.rgb;
	ALBEDO = mix(col, sheen_color.rgb, fres * sheen_strength);
	AO = orm.r;
	ROUGHNESS = clamp(orm.g * roughness_scale, 0.03, 1.0);
	METALLIC = orm.b;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
}
