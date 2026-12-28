shader_type spatial;
// A soft, fish-shaped dark patch just under the water surface: the hint of
// a fish seen from above (FishActivityIndicators). Flat on a PlaneMesh with
// UV.y along the fish (0 = head, 1 = tail). Per-shadow strength and
// softness are instance uniforms.

render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 shadow_color : source_color = vec4(0.01, 0.04, 0.04, 1.0);

instance uniform float strength = 0.0;
instance uniform float softness = 0.5;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Wider at the head end, tapering toward the tail.
	float w = mix(0.55, 0.22, smoothstep(-0.6, 1.0, p.y));
	float d = length(vec2(p.x / w, p.y));
	float a = 1.0 - smoothstep(1.0 - softness, 1.0, d);
	ALBEDO = shadow_color.rgb;
	ALPHA = a * strength;
}
