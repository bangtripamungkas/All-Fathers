class_name TouchControls
extends CanvasLayer
## On-screen controls for phones and tablets in the house (Android 1.0.1).
##
## - A floating joystick in the lower left: put a finger anywhere in that
##   zone and drag. It presses the same move_* actions as WASD (with analog
##   strength), so FatherController needs no changes.
## - A round button in the lower right: "USE" when something is in reach,
##   "BACK" while an interaction holds the father. It does exactly what E
##   does in InteractionController.
##
## Only shown on touch screens (or with force_show for testing), and hidden
## while a game controller is connected (A / B / left stick then do the same
## jobs, see GamepadUI). The HUD hint follows the active input. Touches are
## read raw in _input with their finger index, so the joystick and the button
## work at the same time (emulated mouse clicks only exist for finger 0).

## The father's InteractionController (assigned in the main scene).
@export var controller: InteractionController
## Optional: used to hide the button while a full-screen menu is open.
@export var interaction_ui: InteractionUI
## Optional: the HUD controls hint, rewritten for touch.
@export var hint_label: Label
## Show the controls even without a touch screen (tests).
@export var force_show: bool = false

@export_group("Joystick")
## Radius of the joystick ring in UI pixels (base viewport 1152x648).
@export var stick_radius: float = 80.0
## Radius of the knob.
@export var knob_radius: float = 34.0
## Where the ring rests, measured from the lower-left corner.
@export var stick_rest_offset: Vector2 = Vector2(150.0, 150.0)
## A touch starts the joystick when it lands left of this fraction of the
## screen width and below this fraction of its height.
@export var stick_zone: Vector2 = Vector2(0.45, 0.35)

@export_group("Button")
## Radius of the USE / BACK button.
@export var button_radius: float = 58.0
## Button centre, measured from the lower-right corner.
@export var button_offset: Vector2 = Vector2(130.0, 140.0)

const MOVE_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_forward", &"move_back"]

var _enabled: bool = false
var _canvas: Control
## "keyboard", "touch" or "pad": which controls the HUD hint describes.
var _hint_mode: String = ""

var _stick_visible: bool = false
var _stick_index: int = -1
var _stick_origin: Vector2
var _stick_vector: Vector2 = Vector2.ZERO

var _button_visible: bool = false
var _button_index: int = -1
var _button_text: String = "USE"


const HINT_TITLE := ""
const HINTS := {
	"keyboard": "WASD: move   E: interact   Esc: stop   Wheel / + -: zoom",
	"touch": "Joystick: move   USE: interact   BACK: stop",
	"pad": "Left stick: move   A: interact   B: stop",
}


func _ready() -> void:
	_enabled = force_show or DisplayServer.is_touchscreen_available()
	_canvas = Control.new()
	_canvas.name = "Canvas"
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_on_canvas_draw)


func _exit_tree() -> void:
	# Input.action_press outlives the scene: never leave the father walking.
	_release_stick()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_release_stick()
		_button_index = -1


func _process(_delta: float) -> void:
	var pad: bool = GamepadUI.connected()
	_update_hint("pad" if pad else ("touch" if _enabled else "keyboard"))
	var show_touch: bool = _enabled and not pad
	var busy: bool = controller != null and controller.is_busy()
	var covered: bool = interaction_ui != null and interaction_ui.has_covering_panel()
	_stick_visible = show_touch and controller != null and not busy
	_button_visible = show_touch and not covered and (busy or (controller != null and controller.focused != null))
	_button_text = "BACK" if busy else "USE"
	if not _stick_visible and _stick_index != -1:
		_release_stick()
	if not _button_visible:
		_button_index = -1
	_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _button_visible and _button_index == -1 \
					and touch.position.distance_to(_button_center()) <= button_radius * 1.2:
				_button_index = touch.index
				_press_button()
				get_viewport().set_input_as_handled()
			elif _stick_visible and _stick_index == -1 and _in_stick_zone(touch.position):
				_stick_index = touch.index
				_stick_origin = _clamp_origin(touch.position)
				_set_stick((touch.position - _stick_origin))
				get_viewport().set_input_as_handled()
		else:
			if touch.index == _stick_index:
				_release_stick()
				get_viewport().set_input_as_handled()
			elif touch.index == _button_index:
				_button_index = -1
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _stick_index:
			_set_stick(drag.position - _stick_origin)
			get_viewport().set_input_as_handled()


