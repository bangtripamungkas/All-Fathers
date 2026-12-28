class_name EquipmentSelector
extends Control
## The Rod & Hook menu (0.9), built like the bait menu (BaitSelector): a
## "Rod / Hook" button in the top bar opens one full-screen panel with a row
## of rod cards and a row of hook cards. Each card shows the name, a
## one-line summary of what it is good and bad at, and stat pips; the full
## description is its tooltip. The equipped rod and hook have a gold frame.
##
## Only usable while the controller is IDLE (FishingController.
## can_change_equipment): the button hides and the panel closes as soon as a
## cast starts. Keyboard: G opens / closes, 1-3 pick a rod, 4-6 a hook,
## Esc / Space / Enter close. Mouse and touch: tap a card, tap outside or
## Done to close. On short or narrow screens the panel scrolls.
##
## FishingUI creates it and calls setup(). No shop or inventory: everything
## in FishingLoadout.available_rods / available_hooks is offered.

signal opened_changed(open: bool)

const CARD_WIDTH := 250.0
const CARD_HEIGHT := 196.0
const GOLD := BaitSelector.GOLD

var controller: FishingController
var open_button: Button

var _overlay: ColorRect
var _scroll: ScrollContainer
var _content: VBoxContainer
var _rods: Array[RodData] = []
var _hooks: Array[HookData] = []
## Cards in menu order: rods first, then hooks.
var _cards: Array[Button] = []
var _card_styles: Array[StyleBoxFlat] = []


func setup(fishing_controller: FishingController, top_bar: Control) -> void:
	controller = fishing_controller
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	open_button = Button.new()
	open_button.name = "GearButton"
	open_button.custom_minimum_size = Vector2(150, 52)
	open_button.focus_mode = Control.FOCUS_NONE
	open_button.add_theme_font_size_override("font_size", 14)
	open_button.tooltip_text = "Choose your rod and hook (G)"
	open_button.pressed.connect(toggle)
	if top_bar != null:
		top_bar.add_child(open_button)
		var bait_button := top_bar.get_node_or_null("BaitButton")
		var at: int = bait_button.get_index() + 1 if bait_button != null else mini(1, top_bar.get_child_count() - 1)
		top_bar.move_child(open_button, at)
	_build_overlay()
	controller.state_changed.connect(_on_state_changed)
	controller.equipment_changed.connect(func(_r: RodData, _h: HookData) -> void: _refresh())
	_refresh()
	_on_state_changed(controller.state)


func is_open() -> bool:
	return _overlay != null and _overlay.visible


func toggle() -> void:
	set_open(not is_open())


func set_open(value: bool) -> void:
	if value and (controller == null or not controller.can_change_equipment()):
		value = false
	if _overlay.visible == value:
		return
	_overlay.visible = value
	if value:
		_refresh()
		_fit()
		_fit.call_deferred()  # again once the labels have their real width
		GamepadUI.focus_cards(_cards, _rods.find(controller.get_equipped_rod()))
	opened_changed.emit(value)


## Pick the n-th rod (0-based). False if not allowed right now.
func choose_rod(index: int) -> bool:
	if index < 0 or index >= _rods.size():
		return false
	var ok: bool = controller.select_rod(_rods[index])
	_refresh()
	return ok


func choose_hook(index: int) -> bool:
	if index < 0 or index >= _hooks.size():
		return false
	var ok: bool = controller.select_hook(_hooks[index])
	_refresh()
	return ok


