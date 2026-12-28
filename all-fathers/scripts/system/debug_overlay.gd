extends CanvasLayer
## FPS counter and performance panel for testing on devices (Android 1.0.1).
## Autoload "DebugOverlay"; only exists in debug builds (the debug APK).
##
## - Compact: one line at the bottom centre: FPS, frame time (worst frame),
##   3D render resolution and the quality profile. Tap it for the details.
## - Details: draw calls, objects, triangles, video / static memory, device
##   and GPU, plus test buttons: 3D scale, Quality, Shadows (GraphicsManager).
## - F3 or a three-finger tap cycles compact -> details -> hidden.

enum Mode { COMPACT, DETAILS, HIDDEN }

## Seconds between text updates (the FPS is averaged over this window).
@export var update_interval: float = 0.5

var mode: Mode = Mode.COMPACT

var _panel: PanelContainer
var _label: Label
var _buttons: HBoxContainer
var _scale_button: Button
var _quality_button: Button
var _shadow_button: Button
var _time: float = 0.0
var _frames: int = 0
var _worst: float = 0.0
var _fps: float = 0.0
var _avg_ms: float = 0.0
var _worst_ms: float = 0.0


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	GraphicsManager.changed.connect(_refresh_buttons)
	_set_mode(mode)


func _process(delta: float) -> void:
	_time += delta
	_frames += 1
	_worst = maxf(_worst, delta)
	if _time < update_interval:
		return
	_fps = _frames / _time
	_avg_ms = 1000.0 * _time / _frames
	_worst_ms = 1000.0 * _worst
	_time = 0.0
	_frames = 0
	_worst = 0.0
	if mode != Mode.HIDDEN:
		_label.text = _text()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F3:
		_set_mode(((mode + 1) % 3) as Mode)
		get_viewport().set_input_as_handled()
		return
	var touch := event as InputEventScreenTouch
	if touch != null and touch.pressed and touch.index == 2:
		_set_mode(((mode + 1) % 3) as Mode)


func _set_mode(value: Mode) -> void:
	mode = value
	_panel.visible = mode != Mode.HIDDEN
	_buttons.visible = mode == Mode.DETAILS
	_refresh_buttons()
	_label.text = _text()


func _text() -> String:
	var size: Vector2i = DisplayServer.window_get_size()
	var scale: float = GraphicsManager.effective_render_scale()
	# Kept short: the compact line must stay clear of the touch joystick zone.
	var line := "%d FPS  %.1f ms  3D %d%%  %s" % [roundi(_fps), _avg_ms, roundi(scale * 100.0), _quality_text()]
	if mode != Mode.DETAILS:
		return line
	line = "%d FPS   %.1f ms (worst %.0f ms)   3D %dx%d (%d%%)   %s" % [
			roundi(_fps), _avg_ms, _worst_ms, roundi(size.x * scale), roundi(size.y * scale),
			roundi(scale * 100.0), _quality_text()]
	var draws: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var objects: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	var prims: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var vmem: float = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	var mem: float = Performance.get_monitor(Performance.MEMORY_STATIC)
	var scene: Node = get_tree().current_scene
	return "%s\nDraw calls %d   Objects %d   Triangles %s   Nodes %d\nVideo mem %s   RAM (static) %s   Screen %dx%d\n%s  |  %s  |  %s\nScene: %s" % [
			line, draws, objects, _short(prims), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			String.humanize_size(int(vmem)), String.humanize_size(int(mem)), size.x, size.y,
			OS.get_model_name(), RenderingServer.get_video_adapter_name(),
			RenderingServer.get_video_adapter_api_version(),
			scene.name if scene != null else "-"]


func _quality_text() -> String:
	var q: String = "LOW" if GraphicsManager.effective_quality() == 1 else "HIGH"
	if GraphicsManager.quality >= 0:
		return q + " set"
	if GraphicsManager.is_detecting():
		return q + " measuring"
	return q


func _short(n: int) -> String:
	if n >= 1000000:
		return "%.1fM" % (n / 1000000.0)
	if n >= 1000:
		return "%.0fk" % (n / 1000.0)
	return str(n)


func _refresh_buttons() -> void:
	if _scale_button == null:
		return
	var s: float = GraphicsManager.render_scale
	_scale_button.text = "3D scale: %s" % ("Auto (%d%%)" % roundi(GraphicsManager.effective_render_scale() * 100.0) if s < 0.0 else "%d%%" % roundi(s * 100.0))
	var q: String = "Low" if GraphicsManager.effective_quality() == 1 else "High"
	_quality_button.text = "Quality: %s" % (("Auto (%s)" % q) if GraphicsManager.quality < 0 else q)
	var sh: String = "On" if GraphicsManager.effective_shadows() else "Off"
	_shadow_button.text = "Shadows: %s" % (("Auto (%s)" % sh) if GraphicsManager.shadow_mode < 0 else sh)
	if mode != Mode.HIDDEN:
		_label.text = _text()


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.6)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(6)
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	_panel.add_theme_stylebox_override("panel", style)
	# Bottom centre; grows up and to both sides with its content.
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_bottom = -2.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	_panel.gui_input.connect(_on_panel_input)
	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(vbox)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(0.75, 1.0, 0.75))
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_label)
	_buttons = HBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 8)
	vbox.add_child(_buttons)
	_scale_button = _button(GraphicsManager.cycle_render_scale)
	_quality_button = _button(GraphicsManager.cycle_quality)
	_shadow_button = _button(GraphicsManager.cycle_shadows)
	var hide_button := _button(_set_mode.bind(Mode.COMPACT))
	hide_button.text = "Close"


func _button(action: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 44)
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(action)
	_buttons.add_child(b)
	return b


## Tapping the compact line opens the details.
func _on_panel_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and mode == Mode.COMPACT:
		_set_mode(Mode.DETAILS)
		_panel.accept_event()
