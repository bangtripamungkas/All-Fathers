class_name BaitSelector
extends Control
## The bait menu (0.8). A "Bait: <name>" button sits in the top bar; it
## opens a full-screen picker with one card per bait (icon, name, style,
## description, technique hint). The current bait has a gold frame.
##
## Only usable while the controller is IDLE (between casts): the button is
## hidden and the picker closes as soon as a cast starts, so the bait of a
## cast or fight can never change. Keyboard: B opens / closes, 1-3 pick,
## Esc / Space / Enter close. Controller: X opens / closes, D-pad + A pick, B closes.
##
## Built in code; FishingUI creates it and calls setup(). No shop, money or
## inventory: every bait in FishingLoadout.available_baits is offered.

signal opened_changed(open: bool)

const CARD_WIDTH := 300.0
const CARD_HEIGHT := 330.0
const GOLD := Color(0.95, 0.72, 0.32)

var controller: FishingController
var open_button: Button

var _overlay: ColorRect
var _cards: Array[Button] = []
var _baits: Array[BaitData] = []
var _card_styles: Array[StyleBoxFlat] = []


func setup(fishing_controller: FishingController, top_bar: Control) -> void:
	controller = fishing_controller
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	open_button = Button.new()
	open_button.name = "BaitButton"
	open_button.custom_minimum_size = Vector2(190, 52)
	open_button.focus_mode = Control.FOCUS_NONE
	open_button.add_theme_font_size_override("font_size", 18)
	open_button.tooltip_text = "Choose your bait (B)"
	open_button.pressed.connect(toggle)
	if top_bar != null:
		top_bar.add_child(open_button)
		top_bar.move_child(open_button, mini(1, top_bar.get_child_count() - 1))
	_build_overlay()
	controller.state_changed.connect(_on_state_changed)
	controller.bait_changed.connect(func(_b: BaitData) -> void: _refresh())
	_refresh()
	_on_state_changed(controller.state)


func is_open() -> bool:
	return _overlay != null and _overlay.visible


func toggle() -> void:
	set_open(not is_open())


func set_open(value: bool) -> void:
	if value and (controller == null or not controller.can_change_bait()):
		value = false
	if _overlay.visible == value:
		return
	_overlay.visible = value
	if value:
		_refresh()
		GamepadUI.focus_cards(_cards, _baits.find(controller.get_equipped_bait()))
	opened_changed.emit(value)


## Pick the n-th bait (0-based). Returns false if not allowed right now.
func choose(index: int) -> bool:
	if index < 0 or index >= _baits.size():
		return false
	var ok: bool = controller.select_bait(_baits[index])
	_refresh()
	return ok


func _unhandled_input(event: InputEvent) -> void:
	# Controller: X opens / closes, B closes, the D-pad + A pick a card
	# (GUI focus, see GamepadUI).
	var pad_button: int = GamepadUI.pressed_button(event)
	if pad_button >= 0:
		if controller == null:
			return
		if pad_button == JOY_BUTTON_X:
			toggle()
			get_viewport().set_input_as_handled()
		elif is_open():
			if pad_button == JOY_BUTTON_B:
				set_open(false)
			get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or controller == null:
		return
	if key.keycode == KEY_B:
		toggle()
		get_viewport().set_input_as_handled()
		return
	if not is_open():
		return
	if key.keycode >= KEY_1 and key.keycode <= KEY_9:
		choose(key.keycode - KEY_1)
	elif key.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		set_open(false)
	# Everything else is swallowed while the menu is open (no casting).
	get_viewport().set_input_as_handled()


func _on_state_changed(state: FishingController.State) -> void:
	var idle: bool = state == FishingController.State.IDLE
	open_button.visible = idle
	if not idle:
		set_open(false)


func _refresh() -> void:
	if controller == null:
		return
	var bait: BaitData = controller.get_equipped_bait()
	open_button.text = "Bait: %s" % (bait.display_name if bait != null else "-")
	for i in _cards.size():
		var selected: bool = _baits[i] == bait
		var style: StyleBoxFlat = _card_styles[i]
		style.border_color = GOLD if selected else Color(1, 1, 1, 0.15)
		style.bg_color = Color(0.2, 0.16, 0.1, 0.97) if selected else Color(0.1, 0.09, 0.07, 0.95)
		var tag := _cards[i].get_node("VBox/Selected") as Label
		tag.text = "EQUIPPED" if selected else "Tap to equip  [%d]" % (i + 1)
		tag.add_theme_color_override("font_color", GOLD if selected else Color(1, 1, 1, 0.55))


