shader_type spatial;
// A soft beam of sunlight under water. Additive, so it only brightens.
// Fades at both ends, at its edges and close to the camera.

render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 shaft_color : source_color = vec4(0.55, 0.75, 0.62, 1.0);
uniform float intensity = 0.16;
uniform float flicker_speed = 0.6;

varying float v_phase;

void vertex() {
	v_phase = MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z * 0.9;
}

void fragment() {
	float along = UV.y;
	float ends = smoothstep(0.0, 0.25, along) * (1.0 - smoothstep(0.55, 1.0, along));
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edges = pow(facing, 2.5);
	float flicker = 0.7 + 0.3 * sin(TIME * flicker_speed + v_phase) * sin(TIME * flicker_speed * 1.7 + v_phase * 2.0);
	float near_fade = smoothstep(0.8, 3.0, -VERTEX.z);
	float far_fade = 1.0 - smoothstep(9.0, 16.0, -VERTEX.z);
	ALBEDO = shaft_color.rgb * intensity * ends * edges * flicker * near_fade * far_fade;
}
