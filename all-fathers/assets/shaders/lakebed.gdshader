shader_type spatial;
// Lake bottom and underwater rocks: mud/sand variation, algae on upward
// faces, and animated caustics (light focused by surface ripples), which
// fade with depth. Everything is procedural, no textures.

uniform vec4 sand_color : source_color = vec4(0.42, 0.37, 0.27, 1.0);
uniform vec4 mud_color : source_color = vec4(0.20, 0.18, 0.13, 1.0);
uniform vec4 algae_color : source_color = vec4(0.20, 0.27, 0.13, 1.0);
uniform float algae_amount : hint_range(0.0, 1.0) = 0.35;
uniform float pattern_scale = 0.35;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.95;
uniform vec4 caustic_color : source_color = vec4(0.75, 0.95, 0.85, 1.0);
uniform float caustic_strength = 0.55;
uniform float caustic_scale = 1.4;
uniform float caustic_speed = 0.35;
// Caustics are strongest near the surface (y = 0) and gone at this depth.
uniform float caustic_fade_depth = 4.5;
// 1.0: deeper bed is darker (seen through the water from above: a deep pool
// reads dark). 0 = off (the lake, unchanged).
uniform float depth_darkening : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += value_noise(p) * a;
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

// Bright lines where moving cells meet (Worley F2 - F1), like real caustics.
float caustic_layer(vec2 p, float t) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 h = hash2(cell + o);
			vec2 point = o + 0.5 + 0.4 * sin(t + 6.2831 * h);
			float d = length(point - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return 1.0 - smoothstep(0.0, 0.12, d2 - d1);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = world_pos.xz * pattern_scale;
	float n = fbm(p);
	float fine = value_noise(world_pos.xz * 6.0);
	vec3 col = mix(mud_color.rgb, sand_color.rgb, smoothstep(0.35, 0.65, n));
	col *= 0.85 + 0.3 * fine;
	float up = clamp(world_normal.y, 0.0, 1.0);
	float algae = smoothstep(0.45, 0.75, fbm(p * 2.3 + 4.0)) * algae_amount * smoothstep(0.4, 0.9, up);
	col = mix(col, algae_color.rgb, algae);

	float t = TIME * caustic_speed;
	vec2 cp = world_pos.xz * caustic_scale;
	float c = caustic_layer(cp, t) * caustic_layer(cp * 1.37 + 3.1, t * 1.21 + 1.7);
	c = c * 0.7 + caustic_layer(cp * 0.6 + 7.3, t * 0.8) * 0.3;
	float depth_fade = 1.0 - smoothstep(0.0, caustic_fade_depth, -world_pos.y);
	float caustics = c * caustic_strength * depth_fade * smoothstep(0.0, 0.6, up);

	col *= mix(1.0, exp(-max(-world_pos.y - 0.4, 0.0) * 0.55), depth_darkening);
	ALBEDO = col;
	ROUGHNESS = roughness_value;
	EMISSION = caustic_color.rgb * caustics * (0.4 + col);
}
