class_name FishingGauges
extends Control
## Fishing HUD gauges at the screen edges (1.0.1 HUD pass), drawn in code so
## the middle of the view stays clear:
## - top centre: a big distance number - how far out the float (or, in the
##   fight, the fish) is, in metres;
## - left: LINE readout (line paid out; orange / red when too long) and a
##   vertical DEPTH gauge: water depth at the float, the bait's depth and,
##   in the fight, the hooked fish's depth;
## - right (fight only): a vertical TENSION meter with the safe / warning /
##   danger zones, a needle, fish pull and stamina.
## The advice and steering words stay in the (compact) TensionGauge at the
## bottom. Everything is read live from the FishingController; FishingUI
## creates this node and calls setup().

@export var safe_color: Color = Color(0.3, 0.78, 0.42)
@export var warning_color: Color = Color(0.96, 0.72, 0.2)
@export var critical_color: Color = Color(0.95, 0.22, 0.18)
@export var pull_color: Color = Color(0.35, 0.7, 0.95)
@export var run_color: Color = Color(1.0, 0.45, 0.2)
@export var bait_color: Color = Color(1.0, 0.88, 0.35)
@export var fish_color: Color = Color(1.0, 0.55, 0.25)
## Distance number size (UI pixels).
@export var distance_font_size: int = 44

const PANEL := Color(0, 0, 0, 0.45)

var controller: FishingController
var bait: FishingBait
var environment: UnderwaterEnvironment

var _time: float = 0.0


func setup(fishing_controller: FishingController) -> void:
	controller = fishing_controller
	name = "Gauges"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if controller.fish_ai != null:
		bait = controller.fish_ai.bait
	if bait == null and controller.get_parent() != null:
		bait = controller.get_parent().get_node_or_null("FishingBait") as FishingBait
	if bait != null:
		environment = bait.environment


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


# ------------------------------------------------------------------ values
func is_out() -> bool:
	return controller != null and controller.state in [FishingController.State.WAITING,
			FishingController.State.BITE, FishingController.State.REELING]


func is_fighting() -> bool:
	return controller != null and controller.state == FishingController.State.REELING


## Horizontal distance from the angler to the float (it sits over the fish
## in the fight), metres.
func get_distance() -> float:
	if controller == null or controller.bobber == null:
		return 0.0
	var d: Vector3 = controller.bobber.global_position - controller.get_cast_origin()
	return Vector2(d.x, d.z).length()


## Line out (m): the fight's line length, else rod tip to float.
func get_line_out() -> float:
	if controller == null:
		return 0.0
	if is_fighting():
		return controller.line_length
	if controller.rod != null and controller.bobber != null:
		return controller.rod.get_tip_position().distance_to(controller.bobber.global_position)
	return get_distance()


## Water depth (m) under the float.
func get_water_depth() -> float:
	if environment == null or controller == null or controller.bobber == null:
		return 0.0
	var p: Vector3 = controller.bobber.global_position
	return environment.get_depth(p.x, p.z)


func get_bait_depth() -> float:
	if bait == null or controller == null:
		return 0.0
	return maxf(controller.water_height - bait.global_position.y, 0.0)


## Depth of the hooked fish (m), or -1 without one.
func get_fish_depth() -> float:
	if not is_fighting() or controller.fish_ai == null:
		return -1.0
	var agent: FishAgent = controller.fish_ai.get_hooked()
	if agent == null:
		return -1.0
	return maxf(controller.water_height - agent.global_position.y, 0.0)


# -------------------------------------------------------------------- draw
func _draw() -> void:
	if not is_out():
		return
	var font: Font = get_theme_default_font()
	var vp: Vector2 = size
	if controller.state != FishingController.State.BITE:
		_draw_distance(font, vp)  # the HOOK! alert has the top centre then
	_draw_line_box(font)
	_draw_depth(font)
	if is_fighting():
		_draw_tension(font, vp)


func _draw_distance(font: Font, vp: Vector2) -> void:
	var text: String = "%.1f m" % get_distance()
	var y: float = 74.0 + distance_font_size * 0.8
	draw_string_outline(font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, vp.x, distance_font_size, 8, Color(0, 0, 0, 0.85))
	draw_string(font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, vp.x, distance_font_size, Color.WHITE)


