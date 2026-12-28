class_name TensionGauge
extends Control
## The reeling meter: line tension with safe / warning / danger zones and a
## needle (plus how close an overloaded line is to snapping), how hard the
## fish is pulling, how much line is out, and a plain-words advice line
## ("REEL IN!", "FISH RUNNING - REEL OUT!", "LINE TOO LONG"). Everything is
## read live from the FishingController, so it always shows the real values.

@export var controller: FishingController
@export var safe_color: Color = Color(0.3, 0.78, 0.42)
@export var warning_color: Color = Color(0.96, 0.72, 0.2)
@export var critical_color: Color = Color(0.95, 0.22, 0.18)
@export var pull_color: Color = Color(0.35, 0.7, 0.95)
@export var run_color: Color = Color(1.0, 0.45, 0.2)
@export var line_color: Color = Color(0.85, 0.88, 0.95)
@export var font_size: int = 18
## 1.0.1 HUD: only the advice and fish-pull words (two centred lines); the
## bars moved to FishingGauges' vertical meter at the screen edge.
@export var compact: bool = false

const ZONE_NAMES := ["SAFE", "WARNING", "DANGER"]

var _time: float = 0.0
## The tension the needle shows: always the controller's real value.
var _shown_tension: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(520, 136)


func _process(delta: float) -> void:
	_time += delta
	if controller != null:
		_shown_tension = controller.tension
	queue_redraw()


## SAFE, WARNING or DANGER.
func get_zone_name() -> String:
	return ZONE_NAMES[controller.get_tension_zone()] if controller != null else ""


## What the player should do right now (also used by the tests). Every
## message matches the real state of the fight.
func get_advice() -> String:
	if controller == null:
		return ""
	var zone: int = controller.get_tension_zone()
	var mode: int = controller.get_reel_mode()
	var out: bool = mode == FishingController.ReelMode.OUT
	if controller.overload > 0.0 or zone == 2:
		return "DANGER - giving line..." if out else "DANGER - REEL OUT!"
	if controller.is_fish_jumping:
		if zone == 1 and not out:
			return "IT'S JUMPING! - REEL OUT!"
		return "IT'S JUMPING! - hold on..."
	if controller.is_line_too_long():
		return "LINE TOO LONG - stop reeling out!" if out else "LINE TOO LONG - REEL IN!"
	if controller.is_fish_running():
		if out:
			return "FISH RUNNING - giving line..."
		if zone == 1:
			return "FISH RUNNING - REEL OUT!"
		return "FISH RUNNING - stop reeling!" if mode == FishingController.ReelMode.IN else "FISH RUNNING - hold on..."
	if zone == 1:
		return "WARNING - ease off" if mode == FishingController.ReelMode.IN else "WARNING - let it settle"
	if controller.get_slack_ratio() > 0.35:
		return "SLACK LINE - REEL IN!"
	if out:
		return "SAFE - REEL IN!"
	return "Reeling in..." if mode == FishingController.ReelMode.IN else "SAFE - REEL IN!"


## The fish-pull row text: running / tiring / resting, plus (0.9) which way
## to steer the rod against it, or that the steering is working.
func get_pull_text() -> String:
	if controller == null:
		return ""
	var running: bool = controller.is_fish_running()
	var text: String = "RUNNING!" if running else ("tiring" if controller.fish_stamina < 0.45 else "resting")
	var steer: float = controller.get_steer_direction()
	if steer == 0.0:
		return text
	if controller.steer_counter > 0.3:
		return "TURNING IT!" if running else "%s - pulling it back" % text
	var fish_side: String = "LEFT" if steer > 0.0 else "RIGHT"
	var steer_side: String = "<" if steer < 0.0 else ">"
	if running:
		return "RUNNING %s - steer %s" % [fish_side, steer_side]
	return "%s - off to the %s, steer %s" % [text, fish_side.to_lower(), steer_side]


func get_advice_color() -> Color:
	if controller == null:
		return Color.WHITE
	if controller.overload > 0.0:
		return critical_color
	match controller.get_tension_zone():
		2:
			return critical_color
		1:
			return warning_color
	if controller.is_line_too_long() or controller.is_fish_running() or controller.get_slack_ratio() > 0.35:
		return run_color
	return Color(0.9, 1.0, 0.9)


