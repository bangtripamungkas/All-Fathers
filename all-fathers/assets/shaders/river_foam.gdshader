// 1.0 Forest River: soft white water where the current breaks around a
// boulder or over a riffle. A flat plane on the surface; streaky noise
// sliding downstream, faded out toward the plane's edges. Cheap and
// unshaded (Compatibility renderer friendly).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 foam_color : source_color = vec4(0.9, 0.94, 0.92, 1.0);
// Downstream velocity (world x, z; m/s).
uniform vec2 flow = vec2(0.5, 0.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.55;
// Stretch of the streaks (along, across the flow).
uniform vec2 streak_scale = vec2(0.8, 2.6);

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float mask = 1.0 - smoothstep(0.35, 1.0, length(uv));
	vec2 along = length(flow) > 0.001 ? normalize(flow) : vec2(1.0, 0.0);
	vec2 across = vec2(-along.y, along.x);
	vec2 q = vec2(dot(world_pos.xz, along), dot(world_pos.xz, across)) * streak_scale;
	q.x -= TIME * length(flow) * 1.8;
	float n = value_noise(q) * 0.6 + value_noise(q * 2.7 + 3.3) * 0.4;
	float streak = smoothstep(0.52, 0.78, n);
	ALBEDO = foam_color.rgb;
	ALPHA = streak * mask * intensity;
}