func _draw_line_box(font: Font) -> void:
	var box := Rect2(16, 76, 150, 40)
	draw_rect(box, PANEL)
	var line: float = get_line_out()
	var color := Color.WHITE
	if is_fighting() and controller.config != null:
		var ratio: float = controller.get_line_ratio()
		if ratio >= 0.97:
			color = critical_color
		elif controller.is_line_too_long():
			color = run_color
	_text(font, box.position + Vector2(8, 26), "LINE", Color(1, 1, 1, 0.65), HORIZONTAL_ALIGNMENT_LEFT, 60, 14)
	_text(font, box.position + Vector2(46, 29), "%.1f m" % line, color, HORIZONTAL_ALIGNMENT_RIGHT, 96, 24)
	if is_fighting() and controller.config != null:
		# Thin bar: how much of the spool is out.
		var r := Rect2(box.position.x, box.end.y - 3, box.size.x * controller.get_line_ratio(), 3)
		draw_rect(r, color)


func _draw_depth(font: Font) -> void:
	var water: float = get_water_depth()
	var bait_d: float = get_bait_depth()
	var fish_d: float = get_fish_depth()
	var scale_max: float = maxf(2.0, ceilf(maxf(water, maxf(bait_d, fish_d)) + 0.3))
	var panel := Rect2(16, 124, 150, 160)  # ends above the fight hint (y 298)
	draw_rect(panel, PANEL)
	_text(font, panel.position + Vector2(8, 18), "DEPTH", Color(1, 1, 1, 0.65), HORIZONTAL_ALIGNMENT_LEFT, 80, 14)
	_text(font, panel.position + Vector2(60, 18), "%.1f m" % water, Color(0.7, 0.9, 1.0), HORIZONTAL_ALIGNMENT_RIGHT, 82, 14)
	var bar := Rect2(panel.position.x + 34, panel.position.y + 28, 22, panel.size.y - 38)
	# Water gradient, darker with depth.
	var steps: int = 12
	for i in steps:
		var t0: float = float(i) / steps
		var c: Color = Color(0.45, 0.75, 0.9).lerp(Color(0.05, 0.2, 0.35), t0)
		draw_rect(Rect2(bar.position.x, bar.position.y + bar.size.y * t0, bar.size.x, bar.size.y / steps + 0.5), c)
	# Lake bed below the water depth.
	var bed_y: float = bar.position.y + bar.size.y * clampf(water / scale_max, 0.0, 1.0)
	if bed_y < bar.end.y:
		draw_rect(Rect2(bar.position.x, bed_y, bar.size.x, bar.end.y - bed_y), Color(0.36, 0.27, 0.17))
		draw_line(Vector2(bar.position.x - 3, bed_y), Vector2(bar.end.x + 3, bed_y), Color(0.75, 0.6, 0.4), 2.0)
	draw_rect(bar, Color(1, 1, 1, 0.5), false, 1.5)
	# Metre ticks.
	var step: float = 1.0 if scale_max <= 6.0 else 2.0
	var m: float = 0.0
	while m <= scale_max + 0.01:
		var y: float = bar.position.y + bar.size.y * (m / scale_max)
		draw_line(Vector2(bar.position.x - 5, y), Vector2(bar.position.x, y), Color(1, 1, 1, 0.7), 1.5)
		_text(font, Vector2(panel.position.x + 2, y + 5), "%d" % roundi(m), Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_RIGHT, 24, 12)
		m += step
	# Bait marker (right of the bar).
	var by: float = bar.position.y + bar.size.y * clampf(bait_d / scale_max, 0.0, 1.0)
	draw_colored_polygon(PackedVector2Array([Vector2(bar.end.x + 2, by), Vector2(bar.end.x + 12, by - 6), Vector2(bar.end.x + 12, by + 6)]), bait_color)
	draw_line(Vector2(bar.position.x, by), Vector2(bar.end.x, by), bait_color, 2.0)
	_text(font, Vector2(bar.end.x + 14, by + 5), "%.1f" % bait_d, bait_color, HORIZONTAL_ALIGNMENT_LEFT, 60, 13)
	# Hooked fish marker.
	if fish_d >= 0.0:
		var fy: float = bar.position.y + bar.size.y * clampf(fish_d / scale_max, 0.0, 1.0)
		var cx: float = bar.get_center().x
		var pulse: float = 1.0 + 0.15 * sin(_time * 10.0)
		draw_colored_polygon(PackedVector2Array([Vector2(cx - 9 * pulse, fy), Vector2(cx - 2, fy - 5 * pulse),
				Vector2(cx + 6, fy), Vector2(cx - 2, fy + 5 * pulse)]), fish_color)
		draw_colored_polygon(PackedVector2Array([Vector2(cx + 5, fy), Vector2(cx + 10, fy - 4), Vector2(cx + 10, fy + 4)]), fish_color)
		# Close to the bait: the fish label steps away on its own side.
		var label_y: float = fy + 5.0
		if absf(fy - by) < 14.0:
			label_y = by + 5.0 + (-14.0 if fy <= by else 14.0)
		_text(font, Vector2(bar.end.x + 14, label_y), "%.1f" % fish_d, fish_color, HORIZONTAL_ALIGNMENT_LEFT, 60, 13)