func _unhandled_input(event: InputEvent) -> void:
	# Controller: Y opens / closes, B closes, the D-pad + A pick a card
	# (GUI focus, see GamepadUI).
	var pad_button: int = GamepadUI.pressed_button(event)
	if pad_button >= 0:
		if controller == null:
			return
		if pad_button == JOY_BUTTON_Y:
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
	if key.keycode == KEY_G:
		toggle()
		get_viewport().set_input_as_handled()
		return
	if not is_open():
		return
	if key.keycode >= KEY_1 and key.keycode <= KEY_9:
		var n: int = key.keycode - KEY_1
		if n < _rods.size():
			choose_rod(n)
		else:
			choose_hook(n - _rods.size())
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
	var rod: RodData = controller.get_equipped_rod()
	var hook: HookData = controller.get_equipped_hook()
	open_button.text = "%s\n%s" % [rod.display_name if rod != null else "No rod", hook.display_name if hook != null else "No hook"]
	for i in _cards.size():
		var item: EquipmentData = _rods[i] if i < _rods.size() else _hooks[i - _rods.size()]
		var selected: bool = item == rod or item == hook
		var style: StyleBoxFlat = _card_styles[i]
		style.border_color = GOLD if selected else Color(1, 1, 1, 0.15)
		style.bg_color = Color(0.2, 0.16, 0.1, 0.97) if selected else Color(0.1, 0.09, 0.07, 0.95)
		var tag := _cards[i].get_node("VBox/Selected") as Label
		tag.text = "EQUIPPED" if selected else "Tap to equip  [%d]" % (i + 1)
		tag.add_theme_color_override("font_color", GOLD if selected else Color(1, 1, 1, 0.55))


## Sizes the scroll area to the content, but never bigger than the screen.
func _fit() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var want: Vector2 = _content.get_combined_minimum_size()
	_scroll.custom_minimum_size = Vector2(minf(want.x, vp.x - 60.0), minf(want.y, vp.y - 60.0))


# ----------------------------------------------------------------- build
func _build_overlay() -> void:
	_overlay = ColorRect.new()
	_overlay.name = "Overlay"
	_overlay.color = Color(0, 0, 0, 0.55)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.visible = false
	add_child(_overlay)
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
	ps.set_content_margin_all(14)
	ps.border_width_bottom = 3
	ps.border_color = GOLD
	panel.add_theme_stylebox_override("panel", ps)
	center.add_child(panel)
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	panel.add_child(_scroll)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 8)
	_scroll.add_child(_content)

	var title := Label.new()
	title.text = "Rod & Hook"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	_content.add_child(title)

	_rods = controller.get_available_rods()
	_hooks = controller.get_available_hooks()
	_section("ROD  -  tension and control", _rods.size())
	var rod_row := _row()
	for i in _rods.size():
		rod_row.add_child(_make_rod_card(_rods[i], i))
	_section("HOOK  -  hook set and hold", _hooks.size())
	var hook_row := _row()
	for i in _hooks.size():
		hook_row.add_child(_make_hook_card(_hooks[i], _rods.size() + i))

	var done := Button.new()
	done.text = "Done"
	done.focus_mode = Control.FOCUS_NONE
	done.custom_minimum_size = Vector2(220, 52)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.add_theme_font_size_override("font_size", 22)
	done.pressed.connect(set_open.bind(false))
	_content.add_child(done)


func _section(text: String, count: int) -> void:
	var l := _label(_content, text, 14, GOLD, HORIZONTAL_ALIGNMENT_CENTER, false)
	l.visible = count > 0


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_child(row)
	return row