func _update_hint(mode: String) -> void:
	if mode == _hint_mode:
		return
	_hint_mode = mode
	if hint_label != null:
		hint_label.text = HINTS[mode] if HINT_TITLE.is_empty() else "%s\n%s" % [HINT_TITLE, HINTS[mode]]


## Same logic as InteractionController._unhandled_input for E.
func _press_button() -> void:
	if controller == null:
		return
	if controller.is_busy():
		controller.stop_active()
	elif controller.focused != null:
		controller.use(controller.focused)


func _set_stick(offset: Vector2) -> void:
	_stick_vector = offset.limit_length(stick_radius) / stick_radius
	_apply_axis(&"move_left", &"move_right", _stick_vector.x)
	_apply_axis(&"move_forward", &"move_back", _stick_vector.y)


func _apply_axis(negative: StringName, positive: StringName, value: float) -> void:
	if value > 0.0:
		Input.action_release(negative)
		Input.action_press(positive, value)
	elif value < 0.0:
		Input.action_release(positive)
		Input.action_press(negative, -value)
	else:
		Input.action_release(negative)
		Input.action_release(positive)


func _release_stick() -> void:
	if _stick_index == -1 and _stick_vector == Vector2.ZERO:
		return
	_stick_index = -1
	_stick_vector = Vector2.ZERO
	for action in MOVE_ACTIONS:
		Input.action_release(action)


func _screen_size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _stick_rest() -> Vector2:
	return Vector2(stick_rest_offset.x, _screen_size().y - stick_rest_offset.y)


func _button_center() -> Vector2:
	var size := _screen_size()
	return Vector2(size.x - button_offset.x, size.y - button_offset.y)


func _in_stick_zone(pos: Vector2) -> bool:
	var size := _screen_size()
	return pos.x <= size.x * stick_zone.x and pos.y >= size.y * stick_zone.y


## Keeps the whole ring on screen when the finger lands near an edge.
func _clamp_origin(pos: Vector2) -> Vector2:
	var size := _screen_size()
	var margin: float = stick_radius + 8.0
	return Vector2(clampf(pos.x, margin, size.x - margin), clampf(pos.y, margin, size.y - margin))


func _on_canvas_draw() -> void:
	if _stick_visible:
		var active: bool = _stick_index != -1
		var center: Vector2 = _stick_origin if active else _stick_rest()
		var alpha: float = 1.0 if active else 0.55
		_canvas.draw_circle(center, stick_radius, Color(0, 0, 0, 0.28 * alpha), true, -1.0, true)
		_canvas.draw_arc(center, stick_radius, 0.0, TAU, 48, Color(1, 1, 1, 0.6 * alpha), 3.0, true)
		var knob: Vector2 = center + _stick_vector * stick_radius
		_canvas.draw_circle(knob, knob_radius, Color(1, 1, 1, 0.55 * alpha), true, -1.0, true)
	if _button_visible:
		var c: Vector2 = _button_center()
		var down: bool = _button_index != -1
		_canvas.draw_circle(c, button_radius, Color(0, 0, 0, 0.5 if down else 0.32), true, -1.0, true)
		_canvas.draw_arc(c, button_radius, 0.0, TAU, 48, Color(1, 1, 1, 0.85), 3.0, true)
		var font: Font = ThemeDB.fallback_font
		var font_size: int = 26
		var text_size: Vector2 = font.get_string_size(_button_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var baseline := Vector2(c.x - text_size.x * 0.5, c.y + font.get_ascent(font_size) * 0.5 - 2.0)
		_canvas.draw_string_outline(font, baseline, _button_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0, 0, 0, 0.8))
		_canvas.draw_string(font, baseline, _button_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)
