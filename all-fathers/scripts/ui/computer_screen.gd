extends PanelContainer
## A basic placeholder computer desktop ("BapakOS"). The app buttons only
## show a short message for now.

const APP_MESSAGES: Dictionary = {
	"Email": "1 new email from Ibu: \"Pak, jangan lupa beli galon ya.\"",
	"News": "Today's headline: chilli prices are up again this week.",
	"Calculator": "The calculator is coming in a future update.",
	"Solitaire": "Bapak plays one round of Solitaire... and loses.",
}

@onready var _clock: Label = $VBox/TitleBar/Clock
@onready var _apps: GridContainer = $VBox/Desktop/VBox/Apps
@onready var _status: Label = $VBox/Desktop/VBox/Status


func _ready() -> void:
	for child in _apps.get_children():
		var button := child as Button
		if button != null:
			# No keyboard focus, so E / Space / Esc keep controlling the game.
			button.focus_mode = Control.FOCUS_NONE
			button.pressed.connect(_on_app_pressed.bind(button.text))
	_update_clock()


func _process(_delta: float) -> void:
	_update_clock()


## Called by InteractionUI; nothing to configure yet.
func setup(_source: Node) -> void:
	pass


func open_app(app_name: String) -> void:
	_on_app_pressed(app_name)


func get_status_text() -> String:
	return _status.text


func _on_app_pressed(app_name: String) -> void:
	_status.text = APP_MESSAGES.get(app_name, "This app isn't installed yet.")


func _update_clock() -> void:
	_clock.text = Time.get_time_string_from_system().substr(0, 5)
