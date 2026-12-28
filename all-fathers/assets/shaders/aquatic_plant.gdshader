shader_type spatial;
// Underwater plants (eelgrass ribbons, waterweed sprigs). The blades sway in
// a slow current; UV.y runs from the root (0) to the tip (1). Works with
// MultiMesh: each instance sways with its own phase from its position.

render_mode cull_disabled;

uniform vec4 root_color : source_color = vec4(0.10, 0.17, 0.07, 1.0);
uniform vec4 tip_color : source_color = vec4(0.32, 0.45, 0.16, 1.0);
uniform float sway_amount = 0.12;
uniform float sway_speed = 0.8;
uniform vec2 current_direction = vec2(0.6, 0.3);
uniform float translucency : hint_range(0.0, 1.0) = 0.3;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.7;
// Fish swimming past push the blades aside (0.6). Set every frame by
// FishActivityIndicators: xyz = position, w = strength (0 = none).
global uniform vec4 fish_stir_0;
global uniform vec4 fish_stir_1;
global uniform vec4 fish_stir_2;
uniform float stir_radius = 0.9;
uniform float stir_amount = 0.22;

vec3 stir_push(vec3 world, vec4 stir) {
	vec3 d = world - stir.xyz;
	d.y *= 0.5;
	float dist = length(d);
	float f = stir.w * (1.0 - smoothstep(0.0, stir_radius, dist));
	vec2 away = dist > 0.001 ? normalize(d.xz) : vec2(0.0);
	return vec3(away.x, 0.0, away.y) * f;
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = dot(origin.xz, vec2(1.3, 0.7));
	float h = UV.y;
	float bend = h * h;
	float wave = sin(TIME * sway_speed + phase + h * 2.5);
	float wave2 = cos(TIME * sway_speed * 0.73 + phase * 1.7 + h * 1.5);
	vec3 offset_world = vec3(current_direction.x * (0.6 + wave) + wave2 * 0.3, 0.0,
			current_direction.y * (0.6 + wave) - wave2 * 0.3) * sway_amount * bend;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 stir = stir_push(world, fish_stir_0) + stir_push(world, fish_stir_1) + stir_push(world, fish_stir_2);
	offset_world += stir * stir_amount * bend * (1.0 + 0.3 * sin(TIME * 6.0 + phase));
	// Convert the world-space push into the instance's local space.
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * offset_world);
}

void fragment() {
	vec3 col = mix(root_color.rgb, tip_color.rgb, smoothstep(0.0, 1.0, UV.y));
	// Darker midrib along the blade.
	col *= 0.85 + 0.15 * smoothstep(0.0, 0.3, abs(UV.x - 0.5));
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = col;
	ROUGHNESS = roughness_value;
	EMISSION = col * translucency * 0.25;
}
