// 1.0 Forest River banks: vertex colours (gravel, mud, sand, grass, leaf
// litter, earth - painted by RiverBanks) with procedural detail, darker and
// glossy where the ground is wet at the waterline.
// Compatibility renderer friendly (no textures needed).
shader_type spatial;

uniform float detail_scale = 0.9;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.38;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.93;
// Height band above the water that looks wet (m).
uniform float wet_height = 0.3;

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
	vec2 p = world_pos.xz * detail_scale;
	float n = value_noise(p) * 0.55 + value_noise(p * 4.3 + 7.1) * 0.3 + value_noise(p * 13.0) * 0.15;
	vec3 col = COLOR.rgb * (1.0 - detail_strength * 0.5 + detail_strength * n);
	float wet = (1.0 - smoothstep(0.0, wet_height, world_pos.y)) * step(-0.8, world_pos.y);
	col *= mix(1.0, 0.7, wet);
	ALBEDO = col;
	ROUGHNESS = mix(roughness_value, 0.4, wet * step(-0.02, world_pos.y));
}
