class_name LocationSelector
extends Control
## The location menu (1.0), built like the bait and Rod & Hook menus: the
## location name in the top bar is a button that opens a full-screen panel
## with one card per location - name, local name, water type, depth,
## temperature, clarity, current, the fish found there, its fishing spots
## and a description - and whether you can go there. Tapping another
## available location travels there (FishingSite.travel_to: the fishing
## scene reloads with it; bait, rod and hook stay as chosen).
##
## Only while the line is in (FishingSite.can_travel). Keyboard: L opens /
## closes, 1-9 pick a location, Esc / Space / Enter close. Mouse and touch:
## tap a card, tap outside or Done to close. The cards wrap into as many
## columns as fit (one on a portrait phone) and the panel scrolls.
##
## No unlocks, money or travel costs: every available location is open.

signal opened_changed(open: bool)

const CARD_WIDTH := LocationCard.WIDTH
const GOLD := BaitSelector.GOLD

var site: FishingSite
var controller: FishingController
var open_button: Button

var _overlay: ColorRect
var _scroll: ScrollContainer
var _content: VBoxContainer
var _grid: GridContainer
var _travel_label: Label
var _locations: Array[FishingLocation] = []
var _cards: Array[LocationCard] = []


## title: the top bar's location title label; the button takes its place.
func setup(fishing_site: FishingSite, fishing_controller: FishingController, top_bar: Control, title: Label = null) -> void:
	site = fishing_site
	controller = fishing_controller
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	open_button = Button.new()
	open_button.name = "LocationButton"
	open_button.custom_minimum_size = Vector2(80, 52)
	open_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	open_button.focus_mode = Control.FOCUS_NONE
	open_button.clip_text = true
	open_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	open_button.add_theme_font_size_override("font_size", 15)
	open_button.tooltip_text = "Choose where to fish (L)"
	open_button.pressed.connect(toggle)
	if top_bar != null:
		top_bar.add_child(open_button)
		if title != null and title.get_parent() == top_bar:
			top_bar.move_child(open_button, title.get_index())
			title.visible = false
	_locations = site.get_locations() if site != null else []
	_build_overlay()
	if controller != null:
		controller.state_changed.connect(_on_state_changed)
		_on_state_changed(controller.state)
	_refresh()


func is_open() -> bool:
	return _overlay != null and _overlay.visible


func toggle() -> void:
	set_open(not is_open())


func set_open(value: bool) -> void:
	if value and (site == null or not site.can_travel()):
		value = false
	if _overlay.visible == value:
		return
	_overlay.visible = value
	if value:
		_refresh()
		_fit()
		_fit.call_deferred()
		GamepadUI.focus_cards(_cards, _locations.find(site.location))
	opened_changed.emit(value)


## Pick the n-th location (0-based): travel there if it is available and
## not the current one. Returns true if travel started.
func choose(index: int) -> bool:
	if index < 0 or index >= _locations.size() or site == null:
		return false
	var loc: FishingLocation = _locations[index]
	if loc == site.location:
		set_open(false)
		return false
	if not FishingSite.can_visit(loc):
		return false
	if site.travel_to(loc.location_id):
		_travel_label.text = "Travelling to %s..." % loc.display_name
		_travel_label.visible = true
		for c in _cards:
			c.disabled = true
		return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	# Controller: BACK opens / closes, B closes, the D-pad + A pick a card
	# (GUI focus, see GamepadUI).
	var pad_button: int = GamepadUI.pressed_button(event)
	if pad_button >= 0:
		if site == null:
			return
		if pad_button == JOY_BUTTON_BACK:
			toggle()
			get_viewport().set_input_as_handled()
		elif is_open():
			if pad_button == JOY_BUTTON_B:
				set_open(false)
			get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or site == null:
		return
	if key.keycode == KEY_L:
		toggle()
		get_viewport().set_input_as_handled()
		return
	if not is_open():
		return
	if key.keycode >= KEY_1 and key.keycode <= KEY_9:
		choose(key.keycode - KEY_1)
	elif key.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		set_open(false)
	get_viewport().set_input_as_handled()


func _on_state_changed(state: FishingController.State) -> void:
	open_button.disabled = state != FishingController.State.IDLE
	if state != FishingController.State.IDLE:
		set_open(false)


func _refresh() -> void:
	var here: FishingLocation = site.location if site != null else null
	# Two short lines, like the Rod / Hook button (the top bar is tight).
	open_button.text = here.display_name.replace(" ", "\n") if here != null else "Location"
	open_button.tooltip_text = "%s - %s. Choose where to fish (L)" % [here.display_name, here.local_name] if here != null else "Choose where to fish (L)"
	for i in _cards.size():
		var loc: FishingLocation = _locations[i]
		var current: bool = loc == here
		var status: String
		if current:
			status = "YOU ARE HERE"
		elif FishingSite.can_visit(loc):
			status = "Tap to travel  [%d]" % (i + 1)
		else:
			status = loc.unavailable_text
		_cards[i].set_state(status, current, FishingSite.can_visit(loc))


## Columns that fit the screen; the scroll area never bigger than the screen.
func _fit() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var cols: int = clampi(int((vp.x - 60.0) / (CARD_WIDTH + 12.0)), 1, maxi(_locations.size(), 1))
	_grid.columns = cols
	var want: Vector2 = _content.get_combined_minimum_size()
	_scroll.custom_minimum_size = Vector2(minf(want.x, vp.x - 40.0), minf(want.y, vp.y - 40.0))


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
	panel.name = "Panel"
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
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(_scroll)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 10)
	_scroll.add_child(_content)
	var title := _label(_content, "Where to fish?", 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, false)
	title.name = "Title"
	_grid = GridContainer.new()
	_grid.name = "Cards"
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_content.add_child(_grid)
	for i in _locations.size():
		var card := LocationCard.create(_locations[i], i)
		card.pressed.connect(choose.bind(i))
		_cards.append(card)
		_grid.add_child(card)
	_travel_label = _label(_content, "", 18, GOLD, HORIZONTAL_ALIGNMENT_CENTER, false)
	_travel_label.visible = false
	var done := Button.new()
	done.name = "Done"
	done.text = "Done"
	done.focus_mode = Control.FOCUS_NONE
	done.custom_minimum_size = Vector2(220, 52)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.add_theme_font_size_override("font_size", 22)
	done.pressed.connect(set_open.bind(false))
	_content.add_child(done)


func _label(parent: Control, text: String, size: int, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, wrap: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	# Wrapped labels only inside the fixed-size cards (see EquipmentSelector).
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l
