shader_type spatial;
// Fish skin: countershading, vertical bars, scales (round or armour plates),
// gill-cover line, mouth line and optional mottling. Swimming comes from
// fish_swim.gdshaderinc. UV.x runs from the tail (0) to the snout (1),
// UV.y runs around the body starting at the back (0 = top, 0.5 = belly).

render_mode cull_back;

#include "res://assets/shaders/fish_swim.gdshaderinc"

uniform vec4 back_color : source_color = vec4(0.28, 0.33, 0.30, 1.0);
uniform vec4 side_color : source_color = vec4(0.58, 0.62, 0.58, 1.0);
uniform vec4 belly_color : source_color = vec4(0.86, 0.86, 0.80, 1.0);
uniform vec4 bar_color : source_color = vec4(0.22, 0.26, 0.24, 1.0);
uniform float bar_count = 8.0;
uniform float bar_strength : hint_range(0.0, 1.0) = 0.35;
uniform vec4 throat_color : source_color = vec4(0.80, 0.62, 0.58, 1.0);
uniform float throat_strength : hint_range(0.0, 1.0) = 0.25;

// 0 = round overlapping scales, 1 = diamond-shaped armour plates.
uniform float scale_style : hint_range(0.0, 1.0, 1.0) = 0.0;
uniform float scales_along = 30.0;
uniform float scales_around = 34.0;
uniform float scale_contrast : hint_range(0.0, 1.0) = 0.35;
uniform float scale_relief : hint_range(0.0, 3.0) = 1.0;
uniform float scale_normal_strength = 5.0;
uniform float head_start = 0.78;      // UV.x where the scale-less head begins
uniform vec4 gill_color : source_color = vec4(0.18, 0.20, 0.18, 1.0);

uniform vec4 mottle_color : source_color = vec4(0.55, 0.50, 0.32, 1.0);
uniform float mottle_strength : hint_range(0.0, 1.0) = 0.0;
uniform float mottle_scale = 9.0;

uniform float lateral_line : hint_range(0.0, 1.0) = 0.25;
// A dark horizontal band along the flank (minnows).
uniform float band_strength : hint_range(0.0, 1.0) = 0.0;
uniform float band_level = 0.1;
uniform float band_width = 0.14;
uniform float mouth_level = -0.2;     // height of the mouth line (-1 belly .. 1 back)
uniform float metallic_value : hint_range(0.0, 1.0) = 0.35;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.35;
uniform vec4 sheen_color : source_color = vec4(0.75, 0.85, 0.95, 1.0);
uniform float sheen_strength : hint_range(0.0, 1.0) = 0.25;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Smooth blotchy noise: three rotated octaves.
float fbm(vec2 p) {
	float v = value_noise(p) * 0.55;
	p = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * p * 2.03 + 7.1;
	v += value_noise(p) * 0.3;
	p = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * p * 2.01 + 3.7;
	v += value_noise(p) * 0.15;
	return v;
}

// Height of the scale pattern (1 = raised middle of a scale, 0 = groove).
float scale_height(vec2 uv) {
	vec2 g = vec2(uv.x * scales_along, uv.y * scales_around);
	if (scale_style < 0.5) {
		// Round scales in offset rows; each overlaps the one behind it.
		float row = floor(g.y);
		g.x += mod(row, 2.0) * 0.5;
		vec2 f = fract(g) - 0.5;
		float d = length(vec2(f.x + 0.18, f.y * 1.1));
		return 1.0 - smoothstep(0.32, 0.62, d) + 0.25 * f.x;
	}
	// Diamond (rhombic) armour plates: rotate the grid 45 degrees.
	vec2 r = vec2(g.x + g.y, g.x - g.y) * 0.7071;
	vec2 f = abs(fract(r) - 0.5);
	float edge = max(f.x, f.y);
	return 1.0 - smoothstep(0.36, 0.5, edge);
}

varying float v_jaw;

