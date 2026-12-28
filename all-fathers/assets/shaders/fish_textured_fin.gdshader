shader_type spatial;
// Fins of the Blender-made fish: same textures as fish_textured_body, two
// sided, with the torn edge cut out by the colour texture's alpha.

render_mode cull_disabled;

#include "res://assets/shaders/fish_swim.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm_texture : filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform float roughness_scale : hint_range(0.0, 2.0) = 1.0;
// Thin fins let some light through.
uniform float translucency : hint_range(0.0, 1.0) = 0.35;

void vertex() {
	fish_deform(VERTEX, NORMAL, COLOR);
}

void fragment() {
	vec4 tex = texture(albedo_texture, UV);
	if (tex.a < 0.5) {
		discard;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = tex.rgb * tint.rgb;
	ROUGHNESS = clamp(texture(orm_texture, UV).g * roughness_scale, 0.03, 1.0);
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	EMISSION = ALBEDO * translucency * 0.15;
}
