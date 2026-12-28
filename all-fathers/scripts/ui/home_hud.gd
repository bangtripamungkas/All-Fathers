class_name HomeHUD
extends CanvasLayer
## The home screen HUD (1.1), built in code:
##   top left      title, controls hint (the ControlsHint label, which
##                 TouchControls rewrites for touch / gamepad)
##   top right     date + time (GameClock), money (Wallet), today's goals
##                 (DailyGoals)
##   left          tool bar (select / interact work; decorating and building
##                 modes are placeholders that say "coming soon")
##   bottom left   live portrait of Bapak, mood word and need bars (FatherNeeds)
##   bottom centre main menu (the fish button opens the fishing trip menu)
## It only reads game state and calls the InteractionController; it never
## changes needs or goals itself.

## Optional; found by name ("Father", "GameClock") when empty.
@export var father: Node3D
@export var clock: GameClock
## Seconds between portrait updates (it is a tiny second render).
@export var portrait_interval: float = 0.2

const PANEL_BG := Color(0.07, 0.09, 0.13, 0.82)
const PANEL_BORDER := Color(0.8, 0.86, 0.95, 0.28)
const TEXT := Color(0.96, 0.97, 1.0)
const TEXT_DIM := Color(0.78, 0.82, 0.9)
const GOOD := Color(0.34, 0.78, 0.3)
const ACTIVE := Color(0.24, 0.5, 0.95)
const PORTRAIT_LAYER := 1 << 19
## The main character (concept sheet 1.2).
const FATHER_NAME := "Pak Bambang"

const TOOLS := [["cursor", "Pilih"], ["hand", "Interaksi"], ["cube", "Barang"], ["sofa", "Furnitur"],
		["plant", "Tanaman"], ["hammer", "Bangun"]]
const MENU := [["home", "Rumah"], ["people", "Keluarga"], ["briefcase", "Kerja"], ["fish", "Memancing"],
		["sprout", "Kebun"], ["tools", "Perbaikan"], ["chart", "Statistik"], ["gear", "Pengaturan"]]
const NEEDS := [[&"energy", "bolt", "Energi"], [&"hunger", "fork", "Lapar"], [&"hygiene", "drop", "Higienis"],
		[&"mood", "smile", "Mood"]]

var _root: Control
var _date_label: Label
var _time_label: Label
var _time_icon: HudIcon
var _money_label: Label
var _goal_rows := {}
var _goal_count: Label
var _mood_icon: HudIcon
var _mood_label: Label
var _bars := {}
var _tool_buttons: Array[Button] = []
var _menu_buttons: Array[Button] = []
var _portrait_vp: SubViewport
var _portrait_cam: Camera3D
var _portrait_light: OmniLight3D
var _portrait_time: float = 0.0
var _last_minute: int = -1


func _ready() -> void:
	_root = Control.new()
	_root.name = "HUDRoot"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_title()
	_build_clock_money()
	_build_goals()
	_build_toolbar()
	_build_status()
	_build_menu()
	FatherNeeds.events.changed.connect(_refresh_needs)
	DailyGoals.events.changed.connect(_refresh_goals)
	_refresh_needs()
	_refresh_goals()
	_find_nodes.call_deferred()


func _exit_tree() -> void:
	if FatherNeeds.events.changed.is_connected(_refresh_needs):
		FatherNeeds.events.changed.disconnect(_refresh_needs)
	if DailyGoals.events.changed.is_connected(_refresh_goals):
		DailyGoals.events.changed.disconnect(_refresh_goals)


func _find_nodes() -> void:
	var scene := get_parent()
	if father == null and scene != null:
		father = scene.get_node_or_null(^"Father") as Node3D
	if clock == null:
		clock = get_tree().get_first_node_in_group(&"game_clock") as GameClock
	if father != null:
		_setup_portrait()


func _process(delta: float) -> void:
	if clock != null and is_instance_valid(clock):
		var m: int = int(clock.minutes)
		if m != _last_minute:
			_last_minute = m
			_time_label.text = clock.get_time_text()
			_date_label.text = GameClock.get_date_text()
			var night: bool = clock.get_period() == GameClock.Period.NIGHT
			_time_icon.icon = "moon" if night else "sun"
			_time_icon.color = Color(0.85, 0.88, 1.0) if night else Color(1.0, 0.8, 0.2)
			_refresh_goals()
	_money_label.text = Wallet.format(Wallet.rupiah)
	if _portrait_vp != null:
		_portrait_time -= delta
		if _portrait_time <= 0.0:
			_portrait_time = portrait_interval
			_update_portrait_camera()
			_portrait_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