func _draw_tension(font: Font, vp: Vector2) -> void:
	var cfg: FishingConfig = controller.config
	if cfg == null:
		return
	var panel := Rect2(vp.x - 92, 76, 76, 392)
	draw_rect(panel, PANEL)
	_text(font, panel.position + Vector2(0, 18), "TENSION", Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 13)
	var bar := Rect2(panel.position.x + 30, panel.position.y + 28, 30, panel.size.y - 68)
	var safe_max: float = cfg.tension_safe_max
	var crit_min: float = cfg.tension_critical_min
	var zones := [[0.0, safe_max, safe_color], [safe_max, crit_min, warning_color], [crit_min, 1.0, critical_color]]
	var t: float = clampf(controller.tension, 0.0, 1.0)
	draw_rect(bar.grow(2), Color(0, 0, 0, 0.6))
	for z in zones:
		var a: float = z[0]
		var b: float = z[1]
		var r := Rect2(bar.position.x, bar.end.y - bar.size.y * b, bar.size.x, bar.size.y * (b - a))
		draw_rect(r, (z[2] as Color).darkened(0.62))
		var fill_b: float = minf(b, t)
		if fill_b > a:
			draw_rect(Rect2(bar.position.x, bar.end.y - bar.size.y * fill_b, bar.size.x, bar.size.y * (fill_b - a)), Color(z[2], 0.95))
	for edge in [safe_max, crit_min]:
		var y: float = bar.end.y - bar.size.y * edge
		draw_line(Vector2(bar.position.x - 3, y), Vector2(bar.end.x + 3, y), Color(1, 1, 1, 0.8), 2.0)
	# Needle from the left.
	var ny: float = bar.end.y - bar.size.y * t
	draw_line(Vector2(bar.position.x - 4, ny), Vector2(bar.end.x + 4, ny), Color.WHITE, 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(bar.position.x - 12, ny - 7), Vector2(bar.position.x - 12, ny + 7),
			Vector2(bar.position.x - 4, ny)]), Color.WHITE)
	var zone: int = controller.get_tension_zone()
	if zone == 2 or controller.overload > 0.0:
		var flash: float = 0.5 + 0.5 * sin(_time * (30.0 if controller.overload > 0.0 else 18.0))
		draw_rect(bar.grow(4), Color(critical_color, flash), false, 3.0 + 3.0 * controller.overload)
	if controller.overload > 0.0:
		var snap_h: float = bar.size.y * (1.0 - crit_min) * controller.overload
		draw_rect(Rect2(bar.position.x, bar.position.y, bar.size.x, snap_h), Color(1, 1, 1, 0.35 + 0.3 * sin(_time * 30.0)))
	# Fish pull: thin bar on the right.
	var pull := Rect2(bar.end.x + 6, bar.position.y, 7, bar.size.y)
	draw_rect(pull, Color(0.15, 0.15, 0.15, 0.8))
	var p: float = clampf(controller.fish_pull, 0.0, 1.0)
	draw_rect(Rect2(pull.position.x, pull.end.y - pull.size.y * p, pull.size.x, pull.size.y * p), pull_color.lerp(run_color, smoothstep(0.35, 1.0, p)))
	# Percent and stamina dots underneath.
	var pct_color: Color = [safe_color, warning_color, critical_color][zone]
	_text(font, Vector2(panel.position.x, bar.end.y + 20), "%d%%" % roundi(t * 100.0), pct_color, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 16)
	var dots: int = 5
	var filled: int = ceili(controller.fish_stamina * dots)
	for i in dots:
		var c := Vector2(panel.position.x + 14 + i * 12, bar.end.y + 32)
		draw_circle(c, 4.0, fish_color if i < filled else Color(1, 1, 1, 0.2), true, -1.0, true)


func _text(font: Font, pos: Vector2, text: String, color: Color, align: HorizontalAlignment, width: float, font_size: int) -> void:
	draw_string_outline(font, pos, text, align, width, font_size, 4, Color(0, 0, 0, 0.8))
	draw_string(font, pos, text, align, width, font_size, color)
