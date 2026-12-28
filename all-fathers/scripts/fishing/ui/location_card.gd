class_name LocationCard
extends Button
## One location as a card (1.0.1, shared by the in-fishing location menu and
## the destination menu at home): a preview picture, name and local name,
## water type, current and clarity, depth, temperature, the number of
## catchable species (with their local names), the fishing spots, a short
## description and a status line. Built in code; tap / click it to choose.

const WIDTH := 300.0
const HEIGHT := 446.0
const PREVIEW_HEIGHT := 112.0
const GOLD := Color(1.0, 0.83, 0.3)

var location: FishingLocation
var index: int = 0
var style := StyleBoxFlat.new()
var status_label: Label


static func create(loc: FishingLocation, i: int) -> LocationCard:
	var card := LocationCard.new()
	card.location = loc
	card.index = i
	card._build()
	return card


## Status text, gold highlight (the current place) and whether it can be
## chosen (an unavailable place is greyed out).
func set_state(status: String, highlight: bool, selectable: bool) -> void:
	status_label.text = status
	status_label.add_theme_color_override("font_color", GOLD if highlight else (Color.WHITE if selectable else Color(1, 1, 1, 0.5)))
	style.border_color = GOLD if highlight else Color(1, 1, 1, 0.15)
	style.bg_color = Color(0.2, 0.16, 0.1, 0.97) if highlight else Color(0.1, 0.09, 0.07, 0.95)
	modulate = Color.WHITE if selectable or highlight else Color(1, 1, 1, 0.6)


func _build() -> void:
	name = "Card%d" % index
	custom_minimum_size = Vector2(WIDTH, HEIGHT)
	focus_mode = Control.FOCUS_NONE
	tooltip_text = location.description
	style.set_corner_radius_all(12)
	style.set_border_width_all(3)
	style.set_content_margin_all(10)
	for s in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(s, style)
	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 10
	vbox.offset_top = 10
	vbox.offset_right = -10
	vbox.offset_bottom = -8
	vbox.add_theme_constant_override("separation", 3)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vbox)
	vbox.add_child(_preview())
	label(vbox, location.display_name, 20, Color.WHITE)
	label(vbox, location.local_name, 13, Color(1, 1, 1, 0.6))
	label(vbox, "%s  -  %s current  -  %s" % [location.get_type_name(), location.describe_current(), location.describe_clarity()], 13, GOLD)
	var facts := StatRows.new()
	facts.rows = [["Depth", location.describe_depth()], ["Water", "%.1f °C" % location.water_temperature],
			["Fish", fish_text(location)], ["Spots", spots_text(location)]]
	vbox.add_child(facts)
	var d := label(vbox, location.description, 12, Color(0.7, 0.9, 1.0))
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	d.clip_text = true
	status_label = label(vbox, "", 15, Color.WHITE)
	status_label.name = "Status"


## The location's preview picture, or a misty placeholder ("?") without one.
func _preview() -> Control:
	var frame := PanelContainer.new()
	frame.name = "Preview"
	frame.custom_minimum_size = Vector2(0, PREVIEW_HEIGHT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.clip_contents = true
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0.16, 0.2, 0.22)
	fs.set_corner_radius_all(8)
	frame.add_theme_stylebox_override("panel", fs)
	if location.preview_image != null:
		var tex := TextureRect.new()
		tex.name = "Image"
		tex.texture = location.preview_image
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(tex)
	else:
		var grad := Gradient.new()
		grad.set_color(0, Color(0.32, 0.38, 0.42))
		grad.set_color(1, Color(0.09, 0.12, 0.14))
		var gt := GradientTexture2D.new()
		gt.gradient = grad
		gt.fill_from = Vector2(0.5, 0.0)
		gt.fill_to = Vector2(0.5, 1.0)
		var tex := TextureRect.new()
		tex.texture = gt
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_SCALE
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(tex)
		var q := label(frame, "?", 54, Color(1, 1, 1, 0.35), HORIZONTAL_ALIGNMENT_CENTER, false)
		q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return frame


## "9 species: Nila, Mujair, ..." (local names, shorter than the English).
static func fish_text(loc: FishingLocation) -> String:
	var fish := loc.get_catchable_fish()
	if fish.is_empty():
		return "-"
	var names: Array[String] = []
	for f in fish:
		names.append(short_name(f))
	return "%d species: %s" % [fish.size(), ", ".join(names)]


## "Ikan Nila" -> "Nila"; fictional names lose their "(fictional)" note.
static func short_name(f: FishData) -> String:
	var n: String = f.local_name if not f.local_name.is_empty() else f.display_name
	n = n.trim_prefix("Ikan ").replace(" (fictional)", "")
	return n


static func spots_text(loc: FishingLocation) -> String:
	var names: Array[String] = []
	for h in loc.hotspot_definitions:
		if h != null:
			names.append(h.display_name)
	return ", ".join(names) if not names.is_empty() else "Unknown"


static func label(parent: Control, text: String, size: int, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, wrap: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	# Wrapped labels only inside fixed-size cards (see EquipmentSelector).
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## "Name   value" rows; long values wrap onto a second line.
class StatRows extends VBoxContainer:
	var rows: Array = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_constant_override("separation", 1)
		for r in rows:
			var line := HBoxContainer.new()
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(line)
			var k := Label.new()
			k.text = String(r[0])
			k.custom_minimum_size = Vector2(52, 0)
			k.add_theme_font_size_override("font_size", 12)
			k.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
			k.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_child(k)
			var v := Label.new()
			v.text = String(r[1])
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_theme_font_size_override("font_size", 12)
			v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_child(v)