func _make_card(item: EquipmentData, index: int) -> Array:
	var card := Button.new()
	card.name = "Card%d" % index
	card.custom_minimum_size = Vector2(CARD_WIDTH, CARD_HEIGHT)
	card.focus_mode = Control.FOCUS_NONE
	card.tooltip_text = item.description
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(12)
	style.set_border_width_all(3)
	style.set_content_margin_all(10)
	_card_styles.append(style)
	for s in ["normal", "hover", "pressed", "disabled"]:
		card.add_theme_stylebox_override(s, style)
	_cards.append(card)
	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 10
	vbox.offset_top = 8
	vbox.offset_right = -10
	vbox.offset_bottom = -8
	vbox.add_theme_constant_override("separation", 2)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vbox)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(head)
	var icon := GearIcon.new()
	icon.item = item
	icon.custom_minimum_size = Vector2(44, 34)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(icon)
	var names := VBoxContainer.new()
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.add_theme_constant_override("separation", -2)
	head.add_child(names)
	_label(names, item.display_name, 19, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	_label(names, item.local_name, 12, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_LEFT)
	return [card, vbox]


func _make_rod_card(rod: RodData, index: int) -> Button:
	var made := _make_card(rod, index)
	var card: Button = made[0]
	var vbox: VBoxContainer = made[1]
	card.pressed.connect(choose_rod.bind(index))
	var pips := StatPips.new()
	pips.stats = [["Strength", rod.rod_strength], ["Flex", rod.rod_flexibility],
			["Control", rod.control_efficiency],
			["Line load", inverse_lerp(0.8, 1.25, rod.max_line_load_modifier)]]
	vbox.add_child(pips)
	_finish_card(vbox, rod.summary)
	return card


func _make_hook_card(hook: HookData, index: int) -> Button:
	var made := _make_card(hook, index)
	var card: Button = made[0]
	var vbox: VBoxContainer = made[1]
	card.pressed.connect(choose_hook.bind(index - _rods.size()))
	var pips := StatPips.new()
	pips.stats = [["Hook set", inverse_lerp(0.6, 1.5, hook.hook_set_efficiency)],
			["Hold", inverse_lerp(0.5, 1.5, hook.hook_hold_strength)]]
	vbox.add_child(pips)
	var hi: float = hook.fish_size_affinity.y
	_label(vbox, "%s - best on fish %d-%s cm" % [HookData.size_name(hook.hook_size).to_upper(),
			roundi(hook.fish_size_affinity.x), str(roundi(hi)) if hi < 1000.0 else "any"], 13, GOLD, HORIZONTAL_ALIGNMENT_CENTER, false)
	_finish_card(vbox, hook.summary)
	return card


func _finish_card(vbox: VBoxContainer, summary: String) -> void:
	var s := _label(vbox, summary, 13, Color(0.7, 0.9, 1.0))
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sel := _label(vbox, "", 14, Color.WHITE)
	sel.name = "Selected"


func _label(parent: Control, text: String, size: int, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, wrap: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	# Wrapped labels only inside the fixed-size cards (outside them a wrapped
	# label has no width yet and would ask for a huge height).
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap and align == HORIZONTAL_ALIGNMENT_CENTER else TextServer.AUTOWRAP_OFF
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## Stat rows: a name and 5 pips (0..1 each, half pips allowed).
class StatPips extends Control:
	## [[name, value 0..1], ...]
	var stats: Array = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, 15 * stats.size())

	func _draw() -> void:
		var font: Font = get_theme_default_font()
		for i in stats.size():
			var y: float = 15.0 * i
			draw_string(font, Vector2(14, y + 12), String(stats[i][0]), HORIZONTAL_ALIGNMENT_LEFT, 90, 12, Color(1, 1, 1, 0.75))
			var v: float = clampf(float(stats[i][1]), 0.0, 1.0) * 5.0
			for p in 5:
				var c := Vector2(118 + p * 16, y + 8)
				draw_circle(c, 5.0, Color(1, 1, 1, 0.18))
				var fill: float = clampf(v - p, 0.0, 1.0)
				if fill >= 0.75:
					draw_circle(c, 5.0, GOLD)
				elif fill >= 0.25:
					draw_circle(c, 2.8, GOLD)


## A drawn rod or hook, used when the item has no icon texture.
class GearIcon extends Control:
	var item: EquipmentData

	func _draw() -> void:
		if item == null:
			return
		if item.icon != null:
			draw_texture_rect(item.icon, Rect2(Vector2.ZERO, size), false)
			return
		var c: Vector2 = size * 0.5
		if item is RodData:
			var rod := item as RodData
			var bend: float = lerpf(2.0, 12.0, rod.rod_flexibility)
			var width: float = lerpf(2.0, 5.0, rod.rod_strength)
			var pts := PackedVector2Array()
			for i in 13:
				var t: float = float(i) / 12.0
				pts.append(Vector2(lerpf(2.0, size.x - 2.0, t), size.y - 4.0 - t * (size.y - 10.0) + bend * t * t))
			draw_polyline(pts, rod.icon_color, width, true)
			draw_circle(pts[2], width + 2.0, rod.icon_color.darkened(0.4))
		elif item is HookData:
			var hook := item as HookData
			var r: float = [6.0, 9.0, 12.0][hook.hook_size]
			var col: Color = hook.icon_color
			var w: float = [1.8, 2.4, 3.2][hook.hook_size]
			draw_line(c + Vector2(r, -14), c + Vector2(r, 4), col, w, true)
			draw_arc(c + Vector2(0, 4), r, 0.0, PI, 14, col, w, true)
			draw_line(c + Vector2(-r, 4), c + Vector2(-r + 3, 0), col, w, true)
			draw_circle(c + Vector2(r, -15), w + 0.8, col.darkened(0.3))
