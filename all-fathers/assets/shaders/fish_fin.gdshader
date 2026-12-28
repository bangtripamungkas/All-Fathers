shader_type spatial;
// Fish fins: two-sided, fin rays, ragged edge (alpha cut-out, so no sorting
// problems), optional dark stripes across the fin (Nile tilapia tail).
// UV.x runs from the fin base (0) to its edge (1); UV.y runs along the base.

render_mode cull_disabled;

#include "res://assets/shaders/fish_swim.gdshaderinc"

uniform vec4 base_color : source_color = vec4(0.45, 0.47, 0.45, 1.0);
uniform vec4 edge_color : source_color = vec4(0.62, 0.42, 0.40, 1.0);
uniform vec4 ray_color : source_color = vec4(0.25, 0.26, 0.25, 1.0);
uniform float ray_count = 14.0;
uniform float ray_strength : hint_range(0.0, 1.0) = 0.45;
uniform vec4 stripe_color : source_color = vec4(0.12, 0.13, 0.12, 1.0);
uniform float stripe_count = 7.0;
// Which fins get stripes: tail fin (part 0.8) and dorsal/anal (0.6).
uniform float tail_stripes : hint_range(0.0, 1.0) = 0.0;
uniform float dorsal_spots : hint_range(0.0, 1.0) = 0.0;
uniform float translucency : hint_range(0.0, 1.0) = 0.35;
uniform float edge_raggedness : hint_range(0.0, 0.3) = 0.08;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.55;

varying float v_part;

float hash(float x) {
	return fract(sin(x * 91.17) * 43758.5453);
}

void vertex() {
	fish_deform(VERTEX, NORMAL, COLOR);
	v_part = COLOR.g;
}

void fragment() {
	float rays = pow(abs(sin(UV.y * ray_count * 3.14159)), 6.0);
	vec3 col = mix(base_color.rgb, edge_color.rgb, smoothstep(0.45, 1.0, UV.x));
	col = mix(col, ray_color.rgb, rays * ray_strength * smoothstep(0.0, 0.3, UV.x));

	float is_tail = 1.0 - smoothstep(0.05, 0.1, abs(v_part - 0.8));
	float is_dorsal = 1.0 - smoothstep(0.05, 0.1, abs(v_part - 0.6));
	float stripes = smoothstep(0.55, 0.8, sin(UV.x * stripe_count * 3.14159) * 0.5 + 0.5);
	col = mix(col, stripe_color.rgb, stripes * is_tail * tail_stripes * smoothstep(0.05, 0.2, UV.x));
	float spots = smoothstep(0.6, 0.85, sin(UV.x * 9.0) * sin(UV.y * 22.0) * 0.5 + 0.5);
	col = mix(col, stripe_color.rgb, spots * is_dorsal * dorsal_spots);

	// Ragged fin edge between the rays.
	float tear = edge_raggedness * (0.5 + 0.5 * hash(floor(UV.y * ray_count * 2.0)));
	float between = 1.0 - rays;
	float edge_cut = 1.0 - between * tear;
	if (UV.x > edge_cut) {
		discard;
	}

	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = col;
	ROUGHNESS = roughness_value;
	// Thin fins let some light through from behind.
	EMISSION = col * translucency * 0.15;
}
