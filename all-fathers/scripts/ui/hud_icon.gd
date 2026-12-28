@tool
class_name HudIcon
extends Control
## Small vector icons for the home HUD (1.1), drawn in code so they stay
## sharp at any UI scale and need no image files. Set `icon` to one of the
## names in _draw() and `color` for the main colour.

@export var icon: String = "house":
	set(v):
		icon = v
		queue_redraw()
@export var color: Color = Color.WHITE:
	set(v):
		color = v
		queue_redraw()
## Secondary colour (e.g. the tick of a checked box).
@export var accent: Color = Color(1, 1, 1):
	set(v):
		accent = v
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s: float = minf(size.x, size.y)
	var o := (size - Vector2(s, s)) * 0.5
	var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	var w: float = maxf(1.5, s * 0.09)
	match icon:
		"house":
			draw_colored_polygon(PackedVector2Array([p.call(0.5, 0.06), p.call(0.97, 0.48), p.call(0.03, 0.48)]), Color(0.86, 0.27, 0.2))
			draw_rect(Rect2(p.call(0.16, 0.45), Vector2(0.68, 0.5) * s), Color(0.97, 0.95, 0.9))
			draw_rect(Rect2(p.call(0.42, 0.62), Vector2(0.18, 0.33) * s), Color(0.55, 0.33, 0.18))
			draw_rect(Rect2(p.call(0.66, 0.12), Vector2(0.1, 0.22) * s), Color(0.6, 0.6, 0.62))
		"home":
			draw_colored_polygon(PackedVector2Array([p.call(0.5, 0.1), p.call(0.92, 0.48), p.call(0.08, 0.48)]), color)
			draw_rect(Rect2(p.call(0.2, 0.46), Vector2(0.6, 0.44) * s), color)
			draw_rect(Rect2(p.call(0.42, 0.62), Vector2(0.16, 0.28) * s), accent)
		"calendar":
			_round_rect(Rect2(p.call(0.1, 0.18), Vector2(0.8, 0.72) * s), s * 0.1, color, false, w)
			draw_rect(Rect2(p.call(0.1, 0.18), Vector2(0.8, 0.18) * s), color)
			for i in 2:
				draw_line(p.call(0.32 + i * 0.36, 0.08), p.call(0.32 + i * 0.36, 0.26), color, w)
			for r in 2:
				for c in 3:
					draw_rect(Rect2(p.call(0.22 + c * 0.2, 0.48 + r * 0.18), Vector2(0.12, 0.1) * s), color)
		"sun":
			draw_circle(p.call(0.5, 0.5), s * 0.2, color)
			for i in 8:
				var a: float = TAU * i / 8.0
				var d := Vector2(cos(a), sin(a))
				draw_line(p.call(0.5, 0.5) + d * s * 0.29, p.call(0.5, 0.5) + d * s * 0.43, color, w)
		"moon":
			var pts := PackedVector2Array()
			for i in 25:
				var a: float = lerpf(-PI * 0.65, PI * 0.65, i / 24.0)
				pts.append(p.call(0.5, 0.5) + Vector2(cos(a + PI), sin(a + PI)) * s * 0.36)
			for i in 25:
				var a: float = lerpf(PI * 0.55, -PI * 0.55, i / 24.0)
				pts.append(p.call(0.62, 0.5) + Vector2(cos(a + PI), sin(a + PI)) * s * 0.3)
			draw_colored_polygon(pts, color)
		"money":
			_round_rect(Rect2(p.call(0.06, 0.24), Vector2(0.88, 0.52) * s), s * 0.08, color, true)
			draw_circle(p.call(0.5, 0.5), s * 0.15, accent)
			draw_circle(p.call(0.5, 0.5), s * 0.08, color)
			draw_circle(p.call(0.2, 0.5), s * 0.05, accent)
			draw_circle(p.call(0.8, 0.5), s * 0.05, accent)
		"goals":
			_round_rect(Rect2(p.call(0.18, 0.14), Vector2(0.64, 0.78) * s), s * 0.08, color, false, w)
			draw_rect(Rect2(p.call(0.36, 0.06), Vector2(0.28, 0.14) * s), color)
			for i in 3:
				draw_line(p.call(0.32, 0.4 + i * 0.16), p.call(0.68, 0.4 + i * 0.16), color, w * 0.8)
		"check_on":
			_round_rect(Rect2(p.call(0.06, 0.06), Vector2(0.88, 0.88) * s), s * 0.2, color, true)
			draw_polyline(PackedVector2Array([p.call(0.26, 0.52), p.call(0.43, 0.7), p.call(0.76, 0.32)]), accent, w * 1.3)
		"check_off":
			_round_rect(Rect2(p.call(0.08, 0.08), Vector2(0.84, 0.84) * s), s * 0.2, color, false, w)
		"cursor":
			draw_colored_polygon(PackedVector2Array([p.call(0.25, 0.08), p.call(0.25, 0.82), p.call(0.43, 0.64),
					p.call(0.56, 0.92), p.call(0.68, 0.86), p.call(0.55, 0.58), p.call(0.8, 0.58)]), color)
		"hand":
			for i in 4:
				_round_rect(Rect2(p.call(0.28 + i * 0.14, 0.12 + absf(i - 1.5) * 0.06), Vector2(0.11, 0.5) * s), s * 0.05, color, true)
			_round_rect(Rect2(p.call(0.27, 0.45), Vector2(0.55, 0.45) * s), s * 0.14, color, true)
			draw_colored_polygon(PackedVector2Array([p.call(0.3, 0.62), p.call(0.1, 0.44), p.call(0.17, 0.38), p.call(0.36, 0.5)]), color)
		"cube":
			draw_colored_polygon(PackedVector2Array([p.call(0.5, 0.1), p.call(0.88, 0.3), p.call(0.5, 0.5), p.call(0.12, 0.3)]), color)
			draw_colored_polygon(PackedVector2Array([p.call(0.12, 0.3), p.call(0.5, 0.5), p.call(0.5, 0.92), p.call(0.12, 0.72)]), color.darkened(0.25))
			draw_colored_polygon(PackedVector2Array([p.call(0.5, 0.5), p.call(0.88, 0.3), p.call(0.88, 0.72), p.call(0.5, 0.92)]), color.darkened(0.45))
		"sofa":
			_round_rect(Rect2(p.call(0.2, 0.26), Vector2(0.6, 0.3) * s), s * 0.06, color, true)
			_round_rect(Rect2(p.call(0.06, 0.42), Vector2(0.18, 0.34) * s), s * 0.06, color, true)
			_round_rect(Rect2(p.call(0.76, 0.42), Vector2(0.18, 0.34) * s), s * 0.06, color, true)
			draw_rect(Rect2(p.call(0.22, 0.56), Vector2(0.56, 0.18) * s), color.darkened(0.2))
			draw_rect(Rect2(p.call(0.12, 0.76), Vector2(0.06, 0.1) * s), color)
			draw_rect(Rect2(p.call(0.82, 0.76), Vector2(0.06, 0.1) * s), color)
		"plant":
			draw_colored_polygon(PackedVector2Array([p.call(0.3, 0.62), p.call(0.7, 0.62), p.call(0.63, 0.92), p.call(0.37, 0.92)]), color)
			_leaf(p.call(0.5, 0.62), p.call(0.22, 0.28), s * 0.12, color)
			_leaf(p.call(0.5, 0.62), p.call(0.78, 0.26), s * 0.12, color)
			_leaf(p.call(0.5, 0.62), p.call(0.5, 0.1), s * 0.1, color)
		"sprout":
			draw_line(p.call(0.5, 0.92), p.call(0.5, 0.38), color, w * 1.2)
			_leaf(p.call(0.5, 0.62), p.call(0.08, 0.42), s * 0.17, color)
			_leaf(p.call(0.5, 0.44), p.call(0.92, 0.2), s * 0.19, color)
			draw_line(p.call(0.26, 0.92), p.call(0.74, 0.92), color, w)
		"hammer":
			draw_line(p.call(0.28, 0.88), p.call(0.62, 0.4), color, w * 1.6)
			draw_colored_polygon(PackedVector2Array([p.call(0.42, 0.24), p.call(0.62, 0.08), p.call(0.92, 0.38),
					p.call(0.78, 0.5), p.call(0.66, 0.4), p.call(0.56, 0.48), p.call(0.46, 0.38), p.call(0.52, 0.32)]), color)
		"people":
			draw_circle(p.call(0.36, 0.3), s * 0.13, color)
			draw_circle(p.call(0.7, 0.36), s * 0.11, color)
			_round_rect(Rect2(p.call(0.14, 0.48), Vector2(0.44, 0.42) * s), s * 0.18, color, true)
			_round_rect(Rect2(p.call(0.54, 0.52), Vector2(0.34, 0.36) * s), s * 0.15, color, true)
		"briefcase":
			_round_rect(Rect2(p.call(0.08, 0.3), Vector2(0.84, 0.56) * s), s * 0.08, color, true)
			_round_rect(Rect2(p.call(0.34, 0.14), Vector2(0.32, 0.2) * s), s * 0.06, color, false, w)
			draw_rect(Rect2(p.call(0.08, 0.5), Vector2(0.84, 0.05) * s), accent)
		"fish":
			var body := PackedVector2Array()
			for i in 24:
				var a: float = TAU * i / 24.0
				body.append(p.call(0.45, 0.5) + Vector2(cos(a) * 0.33, sin(a) * 0.2) * s)
			draw_colored_polygon(body, color)
			draw_colored_polygon(PackedVector2Array([p.call(0.72, 0.5), p.call(0.96, 0.28), p.call(0.96, 0.72)]), color)
			draw_circle(p.call(0.3, 0.45), s * 0.04, accent)
		"tools":
			draw_line(p.call(0.18, 0.82), p.call(0.66, 0.34), color, w * 1.4)
			draw_circle(p.call(0.72, 0.28), s * 0.15, color)
			draw_circle(p.call(0.78, 0.22), s * 0.07, accent)
			draw_line(p.call(0.22, 0.2), p.call(0.8, 0.82), color, w * 1.2)
			draw_rect(Rect2(p.call(0.14, 0.12), Vector2(0.16, 0.16) * s), color)
		"chart":
			draw_rect(Rect2(p.call(0.14, 0.52), Vector2(0.16, 0.36) * s), color)
			draw_rect(Rect2(p.call(0.42, 0.3), Vector2(0.16, 0.58) * s), color)
			draw_rect(Rect2(p.call(0.7, 0.14), Vector2(0.16, 0.74) * s), color)
		"gear":
			var teeth := PackedVector2Array()
			for i in 32:
				var a: float = TAU * i / 32.0
				var r: float = 0.42 if (i / 2) % 2 == 0 else 0.32
				teeth.append(p.call(0.5, 0.5) + Vector2(cos(a), sin(a)) * s * r)
			draw_colored_polygon(teeth, color)
			draw_circle(p.call(0.5, 0.5), s * 0.13, accent)
		"bolt":
			draw_colored_polygon(PackedVector2Array([p.call(0.58, 0.04), p.call(0.2, 0.56), p.call(0.46, 0.56),
					p.call(0.38, 0.96), p.call(0.8, 0.4), p.call(0.54, 0.4)]), color)
		"fork":
			draw_line(p.call(0.32, 0.1), p.call(0.32, 0.9), color, w)
			for i in 3:
				draw_line(p.call(0.2 + i * 0.12, 0.1), p.call(0.2 + i * 0.12, 0.36), color, w * 0.8)
			draw_line(p.call(0.2, 0.36), p.call(0.44, 0.36), color, w)
			draw_colored_polygon(PackedVector2Array([p.call(0.64, 0.1), p.call(0.8, 0.2), p.call(0.78, 0.55), p.call(0.66, 0.55)]), color)
			draw_line(p.call(0.7, 0.5), p.call(0.7, 0.9), color, w)
		"drop":
			var d := PackedVector2Array([p.call(0.5, 0.06)])
			for i in 17:
				var a: float = lerpf(-0.2, PI + 0.2, i / 16.0)
				d.append(p.call(0.5, 0.62) + Vector2(cos(a), sin(a)) * s * 0.28)
			draw_colored_polygon(d, color)
		"smile":
			draw_circle(p.call(0.5, 0.5), s * 0.44, color)
			draw_circle(p.call(0.36, 0.4), s * 0.06, accent)
			draw_circle(p.call(0.64, 0.4), s * 0.06, accent)
			draw_arc(p.call(0.5, 0.52), s * 0.22, 0.35, PI - 0.35, 12, accent, w)
		"frown":
			draw_circle(p.call(0.5, 0.5), s * 0.44, color)
			draw_circle(p.call(0.36, 0.4), s * 0.06, accent)
			draw_circle(p.call(0.64, 0.4), s * 0.06, accent)
			draw_arc(p.call(0.5, 0.82), s * 0.2, PI + 0.5, TAU - 0.5, 12, accent, w)


func _round_rect(r: Rect2, radius: float, c: Color, filled: bool, width: float = 2.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(int(radius))
	if filled:
		sb.bg_color = c
	else:
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = c
		sb.set_border_width_all(int(maxf(1.0, width)))
	sb.anti_aliasing = true
	draw_style_box(sb, r)


func _leaf(from: Vector2, to: Vector2, width: float, c: Color) -> void:
	var d: Vector2 = to - from
	var n := Vector2(-d.y, d.x).normalized() * width
	var pts := PackedVector2Array()
	for i in 9:
		var t: float = i / 8.0
		pts.append(from + d * t + n * sin(t * PI))
	for i in range(7, 0, -1):
		var t: float = i / 8.0
		pts.append(from + d * t - n * sin(t * PI) * 0.6)
	draw_colored_polygon(pts, c)
