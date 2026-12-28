class_name SizeScaleBar
extends Control
## Where this fish sits among its species' sizes: six segments, MISERABLE to
## MONSTER, each in its class colour, with a marker at the fish's length.

const SHORT_NAMES := ["MISERABLE", "SMALL", "MEDIUM", "LARGE", "HUGE", "MONSTER"]

@export var font_size: int = 11

var _fish: FishData
var _size_cm: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(380, 44)


func set_fish(fish: FishData, size_cm: float) -> void:
	_fish = fish
	_size_cm = size_cm
	queue_redraw()


## 0..6: class index plus the position inside that class's size range.
func get_marker_position() -> float:
	if _fish == null:
		return 0.0
	var cls: int = _fish.get_size_class(_size_cm)
	var r: Vector2 = _fish.get_size_class_range(cls)
	return cls + clampf(inverse_lerp(r.x, r.y, _size_cm), 0.0, 1.0) if r.y > r.x else cls + 0.5


func _draw() -> void:
	if _fish == null:
		return
	var font: Font = get_theme_default_font()
	var w: float = size.x
	var seg: float = w / 6.0
	var bar := Rect2(0, 6, w, 14)
	var cls: int = _fish.get_size_class(_size_cm)
	for i in 6:
		var c: Color = FishData.size_class_color(i)
		var r := Rect2(bar.position.x + seg * i + 1, bar.position.y, seg - 2, bar.size.y)
		draw_rect(r, c if i == cls else c.darkened(0.55))
		var txt_c := Color(c, 1.0) if i == cls else Color(1, 1, 1, 0.45)
		draw_string(font, Vector2(r.position.x, bar.end.y + 15), SHORT_NAMES[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, font_size, txt_c)
	var mx: float = bar.position.x + seg * get_marker_position()
	draw_colored_polygon(PackedVector2Array([Vector2(mx - 7, 0), Vector2(mx + 7, 0), Vector2(mx, 9)]), Color.WHITE)
	draw_line(Vector2(mx, 4), Vector2(mx, bar.end.y + 1), Color.WHITE, 2.0)