# --- building blocks ----------------------------------------------------------------------

static func panel_style(radius: int = 10, bg: Color = PANEL_BG) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = PANEL_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 4
	sb.anti_aliasing = true
	return sb


func _panel(pos: Vector2, size: Vector2, anchor_right: bool = false, anchor_bottom: bool = false) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_style())
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(p)
	p.anchor_left = 1.0 if anchor_right else 0.0
	p.anchor_right = p.anchor_left
	p.anchor_top = 1.0 if anchor_bottom else 0.0
	p.anchor_bottom = p.anchor_top
	p.offset_left = pos.x
	p.offset_top = pos.y
	p.offset_right = pos.x + size.x
	p.offset_bottom = pos.y + size.y
	if anchor_right:
		p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	if anchor_bottom:
		p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	return p


func _icon(name: String, size: float, color: Color = TEXT, accent: Color = Color.WHITE) -> HudIcon:
	var i := HudIcon.new()
	i.icon = name
	i.color = color
	i.accent = accent
	i.custom_minimum_size = Vector2(size, size)
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return i


func _label(text: String, font_size: int, color: Color = TEXT, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("outline_size", outline)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _icon_button(icon_name: String, tip: String, size: float, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(size, size)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	b.toggle_mode = false
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(1, 1, 1, 0.0)
	normal.set_corner_radius_all(9)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1, 1, 1, 0.12)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = ACTIVE
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var ic := _icon(icon_name, 0.0, TEXT, Color(0.1, 0.12, 0.18))
	b.add_child(ic)
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inset: float = size * 0.22
	ic.offset_left = inset
	ic.offset_top = inset
	ic.offset_right = -inset
	ic.offset_bottom = -inset
	b.pressed.connect(cb)
	return b


func _set_active(buttons: Array[Button], index: int) -> void:
	for i in buttons.size():
		var sb := (buttons[i].get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
		sb.bg_color = ACTIVE if i == index else Color(1, 1, 1, 0.0)
		buttons[i].add_theme_stylebox_override("normal", sb)
		var hv := sb.duplicate() as StyleBoxFlat
		hv.bg_color = ACTIVE.lightened(0.1) if i == index else Color(1, 1, 1, 0.12)
		buttons[i].add_theme_stylebox_override("hover", hv)


# --- sections ----------------------------------------------------------------------------

func _build_title() -> void:
	var box := HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 8)
	_root.add_child(box)
	box.position = Vector2(14, 8)
	box.add_child(_icon("house", 40))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(v)
	v.add_child(_label("Bapak Simulator", 22, TEXT, 5))
	v.add_child(_label("Rumah Keluarga", 13, TEXT_DIM, 4))
	var hint := get_node_or_null(^"ControlsHint") as Label
	if hint != null:
		hint.position = Vector2(18, 62)
		hint.size = Vector2(420, 40)
		hint.add_theme_font_size_override("font_size", 12)
		hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
		hint.add_theme_constant_override("outline_size", 4)


func _build_clock_money() -> void:
	var date := _panel(Vector2(-332, 10), Vector2(316, 42), true)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	date.add_child(h)
	h.add_child(_icon("calendar", 22))
	_date_label = _label(GameClock.get_date_text(), 15)
	_date_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_date_label)
	_time_icon = _icon("sun", 24, Color(1.0, 0.8, 0.2))
	h.add_child(_time_icon)
	_time_label = _label("07:30", 17)
	h.add_child(_time_label)
	var money := _panel(Vector2(-216, 58), Vector2(200, 40), true)
	var mh := HBoxContainer.new()
	mh.add_theme_constant_override("separation", 8)
	money.add_child(mh)
	mh.add_child(_icon("money", 26, Color(0.3, 0.66, 0.32), Color(0.75, 0.92, 0.7)))
	_money_label = _label(Wallet.format(Wallet.rupiah), 16)
	_money_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mh.add_child(_money_label)


func _build_goals() -> void:
	var p := _panel(Vector2(-276, 106), Vector2(260, 0), true)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	p.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)
	head.add_child(_icon("goals", 20))
	var title := _label("Tujuan Hari Ini", 15)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_goal_count = _label("0/5", 13, TEXT_DIM)
	head.add_child(_goal_count)
	var sep := HSeparator.new()
	sep.add_theme_constant_override("separation", 2)
	v.add_child(sep)
	for g in DailyGoals.GOALS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		v.add_child(row)
		var box := _icon("check_off", 18, TEXT_DIM, Color.WHITE)
		row.add_child(box)
		var l := _label(g[1], 13)
		row.add_child(l)
		_goal_rows[g[0]] = [box, l]