void vertex() {
	fish_deform(VERTEX, NORMAL, COLOR);
	v_jaw = COLOR.b;
}

void fragment() {
	float back = cos(UV.y * 6.2831853);          // 1 on the back, -1 on the belly
	float sides = 1.0 - abs(back);

	vec3 col = mix(side_color.rgb, back_color.rgb, smoothstep(0.35, 0.95, back));
	col = mix(col, belly_color.rgb, smoothstep(-0.3, -0.85, back));

	// Vertical bars on the flanks.
	float bars = smoothstep(0.35, 0.85, sin(UV.x * bar_count * 3.14159 + 0.6) * 0.5 + 0.5);
	bars *= smoothstep(0.05, 0.25, UV.x) * (1.0 - smoothstep(head_start - 0.05, head_start + 0.02, UV.x));
	bars *= smoothstep(-0.55, 0.1, back);
	col = mix(col, bar_color.rgb, bars * bar_strength);

	// Mottled spots.
	float m = fbm(vec2(UV.x * mottle_scale * 2.5, UV.y * mottle_scale * 1.6));
	m = smoothstep(0.5, 0.68, m) * mottle_strength * smoothstep(-0.7, 0.2, back);
	col = mix(col, mottle_color.rgb, m);

	// Scales: everywhere except the head.
	float body_mask = 1.0 - smoothstep(head_start - 0.04, head_start + 0.01, UV.x);
	float h = scale_height(UV);
	float e = 0.0025;
	float hx = scale_height(UV + vec2(e, 0.0)) - h;
	float hy = scale_height(UV + vec2(0.0, e)) - h;
	// Scales darken the grooves; the head gets the same average tone so there is no hard edge.
	col *= mix(1.0 - scale_contrast * 0.45, mix(1.0 - scale_contrast, 1.0, h), body_mask);

	// Gill cover edge: a dark curved line just behind the head.
	float gill_u = head_start + 0.015 * cos(UV.y * 6.2831853 * 2.0);
	float gill = (1.0 - smoothstep(0.0, 0.01, abs(UV.x - gill_u))) * (1.0 - smoothstep(0.55, 0.8, abs(back)));
	col = mix(col, gill_color.rgb, gill * 0.7);

	// Pinkish throat and gill area.
	float throat = smoothstep(head_start - 0.1, head_start + 0.05, UV.x) * smoothstep(0.0, -0.8, back);
	col = mix(col, throat_color.rgb, throat * throat_strength);

	// Lateral line along the flanks.
	float lat = (1.0 - smoothstep(0.0, 0.05, abs(back - 0.35))) * body_mask * lateral_line;
	col = mix(col, col * 0.6, lat);
	float band = (1.0 - smoothstep(band_width * 0.5, band_width, abs(back - band_level)))
			* smoothstep(0.05, 0.2, UV.x) * (1.0 - smoothstep(head_start, head_start + 0.05, UV.x));
	col = mix(col, bar_color.rgb * 0.5, band * band_strength);

	// Mouth line around the snout, darker inside when the jaw opens.
	float mouth = smoothstep(0.955, 0.985, UV.x) * (1.0 - smoothstep(0.0, 0.09, abs(back - mouth_level)));
	col = mix(col, vec3(0.05, 0.04, 0.04), clamp(mouth + v_jaw * jaw_open * 0.8, 0.0, 1.0));

	// Silvery sheen at grazing angles.
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	col += sheen_color.rgb * fres * sheen_strength * sides;

	ALBEDO = col;
	METALLIC = metallic_value * mix(0.6, 1.0, sides);
	ROUGHNESS = clamp(roughness_value + (1.0 - h) * 0.2 * body_mask + 0.15 * (1.0 - body_mask), 0.0, 1.0);
	vec2 slope = vec2(hx, hy) * scale_relief * scale_normal_strength * body_mask;
	NORMAL_MAP = normalize(vec3(0.5 - slope.x, 0.5 - slope.y, 1.0));
	NORMAL_MAP_DEPTH = 0.6;
}
