class_name InteractionUI
extends CanvasLayer
## Shows the "Press E" prompt, an info panel while an interaction is active,
## short notifications, and object-specific panels (fridge, computer).
## It only listens to an InteractionController; it never controls the game.

## The father's InteractionController (assigned in the main scene).
@export var controller: InteractionController
## Seconds a notification stays on screen.
@export var toast_duration: float = 3.0

var _panel: Control
var _toast_time_left: float = 0.0
## Touch screen: prompts name the on-screen USE / BACK button (TouchControls);
## with a controller connected they name A / B instead.
var _touch: bool = false

@onready var _prompt: PanelContainer = $Prompt
@onready var _prompt_label: Label = $Prompt/Label
@onready var _info: PanelContainer = $InfoPanel
@onready var _info_title: Label = $InfoPanel/VBox/Title
@onready var _info_description: Label = $InfoPanel/VBox/Description
@onready var _info_hint: Label = $InfoPanel/VBox/Hint
@onready var _toast: PanelContainer = $Toast
@onready var _toast_label: Label = $Toast/Label
@onready var _panel_host: Control = $PanelHost


func _ready() -> void:
	add_to_group(&"interaction_ui")
	_touch = DisplayServer.is_touchscreen_available()
	_prompt.hide()
	_info.hide()
	_toast.hide()
	if controller == null:
		push_warning("InteractionUI: no InteractionController assigned.")
		return
	controller.focus_changed.connect(_on_focus_changed)
	controller.interaction_started.connect(_on_started)
	controller.interaction_stopped.connect(_on_stopped)
	controller.interaction_toggled.connect(_on_toggled)


func _process(delta: float) -> void:
	if _toast_time_left > 0.0:
		_toast_time_left -= delta
		if _toast_time_left <= 0.0:
			_toast.hide()


## True while a full-screen panel (the fishing destination menu) is open;
## the touch controls hide their button then (the panel has its own Cancel).
func has_covering_panel() -> bool:
	return _panel != null and _panel.get("covers_screen") == true


func show_toast(text: String) -> void:
	if text.is_empty():
		return
	_toast_label.text = text
	_toast.show()
	_toast_time_left = toast_duration


func _on_focus_changed(target: Interactable) -> void:
	if target == null:
		_prompt.hide()
		return
	var key: String = "Press A" if GamepadUI.connected() else ("Tap USE" if _touch else "Press E")
	_prompt_label.text = "%s\n%s to %s" % [target.display_name, key, target.get_prompt()]
	_prompt.show()


func _on_started(target: Interactable) -> void:
	_prompt.hide()
	_info_title.text = target.display_name
	_info_description.text = target.get_description()
	var keys: String = "A / B" if GamepadUI.connected() else ("BACK" if _touch else "E / Esc")
	_info_hint.text = "%s: %s" % [keys, target.stop_prompt]
	_info.show()
	if target.panel_scene != null:
		_panel = target.panel_scene.instantiate() as Control
		_panel_host.add_child(_panel)
		if _panel.has_method("setup"):
			_panel.call("setup", target)
		# A full-screen panel (the fishing destination menu) hides the info box.
		if _panel.get("covers_screen") == true:
			_info.hide()


func _on_stopped(_target: Interactable) -> void:
	_info.hide()
	if _panel != null:
		_panel.queue_free()
		_panel = null


func _on_toggled(target: Interactable) -> void:
	show_toast(target.get_description())