# ----------------------------------------------------------------- build
func _build_overlay() -> void:
	_overlay = ColorRect.new()
	_overlay.name = "Overlay"
	_overlay.color = Color(0, 0, 0, 0.55)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.visible = false
	add_child(_overlay)
	# Tapping the dim area outside the panel closes the menu.
	_overlay.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			set_open(false))

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(center)
	var panel := PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.07, 0.06, 0.05, 0.96)
	ps.set_corner_radius_all(16)
	ps.set_content_margin_all(18)
	ps.border_width_bottom = 3
	ps.border_color = GOLD
	panel.add_theme_stylebox_override("panel", ps)
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)
	var title := Label.new()
	title.text = "Choose your bait"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	vbox.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(row)

	_baits = controller.get_available_baits()
	for i in _baits.size():
		row.add_child(_make_card(_baits[i], i))

	var done := Button.new()
	done.text = "Done"
	done.focus_mode = Control.FOCUS_NONE
	done.custom_minimum_size = Vector2(220, 56)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.add_theme_font_size_override("font_size", 22)
	done.pressed.connect(set_open.bind(false))
	vbox.add_child(done)


func _make_card(bait: BaitData, index: int) -> Button:
	var card := Button.new()
	card.name = "Card%d" % index
	card.custom_minimum_size = Vector2(CARD_WIDTH, CARD_HEIGHT)
	card.focus_mode = Control.FOCUS_NONE
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(12)
	style.set_border_width_all(3)
	style.set_content_margin_all(12)
	_card_styles.append(style)
	for s in ["normal", "hover", "pressed", "disabled"]:
		card.add_theme_stylebox_override(s, style)
	card.pressed.connect(choose.bind(index))
	_cards.append(card)

	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 12
	vbox.offset_top = 10
	vbox.offset_right = -12
	vbox.offset_bottom = -10
	vbox.add_theme_constant_override("separation", 4)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vbox)

	var icon: Control
	if bait.icon != null:
		var tr := TextureRect.new()
		tr.texture = bait.icon
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon = tr
	else:
		var drawn := BaitIcon.new()
		drawn.bait = bait
		icon = drawn
	icon.custom_minimum_size = Vector2(0, 74)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(icon)

	_label(vbox, bait.display_name, 22, Color.WHITE)
	_label(vbox, bait.local_name, 14, Color(1, 1, 1, 0.6))
	_label(vbox, BaitData.style_name(bait.preferred_style).to_upper() + " FISHING", 14, GOLD)
	var desc := _label(vbox, bait.description, 14, Color(1, 1, 1, 0.85))
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_label(vbox, bait.technique_hint, 14, Color(0.7, 0.9, 1.0))
	var sel := _label(vbox, "", 15, Color.WHITE)
	sel.name = "Selected"
	return card


func _label(parent: Control, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## A small drawn picture of a bait, used when BaitData.icon is empty.
class BaitIcon extends Control:
	var bait: BaitData

	func _draw() -> void:
		if bait == null:
			return
		var c: Vector2 = size * 0.5
		var col: Color = bait.icon_color
		match bait.bait_type:
			BaitData.BaitType.WORM:
				var pts := PackedVector2Array()
				for i in 25:
					var t: float = float(i) / 24.0
					pts.append(c + Vector2(lerpf(-48.0, 48.0, t), sin(t * TAU * 1.5) * 12.0))
				draw_polyline(pts, col.darkened(0.35), 13.0, true)
				draw_polyline(pts, col, 9.0, true)
				draw_circle(pts[pts.size() - 1], 5.5, col.lightened(0.1))
			BaitData.BaitType.BREAD:
				var r := Rect2(c - Vector2(38, 24), Vector2(76, 48))
				draw_rect(r.grow(4), col.darkened(0.45))
				draw_rect(r, col)
				for p in [Vector2(-18, -6), Vector2(8, 8), Vector2(20, -10), Vector2(-6, 12)]:
					draw_circle(c + p, 3.0, col.darkened(0.15))
				for p in [Vector2(52, 14), Vector2(60, -4), Vector2(-56, 10)]:
					draw_circle(c + p, 3.5, col)
			BaitData.BaitType.ARTIFICIAL_LURE:
				var body := PackedVector2Array()
				for i in 20:
					var a: float = TAU * float(i) / 20.0
					body.append(c + Vector2(cos(a) * 34.0, sin(a) * 13.0))
				draw_colored_polygon(body, col)
				draw_polyline(body + PackedVector2Array([body[0]]), col.darkened(0.4), 2.0, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-30, 0), c + Vector2(-50, -14), c + Vector2(-50, 14)]), Color(0.9, 0.35, 0.25))
				draw_circle(c + Vector2(20, -3), 3.5, Color(0.1, 0.1, 0.1))
				draw_arc(c + Vector2(40, 12), 9.0, -PI * 0.5, PI, 12, Color(0.85, 0.85, 0.85), 2.5, true)
				draw_line(c + Vector2(34, 0), c + Vector2(40, 3), Color(0.85, 0.85, 0.85), 2.0)
			_:
				draw_circle(c, 22.0, col)
