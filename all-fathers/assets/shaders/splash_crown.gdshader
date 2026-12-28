shader_type spatial;
// Splash crown (0.6.1): an open cylinder that widens and fades, broken into
// spiky streaks of spray. Seen only from above the water - from below it
// would read as a hard shape floating behind the surface.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 color : source_color = vec4(0.92, 0.97, 1.0, 1.0);
uniform float alpha = 0.0;
uniform float water_height = 0.0;
uniform float seed = 0.0;

varying float v_height;

float hash(float n) {
	return fract(sin(n * 127.1 + seed * 31.7) * 43758.5453);
}

void vertex() {
	v_height = VERTEX.y + 0.5; // 0 at the water, 1 at the rim
}

void fragment() {
	float above = smoothstep(water_height - 0.05, water_height + 0.1, CAMERA_POSITION_WORLD.y);
	// Streaks around the crown, each with its own height: a ragged rim.
	float a = UV.x * 22.0;
	float cell = floor(a);
	float f = fract(a);
	float tall = mix(0.45, 1.0, hash(cell));
	float streak = smoothstep(0.5, 0.15, abs(f - 0.5)) * mix(0.6, 1.0, hash(cell + 7.0));
	float rim = 1.0 - smoothstep(tall - 0.25, tall, v_height);
	// Solid sheet near the water, streaks above it.
	float sheet = 1.0 - smoothstep(0.0, 0.35, v_height);
	float body = max(sheet * 0.7, streak * rim);
	// Faces seen edge-on look thicker, faces seen flat look thinner.
	float edge = mix(0.55, 1.0, 1.0 - abs(dot(NORMAL, VIEW)));
	ALBEDO = color.rgb;
	ALPHA = alpha * above * body * edge * color.a;
}
