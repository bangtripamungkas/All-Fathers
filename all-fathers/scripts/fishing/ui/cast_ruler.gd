class_name CastRuler
extends Control
## Casting meter drawn as a ruler in meters: while charging it shows the
## power and where the cast will land; after the cast it marks the real
## landing distance. Uses FishingController.estimate_landing_distance(), the
## same formula the cast itself uses, so the ruler never disagrees with it.
##
## 0.6: the power rises (gold, arrow up) then, held past 100%, falls back
## (red, "OVERCHARGE", arrow down) toward the AUTO mark where it casts by
## itself. The aim (left/right) is shown in the header.

@export var controller: FishingController
@export var font_size: int = 18
@export var fill_color: Color = Color(1.0, 0.78, 0.3)
@export var landing_color: Color = Color(0.35, 0.85, 1.0)
## Colour of the falling (overcharged) power.
@export var overcharge_color: Color = Color(1.0, 0.35, 0.22)
## Meters between labelled marks.
@export var label_step: int = 5

## Last landing distance (m), or -1 before the first cast of a charge.
var landed_distance: float = -1.0

var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(520, 116)
	if controller != null:
		setup(controller)


## Connects to the controller (FishingUI calls this).
func setup(c: FishingController) -> void:
	if controller != null and controller.state_changed.is_connected(_on_state_changed):
		return
	controller = c
	controller.state_changed.connect(_on_state_changed)
	controller.cast_landed.connect(_on_cast_landed)


func _on_cast_landed(_d: float) -> void:
	landed_distance = controller.landing_distance


func _on_state_changed(state: FishingController.State) -> void:
	if state == FishingController.State.CHARGING:
		landed_distance = -1.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


## Farthest distance the ruler shows (a little past the longest cast).
func get_ruler_max() -> float:
	if controller == null:
		return 30.0
	return ceilf(controller.config.max_cast_distance + controller.config.cast_spread)


## Where the cast will land with the current charge (m).
func get_estimate() -> float:
	if controller == null:
		return 0.0
	if controller.state == FishingController.State.CHARGING or controller.state == FishingController.State.IDLE:
		return controller.estimate_landing_distance(controller.charge)
	return controller.cast_distance


## Pixel x of a distance on the ruler.
func distance_to_x(meters: float) -> float:
	return size.x * clampf(meters / get_ruler_max(), 0.0, 1.0)


func _draw() -> void:
	if controller == null:
		return
	var font: Font = get_theme_default_font()
	var w: float = size.x
	var top: float = 28.0
	var bar_h: float = 22.0
	var max_m: float = get_ruler_max()
	var charging: bool = controller.state == FishingController.State.CHARGING
	var falling: bool = charging and controller.charge_falling
	var power: float = controller.get_display_power() if charging else controller.cast_power
	var est: float = get_estimate()
	var bar_color: Color = overcharge_color if falling else fill_color

	# Header: power (with its direction), aim and estimated distance.
	var power_text: String = "Power %d%%" % roundi(power * 100.0)
	if falling:
		power_text += "  v OVERCHARGE"
	elif charging:
		power_text += "  ^"
	elif controller.auto_cast and landed_distance < 0.0:
		power_text += "  AUTO CAST"
	_text(font, Vector2(0, 20), power_text, overcharge_color if falling else Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, w)
	_text(font, Vector2(0, top + bar_h + 56), get_aim_text(), Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, w, font_size - 2)
	var head: String = "Landed %.1f m" % landed_distance if landed_distance >= 0.0 else "Cast ~%.1f m" % est
	_text(font, Vector2(0, 20), head, landing_color if landed_distance >= 0.0 else bar_color, HORIZONTAL_ALIGNMENT_RIGHT, w, font_size + 2)

	# Track.
	var track := Rect2(0, top, w, bar_h)
	draw_rect(track.grow(2), Color(0, 0, 0, 0.65))
	draw_rect(track, Color(0.16, 0.16, 0.16, 0.85))
	# Too close to reach (below the minimum cast): hatched.
	var min_x: float = distance_to_x(controller.config.min_cast_distance)
	draw_rect(Rect2(track.position, Vector2(min_x, bar_h)), Color(0.35, 0.35, 0.35, 0.6))
	var hx: float = 4.0
	while hx < min_x:
		draw_line(Vector2(hx, top), Vector2(maxf(hx - 8.0, 0.0), top + bar_h), Color(0, 0, 0, 0.35), 2.0)
		hx += 8.0
	# Fill up to the estimate.
	var ex: float = distance_to_x(est)
	var glow: float = 0.85 + 0.15 * sin(_time * (22.0 if falling else 10.0)) if charging else 0.7
	draw_rect(Rect2(track.position, Vector2(ex, bar_h)), Color(bar_color, glow))
	if falling:
		# Falling: stripes slide back toward the start.
		var sx: float = fposmod(-_time * 60.0, 16.0)
		while sx < ex:
			draw_line(Vector2(sx, top + bar_h), Vector2(minf(sx + 8.0, ex), top), Color(0, 0, 0, 0.25), 3.0)
			sx += 16.0
	# Where an overcharged cast goes off by itself.
	var auto_x: float = distance_to_x(controller.estimate_landing_distance(controller.config.auto_cast_power))
	draw_line(Vector2(auto_x, top - 2), Vector2(auto_x, top + bar_h + 2), Color(overcharge_color, 0.9), 2.0)
	_text(font, Vector2(auto_x - 30, top - 4), "AUTO", Color(overcharge_color, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 60, font_size - 7)

	# Meter marks: every meter, labelled every label_step meters.
	var m: int = 0
	while m <= int(max_m):
		var x: float = distance_to_x(m)
		var big: bool = m % label_step == 0
		draw_line(Vector2(x, top + bar_h), Vector2(x, top + bar_h + (14.0 if big else 6.0)), Color(1, 1, 1, 0.9 if big else 0.6), 2.0 if big else 1.0)
		if big:
			var label: String = "%d m" % m if m == 0 else str(m)
			_text(font, Vector2(x - 20, top + bar_h + 32), label, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 40, font_size - 3)
		m += 1

	# Estimate marker.
	draw_colored_polygon(PackedVector2Array([Vector2(ex - 8, top - 9), Vector2(ex + 8, top - 9), Vector2(ex, top + 1)]), bar_color)
	draw_line(Vector2(ex, top), Vector2(ex, top + bar_h), Color.WHITE, 2.0)
	# Landing flag.
	if landed_distance >= 0.0:
		var lx: float = distance_to_x(landed_distance)
		draw_line(Vector2(lx, top - 6), Vector2(lx, top + bar_h + 4), landing_color, 3.0)
		draw_colored_polygon(PackedVector2Array([Vector2(lx, top - 6), Vector2(lx + 14, top - 1), Vector2(lx, top + 4)]), landing_color)


## "Aim 12 deg R", "Aim straight".
func get_aim_text() -> String:
	if controller == null:
		return ""
	var deg: int = roundi(rad_to_deg(controller.aim_angle))
	if deg == 0:
		return "Aim: straight"
	return "Aim: %d deg %s" % [absi(deg), "right" if deg > 0 else "left"]


func _text(font: Font, pos: Vector2, text: String, color: Color, align: HorizontalAlignment, width: float, fsize: int = -1) -> void:
	var s: int = font_size if fsize < 0 else fsize
	draw_string_outline(font, pos, text, align, width, s, 5, Color(0, 0, 0, 0.85))
	draw_string(font, pos, text, align, width, s, color)
