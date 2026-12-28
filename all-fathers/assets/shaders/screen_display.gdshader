// Procedural "switched on" screen for TVs and computer monitors.
// Works on a flat box mesh: the picture is mapped from the mesh's own
// X/Y coordinates, so set screen_size to the screen mesh's width and height.
shader_type spatial;
render_mode unshaded;

// Width and height of the screen mesh, in meters.
uniform vec2 screen_size = vec2(1.18, 0.66);
// 0 = TV programme, 1 = computer desktop.
uniform int mode : hint_range(0, 1) = 0;
uniform float brightness : hint_range(0.0, 3.0) = 1.0;

varying vec2 screen_uv;

void vertex() {
	screen_uv = VERTEX.xy / screen_size + 0.5;  // (0,0) bottom-left, (1,1) top-right
}

float rect(vec2 uv, vec2 lo, vec2 hi) {
	vec2 inside = step(lo, uv) * step(uv, hi);
	return inside.x * inside.y;
}

// A little "sinetron": a coloured set, two actors swaying, a channel logo.
// The scene's colour changes every few seconds, like a camera cut.
vec3 tv_programme(vec2 uv, float t) {
	float scene = floor(t / 5.0);
	vec3 tint = 0.65 + 0.35 * cos(6.2831 * (fract(scene * 0.37) + vec3(0.0, 0.33, 0.67)));
	vec3 col = mix(vec3(0.95, 0.72, 0.5), vec3(0.4, 0.55, 0.8), uv.y) * tint;
	col = mix(col, vec3(0.4, 0.28, 0.2) * tint, step(uv.y, 0.28));
	for (int i = 0; i < 2; i++) {
		float fi = float(i);
		float x = 0.36 + 0.28 * fi + 0.04 * sin(t * 1.3 + fi * 2.0 + scene);
		float body = rect(uv, vec2(x - 0.055, 0.12), vec2(x + 0.055, 0.6));
		float head = step(length((uv - vec2(x, 0.7)) * screen_size), 0.055);
		vec3 clothes = mix(vec3(0.7, 0.2, 0.2), vec3(0.2, 0.3, 0.6), fi);
		col = mix(col, mix(clothes, vec3(0.85, 0.65, 0.5), head), max(body, head));
	}
	col = mix(col, vec3(1.0), 0.8 * rect(uv, vec2(0.86, 0.84), vec2(0.95, 0.92)));
	col *= 0.9 + 0.1 * sin(uv.y * 320.0);   // scanlines
	col *= 0.96 + 0.04 * sin(t * 23.0);     // flicker
	return col;
}

// A simple desktop: wallpaper, icons, an open window and a taskbar.
vec3 desktop(vec2 uv, float t) {
	vec3 col = mix(vec3(0.08, 0.3, 0.38), vec3(0.2, 0.55, 0.6), uv.y);
	for (int i = 0; i < 3; i++) {
		float y = 0.78 - 0.18 * float(i);
		col = mix(col, vec3(0.95, 0.85, 0.5), rect(uv, vec2(0.04, y), vec2(0.11, y + 0.12)));
	}
	col = mix(col, vec3(0.94), rect(uv, vec2(0.28, 0.2), vec2(0.88, 0.82)));
	col = mix(col, vec3(0.2, 0.4, 0.7), rect(uv, vec2(0.28, 0.75), vec2(0.88, 0.82)));
	for (int i = 0; i < 4; i++) {
		float y = 0.62 - 0.08 * float(i);
		col = mix(col, vec3(0.6), rect(uv, vec2(0.33, y), vec2(0.6 + 0.05 * float(i), y + 0.025)));
	}
	col = mix(col, vec3(0.1), rect(uv, vec2(0.33, 0.28), vec2(0.34, 0.34)) * step(0.5, fract(t)));
	col = mix(col, vec3(0.12, 0.13, 0.15), rect(uv, vec2(0.0), vec2(1.0, 0.08)));
	return col;
}

void fragment() {
	vec2 uv = clamp(screen_uv, 0.0, 1.0);
	vec3 col = (mode == 0) ? tv_programme(uv, TIME) : desktop(uv, TIME);
	ALBEDO = col * brightness;
}