func _draw() -> void:
	if controller == null or controller.config == null:
		return
	var font: Font = get_theme_default_font()
	var w: float = size.x
	if compact:
		_text(font, Vector2(0, 22), get_advice(), get_advice_color(), HORIZONTAL_ALIGNMENT_CENTER, w, font_size + 4)
		var running: bool = controller.is_fish_running()
		var pc := Color(1, 1, 1, 0.6 + 0.4 * sin(_time * 14.0)) if running else Color(1, 1, 1, 0.8)
		_text(font, Vector2(0, 46), get_pull_text(), pc, HORIZONTAL_ALIGNMENT_CENTER, w, font_size - 2)
		return
	var cfg: FishingConfig = controller.config
	var safe_max: float = cfg.tension_safe_max
	var crit_min: float = cfg.tension_critical_min
	var zone: int = controller.get_tension_zone()

	# Row 1: title + advice.
	_text(font, Vector2(0, 18), "LINE TENSION", Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, w)
	_text(font, Vector2(0, 18), get_advice(), get_advice_color(), HORIZONTAL_ALIGNMENT_RIGHT, w)

	# Row 2: zone bar.
	var bar := Rect2(0, 26, w, 30)
	draw_rect(bar.grow(2), Color(0, 0, 0, 0.6))
	var zones := [[0.0, safe_max, safe_color], [safe_max, crit_min, warning_color], [crit_min, 1.0, critical_color]]
	for i in 3:
		var z: Array = zones[i]
		var r := Rect2(bar.position.x + bar.size.x * z[0], bar.position.y, bar.size.x * (z[1] - z[0]), bar.size.y)
		draw_rect(r, (z[2] as Color).darkened(0.62))
		_text(font, Vector2(r.position.x, r.position.y + 21), ZONE_NAMES[i], Color(1, 1, 1, 0.35),
				HORIZONTAL_ALIGNMENT_CENTER, r.size.x, font_size - 5)
	var t: float = clampf(_shown_tension, 0.0, 1.0)
	# Fill: each part in the colour of the zone it covers.
	for i in 3:
		var z: Array = zones[i]
		var a: float = z[0]
		var b: float = minf(z[1], t)
		if b > a:
			draw_rect(Rect2(bar.position.x + bar.size.x * a, bar.position.y, bar.size.x * (b - a), bar.size.y), Color(z[2], 0.95))
	# Zone borders.
	for edge in [safe_max, crit_min]:
		var x: float = bar.position.x + bar.size.x * edge
		draw_line(Vector2(x, bar.position.y - 3), Vector2(x, bar.end.y + 3), Color(1, 1, 1, 0.8), 2.0)
	# Needle.
	var nx: float = bar.position.x + bar.size.x * t
	draw_line(Vector2(nx, bar.position.y - 4), Vector2(nx, bar.end.y + 4), Color.WHITE, 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(nx - 7, bar.position.y - 11), Vector2(nx + 7, bar.position.y - 11),
			Vector2(nx, bar.position.y - 3)]), Color.WHITE)
	# Critical: flashing outline. Overloaded: the line is about to snap.
	if zone == 2 or controller.overload > 0.0:
		var a: float = 0.5 + 0.5 * sin(_time * (30.0 if controller.overload > 0.0 else 18.0))
		draw_rect(bar.grow(4), Color(critical_color, a), false, 3.0 + 3.0 * controller.overload)
	if controller.overload > 0.0:
		var snap_w: float = bar.size.x * (1.0 - crit_min) * controller.overload
		draw_rect(Rect2(bar.end.x - snap_w, bar.position.y, snap_w, bar.size.y), Color(1, 1, 1, 0.35 + 0.3 * sin(_time * 30.0)))
		_text(font, Vector2(bar.position.x + bar.size.x * crit_min, bar.position.y + 21), "SNAPPING!", Color.WHITE,
				HORIZONTAL_ALIGNMENT_CENTER, bar.size.x * (1.0 - crit_min), font_size - 3)

	# Row 3: fish pull.
	var pull_y: float = 68
	_text(font, Vector2(0, pull_y + 15), "FISH PULL", Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 110, font_size - 2)
	var pull_bar := Rect2(112, pull_y, w - 112, 18)
	draw_rect(pull_bar.grow(2), Color(0, 0, 0, 0.6))
	draw_rect(pull_bar, Color(0.15, 0.15, 0.15, 0.8))
	var running: bool = controller.is_fish_running()
	var p: float = clampf(controller.fish_pull, 0.0, 1.0)
	var pc: Color = pull_color.lerp(run_color, smoothstep(0.35, 1.0, p))
	draw_rect(Rect2(pull_bar.position, Vector2(pull_bar.size.x * p, pull_bar.size.y)), pc)
	var pull_text: String = get_pull_text()
	var pull_text_color := Color(1, 1, 1, 0.55 + 0.45 * sin(_time * 14.0)) if running else Color(1, 1, 1, 0.7)
	_text(font, Vector2(pull_bar.position.x, pull_y + 14), pull_text, pull_text_color,
			HORIZONTAL_ALIGNMENT_CENTER, pull_bar.size.x, font_size - 4)
	# Stamina dots (how fresh the fish still is).
	var dots: int = 5
	var filled: int = ceili(controller.fish_stamina * dots)
	for i in dots:
		var c := Vector2(w - 10 - i * 14, pull_y + 32)
		draw_circle(c, 4.0, Color(1, 1, 1, 0.85) if (dots - i) <= filled else Color(1, 1, 1, 0.2))
	_text(font, Vector2(0, pull_y + 37), "stamina", Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_RIGHT, w - 80, font_size - 6)

	# Row 4: line out on the reel (too much and it snaps).
	var line_y: float = 112
	var ratio: float = controller.get_line_ratio()
	var too_long: bool = controller.is_line_too_long()
	_text(font, Vector2(0, line_y + 15), "LINE OUT", Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 110, font_size - 2)
	var line_bar := Rect2(112, line_y, w - 112, 18)
	draw_rect(line_bar.grow(2), Color(0, 0, 0, 0.6))
	draw_rect(line_bar, Color(0.15, 0.15, 0.15, 0.8))
	var warn_x: float = line_bar.position.x + line_bar.size.x * cfg.line_warning_ratio
	draw_rect(Rect2(warn_x, line_bar.position.y, line_bar.end.x - warn_x, line_bar.size.y), Color(critical_color, 0.3))
	var lc: Color = line_color
	if too_long:
		lc = critical_color.lerp(Color.WHITE, 0.3 + 0.3 * sin(_time * 12.0))
	draw_rect(Rect2(line_bar.position, Vector2(line_bar.size.x * ratio, line_bar.size.y)), Color(lc, 0.85))
	draw_line(Vector2(warn_x, line_bar.position.y - 3), Vector2(warn_x, line_bar.end.y + 3), Color(1, 1, 1, 0.8), 2.0)
	var mode: int = controller.get_reel_mode()
	var arrow: String = "<< giving line" if mode == FishingController.ReelMode.OUT else ("reeling in >>" if mode == FishingController.ReelMode.IN else "")
	_text(font, Vector2(line_bar.position.x + 8, line_y + 14), "%.1f / %d m" % [controller.line_length, roundi(cfg.max_line_length)],
			Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, line_bar.size.x * 0.5, font_size - 4)
	if not arrow.is_empty():
		_text(font, Vector2(line_bar.position.x + line_bar.size.x * 0.5, line_y + 14), arrow,
				Color(0.75, 0.9, 1.0) if mode == FishingController.ReelMode.OUT else Color(1.0, 0.9, 0.6),
				HORIZONTAL_ALIGNMENT_RIGHT, line_bar.size.x * 0.5 - 8, font_size - 4)


func _text(font: Font, pos: Vector2, text: String, color: Color, align: HorizontalAlignment, width: float, fsize: int = -1) -> void:
	var s: int = font_size if fsize < 0 else fsize
	draw_string_outline(font, pos, text, align, width, s, 5, Color(0, 0, 0, 0.85))
	draw_string(font, pos, text, align, width, s, color)
