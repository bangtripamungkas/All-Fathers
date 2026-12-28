shader_type canvas_item;
// Soft dark-teal edges on screen while the camera is under water.

uniform vec4 tint : source_color = vec4(0.02, 0.10, 0.09, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.55;
uniform float softness = 0.75;

void fragment() {
	vec2 p = UV - 0.5;
	p.x *= 1.3;
	float v = smoothstep(softness * 0.45, softness, length(p) * 1.4);
	COLOR = vec4(tint.rgb, v * strength);
}
