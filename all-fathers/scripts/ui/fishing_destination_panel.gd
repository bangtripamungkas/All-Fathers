class_name FishingDestinationPanel
extends Control
## "Where to go fishing?" - the destination menu opened by the Fishing Gear
## at home (1.0.1). One LocationCard per location (picture, name, short
## description, number of catchable species, water, spots). Playable places
## can be chosen; others say Coming soon and cannot. Nothing starts until a
## playable card is chosen.
##
## Mouse / touch: tap a card; Cancel or tap outside closes. Keyboard: 1-9
## choose, E / Esc close (the InteractionController's keys). The cards wrap
## into as many columns as fit, and the panel scrolls on small screens.

const GOLD := LocationCard.GOLD

## Read by InteractionUI: this panel fills the screen (the info box hides).
var covers_screen: bool = true
var trip: FishingTripInteraction

var _overlay: ColorRect
var _scroll: ScrollContainer
var _content: VBoxContainer
var _grid: GridContainer
var _travel_label: Label
var _locations: Array[FishingLocation] = []
var _cards: Array[LocationCard] = []
var _leaving: bool = false


## Called by InteractionUI with the interaction that opened the panel.
func setup(source: Node) -> void:
	trip = source as FishingTripInteraction
	_locations = trip.get_locations() if trip != null else []
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	_refresh()
	_fit()
	_fit.call_deferred()
	# Controller: D-pad + A pick a card, B closes (interact_exit).
	GamepadUI.focus_cards(_cards)


func get_cards() -> Array[LocationCard]:
	return _cards


## Pick the n-th location (0-based). True if the trip started.
func choose(index: int) -> bool:
	if _leaving or index < 0 or index >= _locations.size() or trip == null:
		return false
	var loc: FishingLocation = _locations[index]
	if not FishingSite.can_visit(loc):
		return false
	if not trip.go(loc.location_id):
		return false
	_leaving = true
	_travel_label.text = "Heading to %s..." % loc.display_name
	_travel_label.visible = true
	for c in _cards:
		c.disabled = true
	return true


func cancel() -> void:
	if not _leaving and trip != null:
		trip.cancel()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode >= KEY_1 and key.keycode <= KEY_9:
		choose(key.keycode - KEY_1)
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _grid != null:
		_fit()


func _refresh() -> void:
	for i in _cards.size():
		var loc: FishingLocation = _locations[i]
		var ok: bool = FishingSite.can_visit(loc)
		var status: String = "Tap to go fishing  [%d]" % (i + 1) if ok else "COMING SOON - %s" % loc.unavailable_text
		_cards[i].set_state(status, false, ok)


## Columns that fit the screen; the scroll area never bigger than the screen.
func _fit() -> void:
	var vp: Vector2 = get_viewport_rect().size
	_grid.columns = clampi(int((vp.x - 60.0) / (LocationCard.WIDTH + 12.0)), 1, maxi(_locations.size(), 1))
	var want: Vector2 = _content.get_combined_minimum_size()
	_scroll.custom_minimum_size = Vector2(minf(want.x, vp.x - 40.0), minf(want.y, vp.y - 40.0))


func _build() -> void:
	_overlay = ColorRect.new()
	_overlay.name = "Overlay"
	_overlay.color = Color(0, 0, 0, 0.6)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)
	_overlay.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			cancel())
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
	_content.add_theme_constant_override("separation", 8)
	_scroll.add_child(_content)
	var title := LocationCard.label(_content, "Where shall we fish today?", 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, false)
	title.name = "Title"
	_grid = GridContainer.new()
	_grid.name = "Cards"
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_content.add_child(_grid)
	for i in _locations.size():
		var card := LocationCard.create(_locations[i], i)
		card.pressed.connect(choose.bind(i))
		_cards.append(card)
		_grid.add_child(card)
	_travel_label = LocationCard.label(_content, "", 18, GOLD, HORIZONTAL_ALIGNMENT_CENTER, false)
	_travel_label.visible = false
	var cancel_button := Button.new()
	cancel_button.name = "Cancel"
	cancel_button.text = "Cancel - stay home"
	cancel_button.focus_mode = Control.FOCUS_NONE
	cancel_button.custom_minimum_size = Vector2(260, 52)
	cancel_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel_button.add_theme_font_size_override("font_size", 20)
	cancel_button.pressed.connect(cancel)
	_content.add_child(cancel_button)
