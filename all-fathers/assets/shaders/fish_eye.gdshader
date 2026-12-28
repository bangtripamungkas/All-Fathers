shader_type spatial;
// Fish eye: glossy cornea, coloured iris with radial streaks, black pupil.
// The eye mesh's UV is a flat projection: (0.5, 0.5) is the centre of the eye.

#include "res://assets/shaders/fish_swim.gdshaderinc"

uniform vec4 iris_color : source_color = vec4(0.78, 0.62, 0.30, 1.0);
uniform vec4 iris_inner_color : source_color = vec4(0.35, 0.28, 0.16, 1.0);
uniform vec4 rim_color : source_color = vec4(0.10, 0.10, 0.09, 1.0);
uniform float pupil_size : hint_range(0.1, 0.8) = 0.42;
uniform float iris_size : hint_range(0.3, 1.0) = 0.86;
uniform float glow : hint_range(0.0, 2.0) = 0.0;

void vertex() {
	fish_deform(VERTEX, NORMAL, COLOR);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float angle = atan(p.y, p.x);
	float streaks = 0.85 + 0.15 * sin(angle * 23.0) * sin(angle * 7.0 + 1.3);
	vec3 iris = mix(iris_inner_color.rgb, iris_color.rgb, smoothstep(pupil_size, iris_size, r)) * streaks;
	vec3 col = mix(iris, rim_color.rgb, smoothstep(iris_size - 0.04, iris_size + 0.06, r));
	float pupil = 1.0 - smoothstep(pupil_size - 0.04, pupil_size + 0.02, r);
	col = mix(col, vec3(0.01), pupil);
	ALBEDO = col;
	ROUGHNESS = 0.05;
	SPECULAR = 0.9;
	EMISSION = iris * glow * (1.0 - pupil) * (1.0 - smoothstep(iris_size, iris_size + 0.1, r));
}
