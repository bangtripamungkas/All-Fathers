// Procedural ceramic floor tiles with grout lines.
// Tiles are laid out in WORLD space, so neighbouring floor pieces line up
// perfectly and the pattern never stretches when a floor is resized.
shader_type spatial;

uniform vec3 tile_color : source_color = vec3(0.93, 0.89, 0.80);
// Second colour for checkerboard floors (e.g. a retro kitchen).
uniform vec3 tile_color_b : source_color = vec3(0.45, 0.62, 0.62);
// 0 = plain tiles, 1 = full checkerboard between tile_color and tile_color_b.
uniform float checker_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 grout_color : source_color = vec3(0.68, 0.64, 0.58);
// Size of one tile in meters.
uniform float tile_size = 0.5;
// Width of the grout line in meters.
uniform float grout_width = 0.025;
// Small random brightness difference per tile, so it looks less "perfect".
uniform float variation : hint_range(0.0, 0.3) = 0.04;
uniform float tile_roughness : hint_range(0.0, 1.0) = 0.3;

// 1.1: tiles on walls (picks the wall plane from the world normal).
uniform bool wall_mode = false;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 plane = world_pos.xz;
	if (wall_mode && abs(world_normal.y) < 0.5) {
		plane = abs(world_normal.x) > 0.5 ? world_pos.zy : world_pos.xy;
	}
	vec2 uv = plane / tile_size;
	vec2 cell = floor(uv);
	vec2 f = fract(uv);

	// Distance to the nearest tile edge, with soft anti-aliased grout lines.
	vec2 d = min(f, 1.0 - f);
	float edge = min(d.x, d.y);
	float half_grout = grout_width / tile_size * 0.5;
	float aa = fwidth(edge);
	float grout = 1.0 - smoothstep(half_grout - aa, half_grout + aa, edge);

	float checker = mod(cell.x + cell.y, 2.0) * checker_amount;
	vec3 base = mix(tile_color, tile_color_b, checker);
	base *= 1.0 + (hash(cell) - 0.5) * 2.0 * variation;

	ALBEDO = mix(base, grout_color, grout);
	ROUGHNESS = mix(tile_roughness, 0.95, grout);
}
