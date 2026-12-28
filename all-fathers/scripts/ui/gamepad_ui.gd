class_name GamepadUI
extends RefCounted
## Small helpers for game controllers (Android 1.0.1, e.g. GameSir X5 Lite).
##
## Controllers use the standard Xbox layout that Godot maps on every
## platform: A confirm / use, B back, X bait, Y gear, View (Back) location,
## LB camera view, RB clock, Start home, left stick + D-pad move / aim,
## RT reel in (like A), LT reel out (like B).
##
## Menus built from Buttons (bait, gear, location, destination cards) keep
## focus_mode NONE so the keyboard's Space never presses a card by accident.
## When a controller is connected, focus_cards() makes the cards focusable
## and focuses one: Godot's built-in ui_* actions then move between cards
## with the D-pad / stick and press the focused one with A.


## Tests: behave as if a controller were connected.
static var simulate_connected: bool = false


## True while at least one controller is connected.
static func connected() -> bool:
	return simulate_connected or not Input.get_connected_joypads().is_empty()


## Focuses cards[preferred] (or the first enabled card) if a controller is
## connected. Call it after the menu became visible.
static func focus_cards(cards: Array, preferred: int = 0) -> void:
	if cards.is_empty() or not connected():
		return
	for card in cards:
		var control := card as Control
		if control.focus_mode != Control.FOCUS_ALL:
			control.focus_mode = Control.FOCUS_ALL
			control.add_theme_stylebox_override("focus", focus_frame())
	var index: int = clampi(preferred, 0, cards.size() - 1)
	if (cards[index] as BaseButton).disabled:
		for i in cards.size():
			if not (cards[i] as BaseButton).disabled:
				index = i
				break
	var target: Control = cards[index]
	# Scroll lists follow the focused card.
	var parent: Node = target.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			(parent as ScrollContainer).follow_focus = true
			break
		parent = parent.get_parent()
	target.grab_focus.call_deferred()


## A bright frame drawn over the focused card (the cards' own gold frame
## marks the equipped item, so focus needs its own look).
static func focus_frame() -> StyleBoxFlat:
	var frame := StyleBoxFlat.new()
	frame.draw_center = false
	frame.border_color = Color(1, 1, 1, 0.95)
	frame.set_border_width_all(4)
	frame.set_corner_radius_all(12)
	frame.set_expand_margin_all(3)
	return frame


## The button of a controller button press (not released, not echo), or -1.
static func pressed_button(event: InputEvent) -> int:
	var jb := event as InputEventJoypadButton
	if jb == null or not jb.pressed:
		return -1
	return jb.button_index
