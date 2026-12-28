class_name TopCatchesPanel
extends PanelContainer
## "TOP 3 BIGGEST CATCHES" on the results screen: three cards side by side
## (gold, silver, bronze) with rank, a picture of the species, name, length,
## weight and size class. Places with no catch yet
## show an empty slot; a catch that just made the list is highlighted.
## The records themselves live in CatchRecords (saved between sessions).

## Gold, silver, bronze.
const RANK_COLORS: Array[Color] = [Color(1.0, 0.8, 0.25), Color(0.8, 0.84, 0.9), Color(0.85, 0.55, 0.3)]

@export var rows: int = 3
@export var title_text: String = "TOP 3 BIGGEST CATCHES"

var _title: Label
var _rule: Label
var _rows: Array[Dictionary] = []
var _thumbs: FishThumbnails
var _highlight: int = 0
var _pulse: Tween


func _ready() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.0, 0.0, 0.0, 0.32)
	box.set_corner_radius_all(10)
	box.set_content_margin_all(8)
	box.content_margin_left = 10
	box.content_margin_right = 10
	add_theme_stylebox_override("panel", box)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	_title = Label.new()
	_title.text = title_text
	_title.add_theme_font_size_override("font_size", 17)
	_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.45))
	_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_title.add_theme_constant_override("outline_size", 4)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_rule = Label.new()
	_rule.add_theme_font_size_override("font_size", 12)
	_rule.add_theme_color_override("font_color", Color(0.8, 0.78, 0.72, 0.85))
	_rule.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_rule)
	_thumbs = FishThumbnails.new()
	_thumbs.name = "Thumbnails"
	add_child(_thumbs)
	_thumbs.thumbnail_ready.connect(_on_thumbnail_ready)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(line)
	for i in rows:
		_rows.append(_make_row(line, i))
	_update_rule()


## Fills the list. top: CatchRecords.get_top(); new_place: 1..3 for the catch
## just made (highlighted), 0 for none.
func show_records(top: Array, new_place: int = 0) -> void:
	if _rows.is_empty():
		return
	_update_rule()
	_highlight = new_place
	for i in _rows.size():
		var r: Dictionary = _rows[i]
		var e: Dictionary = top[i] if i < top.size() else {}
		var fresh: bool = i + 1 == new_place
		_fill_row(r, i, e, fresh)
	if _pulse != null:
		_pulse.kill()
		_pulse = null
	if new_place > 0 and new_place <= _rows.size():
		var panel: PanelContainer = _rows[new_place - 1]["panel"]
		panel.modulate = Color(1.6, 1.5, 1.2)
		_pulse = panel.create_tween().set_loops(3)
		_pulse.tween_property(panel, "modulate", Color(1.25, 1.2, 1.05), 0.35)
		_pulse.tween_property(panel, "modulate", Color(1.0, 1.0, 1.0), 0.45)


## For tests: what each row shows ("" for an empty slot).
func get_row_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for r in _rows:
		out.append("" if r["empty"] else "%s | %s | %s" % [(r["name"] as Label).text, (r["detail"] as Label).text, (r["cls"] as Label).text])
	return out


## For tests: the highlighted place (0 = none).
func get_highlight() -> int:
	return _highlight


## For tests: whether row i shows a rendered species picture.
func row_has_picture(i: int) -> bool:
	return i < _rows.size() and (_rows[i]["thumb"] as TextureRect).texture != null


func _update_rule() -> void:
	if _rule != null:
		_rule.text = "by length" if CatchRecords.ranking == CatchRecords.Rank.LENGTH_THEN_WEIGHT else "by weight"


