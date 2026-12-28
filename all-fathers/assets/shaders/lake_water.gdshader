// Calm lake water: layered procedural ripples, sky reflection through
// a glossy surface, and more opacity at grazing angles (Fresnel).
// Works in the Compatibility renderer (no screen/depth textures needed).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec3 water_color : source_color = vec3(0.09, 0.22, 0.21);
uniform vec3 grazing_color : source_color = vec3(0.32, 0.42, 0.44);
// Opacity when looking straight down (lets the lake bed show near shore).
uniform float opacity : hint_range(0.0, 1.0) = 0.82;
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.22;
uniform float ripple_speed = 0.6;
// Ripples fade out beyond this distance (avoids shimmering far away).
uniform float ripple_fade_distance = 70.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.05;
// 1.0: running water. The ripple pattern drifts with this velocity (world
// x, z in m/s; the FishingSite sets it from the location's current) and
// gets long current lines across it. (0, 0) = the calm lake, unchanged.
uniform vec2 flow = vec2(0.0);
uniform float current_lines : hint_range(0.0, 1.0) = 0.5;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 ripple_slope(vec2 p, float t) {
	vec2 g = vec2(0.0);
	g += vec2(0.80, 0.60) * cos(dot(p, vec2(0.80, 0.60)) * 1.1 + t * 1.1) * 0.50;
	g += vec2(-0.50, 0.87) * cos(dot(p, vec2(-0.50, 0.87)) * 2.3 + t * 1.7) * 0.30;
	g += vec2(0.20, -0.98) * cos(dot(p, vec2(0.20, -0.98)) * 4.7 + t * 2.6) * 0.16;
	g += vec2(-0.94, -0.34) * cos(dot(p, vec2(-0.94, -0.34)) * 8.9 + t * 3.3) * 0.08;
	return g;
}

void fragment() {
	float dist = length(world_pos - CAMERA_POSITION_WORLD);
	float fade = 1.0 - smoothstep(ripple_fade_distance * 0.3, ripple_fade_distance, dist);
	vec2 slope = ripple_slope(world_pos.xz - flow * TIME, TIME * ripple_speed) * ripple_strength * fade;
	float flow_speed = length(flow);
	if (flow_speed > 0.001) {
		// Current lines: waves stretched along the flow, sliding downstream.
		vec2 along = flow / flow_speed;
		vec2 across = vec2(-along.y, along.x);
		vec2 q = world_pos.xz - flow * TIME * 1.6;
		float lines = cos(dot(q, across) * 3.1 + sin(dot(q, along) * 0.35) * 2.0)
				* cos(dot(q, along) * 0.9 + dot(q, across) * 0.4);
		slope += across * lines * current_lines * min(flow_speed, 1.0) * 0.35 * fade;
	}
	vec3 world_normal = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(water_color, grazing_color, fresnel * 0.6);
	ROUGHNESS = roughness_value;
	SPECULAR = 0.7;
	ALPHA = mix(opacity, 1.0, fresnel);
}
