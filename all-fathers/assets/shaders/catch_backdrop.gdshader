shader_type spatial;
// Catch screen backdrop: slow sunburst rays in the size-class colour with a
// dark vignette - a bold, nostalgic "trophy" look (original artwork).

render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec4 base_color : source_color = vec4(0.08, 0.16, 0.2, 1.0);
uniform vec4 ray_color : source_color = vec4(0.45, 0.85, 0.45, 1.0);
uniform float ray_count = 14.0;
uniform float ray_strength : hint_range(0.0, 1.0) = 0.32;
uniform float spin_speed = 0.015;
uniform vec2 center = vec2(0.42, 0.55);

void fragment() {
	vec2 p = UV - center;
	p.x *= 1.7;
	float angle = atan(p.y, p.x) / 6.2831853 + 0.5;
	float rays = smoothstep(0.42, 0.58, abs(fract(angle * ray_count + TIME * spin_speed) - 0.5) * 2.0);
	float r = length(p);
	vec3 col = mix(base_color.rgb, ray_color.rgb, rays * ray_strength * (1.0 - smoothstep(0.0, 0.9, r)));
	// Glow behind the fish, dark edges.
	col += ray_color.rgb * 0.22 * (1.0 - smoothstep(0.0, 0.45, r));
	col *= 1.0 - smoothstep(0.35, 0.95, r) * 0.6;
	ALBEDO = col;
}
