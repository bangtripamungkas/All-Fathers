shader_type spatial;
// The water surface seen from below. Inside "Snell's window" (looking
// steeply upward) the bright sky shows through; at shallower angles the
// surface acts like a dark green mirror (total internal reflection).
// This plane only draws its back face, so it is invisible from above.

render_mode unshaded, cull_front, blend_mix, depth_draw_never, shadows_disabled;

uniform vec4 window_color : source_color = vec4(0.78, 0.92, 0.88, 1.0);
uniform vec4 mirror_color : source_color = vec4(0.07, 0.19, 0.17, 1.0);
// Cosine of the half-angle of Snell's window (about 48.6 degrees).
uniform float window_cosine = 0.66;
uniform float ripple_scale = 1.6;
uniform float ripple_speed = 0.9;
uniform float sparkle = 0.35;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 view_world = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	// VIEW points from the surface back to the camera (downward when we look up).
	float looking_up = clamp(-view_world.y, 0.0, 1.0);
	vec2 p = world_pos.xz * ripple_scale;
	float t = TIME * ripple_speed;
	float ripple = sin(p.x * 1.7 + t) * sin(p.y * 1.3 - t * 0.8) + 0.5 * sin((p.x + p.y) * 2.3 + t * 1.4);
	float window = smoothstep(window_cosine - 0.06, window_cosine + 0.08, looking_up + ripple * 0.03);
	vec3 col = mix(mirror_color.rgb, window_color.rgb, window);
	col += window * sparkle * pow(max(ripple, 0.0), 3.0) * 0.5;
	ALBEDO = col;
	ALPHA = mix(0.92, 0.55, window);
}