func _build_toolbar() -> void:
	var p := _panel(Vector2(14, -160), Vector2(54, 0))
	p.anchor_top = 0.5
	p.anchor_bottom = 0.5
	var sb := panel_style(12)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	for i in TOOLS.size():
		var t: Array = TOOLS[i]
		var b := _icon_button(t[0], t[1], 44, _on_tool.bind(i))
		v.add_child(b)
		_tool_buttons.append(b)
	_set_active(_tool_buttons, 0)


func _build_status() -> void:
	# Portrait frame (left) overlapping the stats panel (right).
	var frame := _panel(Vector2(14, -138), Vector2(108, 124), false, true)
	var fsb := panel_style(12, Color(0.55, 0.68, 0.8, 0.9))
	fsb.content_margin_left = 3
	fsb.content_margin_right = 3
	fsb.content_margin_top = 3
	fsb.content_margin_bottom = 3
	frame.add_theme_stylebox_override("panel", fsb)
	var tex := TextureRect.new()
	tex.name = "Portrait"
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(tex)
	_portrait_vp = SubViewport.new()
	_portrait_vp.name = "PortraitViewport"
	_portrait_vp.size = Vector2i(160, 184)
	_portrait_vp.transparent_bg = true
	_portrait_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_portrait_vp.positional_shadow_atlas_size = 0
	add_child(_portrait_vp)
	_portrait_cam = Camera3D.new()
	_portrait_cam.fov = 28.0
	_portrait_cam.cull_mask = PORTRAIT_LAYER
	_portrait_cam.near = 0.05
	_portrait_cam.far = 5.0
	_portrait_vp.add_child(_portrait_cam)
	# Soft fill light in front of his face so the portrait is never in
	# shadow (it also brightens his front a little in the main view).
	_portrait_light = OmniLight3D.new()
	_portrait_light.light_cull_mask = PORTRAIT_LAYER
	# Lights are culled by the camera's cull mask too: it must be on the layer.
	_portrait_light.layers = PORTRAIT_LAYER
	_portrait_light.light_energy = 0.7
	_portrait_light.omni_range = 2.4
	_portrait_light.light_color = Color(1.0, 0.95, 0.88)
	_portrait_light.light_specular = 0.1
	_portrait_vp.add_child(_portrait_light)
	tex.texture = _portrait_vp.get_texture()
	var p := _panel(Vector2(116, -132), Vector2(214, 118), false, true)
	var sb := panel_style(12)
	sb.content_margin_left = 16
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	var mood_row := HBoxContainer.new()
	mood_row.add_theme_constant_override("separation", 6)
	v.add_child(mood_row)
	_mood_icon = _icon("smile", 20, GOOD, Color(0.1, 0.15, 0.1))
	mood_row.add_child(_mood_icon)
	_mood_label = _label("Santai", 16)
	mood_row.add_child(_mood_label)
	var name_label := _label(FATHER_NAME, 12, TEXT_DIM)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mood_row.add_child(name_label)
	for n in NEEDS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		v.add_child(row)
		row.add_child(_icon(n[1], 14, TEXT_DIM, Color(0.1, 0.12, 0.18)))
		var l := _label(n[2], 12)
		l.custom_minimum_size = Vector2(58, 0)
		row.add_child(l)
		var bar := NeedBar.new()
		bar.custom_minimum_size = Vector2(96, 10)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		_bars[n[0]] = bar


func _build_menu() -> void:
	var count: int = MENU.size()
	var bw := 46.0
	var width: float = count * bw + (count - 1) * 4 + 16
	var p := _panel(Vector2(-width * 0.5, -66), Vector2(width, 56), false, true)
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	var sb := panel_style(14)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	p.add_child(h)
	for i in count:
		var m: Array = MENU[i]
		var b := _icon_button(m[0], m[1], bw, _on_menu.bind(i))
		h.add_child(b)
		_menu_buttons.append(b)
	_set_active(_menu_buttons, 0)


# --- refresh ------------------------------------------------------------------------------