func _make_row(parent: Control, i: int) -> Dictionary:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.06)
	style.set_corner_radius_all(8)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	style.border_color = Color(1.0, 0.84, 0.35)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var badge := Label.new()
	badge.text = str(i + 1)
	badge.custom_minimum_size = Vector2(24, 24)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_theme_font_size_override("font_size", 15)
	badge.add_theme_color_override("font_color", Color(0.12, 0.08, 0.02))
	var bstyle := StyleBoxFlat.new()
	bstyle.set_corner_radius_all(12)
	bstyle.bg_color = RANK_COLORS[mini(i, RANK_COLORS.size() - 1)]
	badge.add_theme_stylebox_override("normal", bstyle)
	top.add_child(badge)
	var name_label := Label.new()
	name_label.add_theme_font_size_override("font_size", 15)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.clip_text = true
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.custom_minimum_size = Vector2(60, 0)
	top.add_child(name_label)
	var tag := Label.new()
	tag.text = "NEW!"
	tag.add_theme_font_size_override("font_size", 13)
	tag.add_theme_color_override("font_color", Color(1.0, 0.86, 0.3))
	tag.add_theme_color_override("font_outline_color", Color(0.3, 0.12, 0.0))
	tag.add_theme_constant_override("outline_size", 4)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tag.visible = false
	top.add_child(tag)
	var mid := HBoxContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(mid)
	var thumb := TextureRect.new()
	thumb.custom_minimum_size = Vector2(0, 40)
	thumb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(thumb)
	var cls := Label.new()
	cls.add_theme_font_size_override("font_size", 11)
	cls.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	cls.add_theme_constant_override("outline_size", 4)
	cls.size_flags_vertical = Control.SIZE_SHRINK_END
	mid.add_child(cls)
	var detail := Label.new()
	detail.add_theme_font_size_override("font_size", 14)
	detail.add_theme_color_override("font_color", Color(0.88, 0.86, 0.8))
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(detail)
	var r := {"panel": panel, "style": style, "badge": badge, "badge_style": bstyle, "thumb": thumb,
			"name": name_label, "detail": detail, "cls": cls, "tag": tag, "empty": true, "species": ""}
	_fill_row(r, i, {}, false)
	return r


func _fill_row(r: Dictionary, i: int, e: Dictionary, fresh: bool) -> void:
	var style: StyleBoxFlat = r["style"]
	var name_label: Label = r["name"]
	var detail: Label = r["detail"]
	var cls: Label = r["cls"]
	var thumb: TextureRect = r["thumb"]
	var bstyle: StyleBoxFlat = r["badge_style"]
	r["empty"] = e.is_empty()
	(r["tag"] as Label).visible = fresh and not e.is_empty()
	style.set_border_width_all(2 if fresh else 0)
	style.bg_color = Color(1.0, 0.84, 0.35, 0.16) if fresh else Color(1, 1, 1, 0.06)
	if e.is_empty():
		r["species"] = ""
		bstyle.bg_color = Color(0.4, 0.4, 0.42)
		name_label.text = "Empty slot"
		name_label.add_theme_color_override("font_color", Color(0.65, 0.64, 0.6))
		detail.text = "Your next big catch?"
		cls.text = ""
		thumb.texture = null
		(r["panel"] as Control).modulate = Color(1, 1, 1, 0.75)
		return
	(r["panel"] as Control).modulate = Color.WHITE
	bstyle.bg_color = RANK_COLORS[mini(i, RANK_COLORS.size() - 1)]
	var species_id := String(e.get("species_id", ""))
	var fish: FishData = CatchRecords.find_species(species_id)
	r["species"] = species_id
	name_label.text = fish.display_name if fish != null else species_id.capitalize()
	name_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55) if fresh else Color(1.0, 0.97, 0.9))
	detail.text = "%.1f cm  -  %s" % [float(e.get("size_cm", 0.0)), FishData.format_weight(float(e.get("weight_g", 0.0)))]
	var c: int = int(e.get("size_class", 0))
	cls.text = FishData.size_class_name(c).to_upper()
	cls.add_theme_color_override("font_color", FishData.size_class_color(c))
	thumb.texture = _thumbs.get_thumbnail(fish) if fish != null else null


func _on_thumbnail_ready(species_id: String, texture: Texture2D) -> void:
	for r in _rows:
		if r["species"] == species_id:
			(r["thumb"] as TextureRect).texture = texture