func _refresh_needs() -> void:
	for key in _bars:
		(_bars[key] as NeedBar).value = FatherNeeds.get_value(key)
	var word := FatherNeeds.get_mood_word()
	_mood_label.text = word
	var avg := FatherNeeds.get_average()
	var happy: bool = word == "Santai" or word == "Senang"
	_mood_icon.icon = "smile" if happy else "frown"
	_mood_icon.color = GOOD if happy else (Color(0.95, 0.75, 0.2) if avg > 0.35 else Color(0.9, 0.3, 0.25))


func _refresh_goals() -> void:
	var done := 0
	for id in _goal_rows:
		var row: Array = _goal_rows[id]
		var is_done: bool = DailyGoals.is_done(id)
		var box := row[0] as HudIcon
		box.icon = "check_on" if is_done else "check_off"
		box.color = GOOD if is_done else TEXT_DIM
		(row[1] as Label).add_theme_color_override("font_color", TEXT_DIM if is_done else TEXT)
		if is_done:
			done += 1
	_goal_count.text = "%d/%d" % [done, DailyGoals.GOALS.size()]


# --- portrait -----------------------------------------------------------------------------

func _setup_portrait() -> void:
	var visual := father.get_node_or_null(^"Visual") as Node3D
	if visual == null:
		return
	for n in visual.find_children("*", "VisualInstance3D", true, false):
		(n as VisualInstance3D).layers |= PORTRAIT_LAYER
	_update_portrait_camera()


func _update_portrait_camera() -> void:
	if father == null or not is_instance_valid(father):
		return
	var visual := father.get_node_or_null(^"Visual") as Node3D
	if visual == null:
		return
	# 1.2: frame the head bone (it drops when he sits), head and shoulders.
	var head: Vector3 = visual.global_transform * Vector3(0, 1.6, 0)
	var animator := father.get_node_or_null(^"Animator") as FatherAnimator
	if animator != null and animator.skeleton != null:
		head = animator.get_head_position()
	var yaw := Basis(Vector3.UP, visual.global_rotation.y)
	var target: Vector3 = head + Vector3(0, -0.09, 0)
	_portrait_cam.global_position = target + yaw * Vector3(0.32, 0.06, 1.25)
	_portrait_cam.look_at(target, Vector3.UP)
	_portrait_light.global_position = head + yaw * Vector3(0.25, 0.12, 0.8)


# --- buttons ------------------------------------------------------------------------------

func _toast(text: String) -> void:
	var ui := get_tree().get_first_node_in_group(&"interaction_ui")
	if ui != null and ui.has_method("show_toast"):
		ui.call("show_toast", text)


func _controller() -> InteractionController:
	if father == null:
		return null
	for c in father.get_children():
		if c is InteractionController:
			return c as InteractionController
	return null


func _on_tool(index: int) -> void:
	if index <= 1:
		_set_active(_tool_buttons, index)
		return
	_toast("Mode %s segera hadir." % TOOLS[index][1])


func _on_menu(index: int) -> void:
	match MENU[index][0]:
		"home":
			_set_active(_menu_buttons, 0)
		"fish":
			_open_fishing_menu()
		"chart":
			_toast("Tujuan hari ini: %d dari %d selesai." % [DailyGoals.count_done(), DailyGoals.GOALS.size()])
		_:
			_toast("Menu %s segera hadir." % MENU[index][1])


## The fish button: opens the same destination menu as the Fishing Gear.
func _open_fishing_menu() -> void:
	var ctrl := _controller()
	if ctrl == null or ctrl.is_busy():
		return
	var trip: Interactable = null
	for n in get_tree().root.find_children("*", "Area3D", true, false):
		if n is FishingTripInteraction:
			trip = n as Interactable
			break
	if trip != null:
		ctrl.use(trip)


## A rounded need bar that turns from green to amber to red as it empties.
class NeedBar:
	extends Control

	var value: float = 1.0:
		set(v):
			value = clampf(v, 0.0, 1.0)
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(1, 1, 1, 0.15)
		bg.set_corner_radius_all(int(size.y * 0.5))
		draw_style_box(bg, r)
		if value <= 0.001:
			return
		var fill := StyleBoxFlat.new()
		var c := Color(0.34, 0.78, 0.3)
		if value < 0.3:
			c = Color(0.9, 0.3, 0.25)
		elif value < 0.55:
			c = Color(0.95, 0.75, 0.2)
		fill.bg_color = c
		fill.set_corner_radius_all(int(size.y * 0.5))
		draw_style_box(fill, Rect2(Vector2.ZERO, Vector2(maxf(size.y, size.x * value), size.y)))
