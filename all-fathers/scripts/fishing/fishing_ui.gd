class_name FishingUI
extends CanvasLayer
## Fishing screen UI: action button, power meter, bite alert, reel meters,
## catch results with a 3D fish preview, and the Home button.
##
## Mouse and touch both work: on Android, Godot turns touches into mouse
## clicks (Project Settings > Input Devices > Pointing > Emulate Mouse From
## Touch, on by default), so the same code handles both.
##
## Controls (0.6):
##   PC     - CAST / REEL IN: left mouse, Space or the big button.
##            REEL OUT: right mouse, S or Down.  AIM: A / D or Left / Right.
##            0.9: in the fight A / D (or < >) steer the rod against the fish.
##            B = bait menu, G = Rod & Hook menu (on the dock only).
##            1.0: L = location menu (the location name in the top bar).
##   Mobile - CAST / REEL IN: the big button (right thumb) or the screen.
##            REEL OUT and the < > aim buttons sit bottom-left (left thumb);
##            in the fight the < > steer buttons sit above REEL OUT.

@export var controller: FishingController
## Scene to return to. Empty = the project's main scene (the house).
@export_file("*.tscn") var home_scene: String = ""
## Results screen: seconds before Space / the action key can continue
## (so a key still held from the fight does not skip the catch).
@export var result_key_delay: float = 0.5
## Optional: enables the Underwater / Surface view button.
@export var camera_director: FishingCameraDirector
## Optional in-game clock, shown in the top bar.
@export var clock: GameClock
## Tapping the clock skips to the next time of day (handy for testing).
@export var allow_time_skip: bool = true
## Shown when a new time of day starts (morning, afternoon, evening, night).
@export var period_messages: PackedStringArray = PackedStringArray([
	"Morning - the tilapia are feeding.",
	"Afternoon - the heat makes the fish lazy.",
	"Evening - big fish start to move...",
	"Night - the old armoured ones come out of the deep.",
])
## How long the cast ruler stays visible after the float lands (seconds).
@export var ruler_hold_time: float = 3.5
## Results screen background per size class (MISERABLE .. MONSTER). Empty =
## FishData.SIZE_CLASS_BACKGROUNDS (blue, cyan, teal, gold, orange, maroon).
@export var result_backgrounds: Array[Color] = []
## Below this width/height ratio the results screen stacks its columns.
@export var result_stack_below_aspect: float = 1.0

const BUTTON_TEXT := {
	FishingController.State.IDLE: "HOLD TO\nCAST",
	FishingController.State.CHARGING: "RELEASE\nTO CAST",
	FishingController.State.CASTING: "...",
	FishingController.State.WAITING: "HOLD TO\nREEL IN",
	FishingController.State.BITE: "HOOK!",
	FishingController.State.REELING: "HOLD TO\nREEL IN",
	FishingController.State.RESULT: "...",
}
## Results header by size class (MISERABLE .. MONSTER).
const CATCH_HEADERS := ["A tiddler... but it counts!", "You caught a fish!", "Nice catch!",
		"Great catch!", "WHAT A HUGE ONE!", "WHAT A MONSTER!"]
const HINT_TEXT := {
	FishingController.State.IDLE: "Aim with A / D, the arrow keys or < >. Hold CAST (button, screen or Space) and release near the top.",
	FishingController.State.CHARGING: "Release at the top! Held too long, the power falls back - at 10% it casts by itself.",
	FishingController.State.WAITING: "Tap REEL IN = twitch, hold = retrieve (longer = faster), let go = rest. Float plunges? HOOK fast!",
	FishingController.State.BITE: "HOOK NOW! Tap / Space / click / Down",
	FishingController.State.REELING: "REEL IN (left mouse / Space / button) while it rests. REEL OUT (right mouse / S / button) when the tension is high or it runs. Steer against its run: A / D or < >.",
}

## HINT_TEXT for controller players.
const PAD_HINT_TEXT := {
	FishingController.State.IDLE: "Aim with the left stick or D-pad. Hold A (or RT) to cast and release near the top.",
	FishingController.State.CHARGING: "Release at the top! Held too long, the power falls back - at 10% it casts by itself.",
	FishingController.State.WAITING: "Tap A = twitch, hold = retrieve (longer = faster), let go = rest. Float plunges? HOOK fast!",
	FishingController.State.BITE: "HOOK NOW! Press A or B",
	FishingController.State.REELING: "Hold A / RT to reel in while it rests. Hold B / LT to reel out when the tension is high or it runs. Steer against its run with the left stick.",
}
## Stick values below this count as centred.
const PAD_STICK_DEADZONE := 0.25

var _alert_time: float = 0.0
## Seconds the cast ruler stays up after the float lands (shows the landing distance).
var _ruler_time: float = 0.0
## Aim controls held: keyboard and on-screen buttons, left and right.
var _aim_held := {"key_left": false, "key_right": false, "button_left": false, "button_right": false}
## REEL OUT held: keyboard, right mouse button, on-screen button.
var _out_held := {"key": false, "mouse": false, "button": false, "pad": false}
## A controller is connected (1.0.1 Android): the on-screen fishing buttons
## hide and the hints name controller buttons. A / B / D-pad come through the
## input map; the left stick (analog aim) and the triggers are polled here.
var _pad_mode: bool = false
## Left stick aim, -1..1 (added to the keyboard / button aim).
var _pad_aim: float = 0.0
## RT held (acts like A / Space).
var _pad_rt: bool = false
## Seconds the results panel has been open.
var _result_time: float = 0.0

@onready var _touch_area: Control = $TouchArea
@onready var _top_bar: Control = $TopBar
@onready var _home_button: Button = $TopBar/HomeButton
@onready var _catches_label: Label = $TopBar/Catches
@onready var _view_button: Button = $TopBar/ViewButton
@onready var _clock_button: Button = $TopBar/ClockButton
@onready var _status: Label = $Status
@onready var _bite_alert: Label = $BiteAlert
@onready var _power_meter: Control = $PowerMeter
@onready var _power_bar: ProgressBar = $PowerMeter/PowerBar
@onready var _reel_panel: Control = $ReelPanel
@onready var _tension_bar: ProgressBar = $ReelPanel/TensionBar
@onready var _reel_bar: ProgressBar = $ReelPanel/ReelBar
@onready var _reel_label: Label = $ReelPanel/ReelLabel
@onready var _tension_gauge: TensionGauge = $ReelPanel/TensionGauge
@onready var _cast_ruler: CastRuler = $PowerMeter/CastRuler
@onready var _catch_banner: Control = $CatchBanner
@onready var _catch_title: Label = $CatchBanner/Title
@onready var _catch_detail: Label = $CatchBanner/Detail
@onready var _result_class: Label = $ResultPanel/VBox/Body/Left/PreviewFrame/SizeClass
@onready var _action_button: Button = $ActionButton
@onready var _aim_controls: Control = $AimControls
@onready var _aim_left: Button = $AimControls/AimLeft
@onready var _aim_right: Button = $AimControls/AimRight
@onready var _reel_out_button: Button = $ReelOutButton
@onready var _flash: ColorRect = $Flash
@onready var _hint: Label = $Hint
@onready var _result: PanelContainer = $ResultPanel
@onready var _result_header: Label = $ResultPanel/VBox/Header
@onready var _result_preview: Control = $ResultPanel/VBox/Body/Left/PreviewFrame
@onready var _result_body: BoxContainer = $ResultPanel/VBox/Body
@onready var _result_top: TopCatchesPanel = $ResultPanel/VBox/Body/Left/TopCatches
@onready var _result_bait: Label = $ResultPanel/VBox/Body/Info/Stats/BaitCard/VBox/Bait
@onready var _result_style: StyleBoxFlat = _result.get_theme_stylebox("panel").duplicate()
@onready var _result_style_default: StyleBoxFlat = _result_style.duplicate()
@onready var _result_name: Label = $ResultPanel/VBox/Body/Info/FishName
@onready var _result_local: Label = $ResultPanel/VBox/Body/Info/LocalName
@onready var _result_stats: Control = $ResultPanel/VBox/Body/Info/Stats
@onready var _result_rarity: Label = $ResultPanel/VBox/Body/Info/Stats/RarityCard/VBox/Rarity
@onready var _result_size: Label = $ResultPanel/VBox/Body/Info/Stats/LengthCard/VBox/Size
@onready var _result_weight: Label = $ResultPanel/VBox/Body/Info/Stats/WeightCard/VBox/Weight
@onready var _result_scale: SizeScaleBar = $ResultPanel/VBox/Body/Info/SizeScale
@onready var _result_achievement: Label = $ResultPanel/VBox/Body/Info/Achievement
@onready var _result_description: Label = $ResultPanel/VBox/Body/Info/Description
@onready var _continue_button: Button = $ResultPanel/VBox/ContinueButton
@onready var _continue_hint: Label = $ResultPanel/VBox/ContinueHint
@onready var _catch_stage: CatchStage = $ResultPanel/VBox/Body/Left/PreviewFrame/Preview/SubViewport/Stage
@onready var _model_holder: Node3D = $ResultPanel/VBox/Body/Left/PreviewFrame/Preview/SubViewport/Stage/ModelHolder
## 1.0.1: edge gauges (distance, line, depth, tension), built in code.
var gauges: FishingGauges
## 0.8: the bait menu (built in code, see BaitSelector).
var bait_selector: BaitSelector
## 0.9: the Rod & Hook menu (built in code, see EquipmentSelector).
var gear_selector: EquipmentSelector
## 1.0: the location menu (built in code, see LocationSelector). Null
## without a FishingSite.
var location_selector: LocationSelector
## 1.0: where the catch was made, under the tackle on the results screen.
var _result_place: Label
## 0.9: rod and hook of the catch, under the bait on the results screen.
var _result_gear: Label
# 0.9: the aim buttons' and hint's normal layout (they move up in the fight).
var _aim_rect_normal: Array = []
var _hint_rect_normal: Array = []
@onready var _tension_fill: StyleBoxFlat = _tension_bar.get_theme_stylebox("fill").duplicate()


func _ready() -> void:
	_pad_mode = GamepadUI.connected()
	_tension_bar.add_theme_stylebox_override("fill", _tension_fill)
	_result.add_theme_stylebox_override("panel", _result_style)
	_touch_area.gui_input.connect(_on_touch_area_input)
	_action_button.button_down.connect(_on_action_down)
	_action_button.button_up.connect(_on_action_up)
	_aim_left.button_down.connect(_set_aim_held.bind("button_left", true))
	_aim_left.button_up.connect(_set_aim_held.bind("button_left", false))
	_aim_right.button_down.connect(_set_aim_held.bind("button_right", true))
	_aim_right.button_up.connect(_set_aim_held.bind("button_right", false))
	_reel_out_button.button_down.connect(_set_out_held.bind("button", true))
	_reel_out_button.button_up.connect(_set_out_held.bind("button", false))
	_flash.color.a = 0.0
	_home_button.pressed.connect(go_home)
	_continue_button.pressed.connect(_on_continue)
	_view_button.pressed.connect(_on_view_pressed)
	_view_button.visible = camera_director != null
	if camera_director != null:
		camera_director.shot_changed.connect(func(_s: int) -> void: _update_view_button())
	_clock_button.visible = clock != null
	_clock_button.pressed.connect(_on_clock_pressed)
	if clock != null:
		clock.period_changed.connect(_on_period_changed)
		_update_clock()
	_update_view_button()
	_result.hide()
	_bite_alert.hide()
	if controller == null:
		push_warning("FishingUI: no FishingController assigned.")
		return
	controller.state_changed.connect(_on_state_changed)
	controller.charge_changed.connect(_on_charge_changed)
	controller.reel_updated.connect(_on_reel_updated)
	controller.fish_bit.connect(_on_fish_bit)
	controller.fish_caught.connect(_on_fish_caught)
	controller.fish_escaped.connect(_on_fish_escaped)
	controller.message.connect(_status.set_text)
	controller.cast_landed.connect(func(_d: float) -> void: _ruler_time = ruler_hold_time)
	_tension_gauge.controller = controller
	# 1.0.1 HUD: distance, LINE, DEPTH and the vertical TENSION meter at the
	# screen edges; the bottom gauge keeps only its advice words.
	gauges = FishingGauges.new()
	add_child(gauges)
	move_child(gauges, _reel_panel.get_index() + 1)
	gauges.setup(controller)
	_tension_gauge.compact = true
	_tension_gauge.custom_minimum_size = Vector2(520, 54)
	(_reel_panel as VBoxContainer).alignment = BoxContainer.ALIGNMENT_END
	_cast_ruler.setup(controller)
	bait_selector = BaitSelector.new()
	bait_selector.name = "BaitSelector"
	add_child(bait_selector)
	bait_selector.setup(controller, _top_bar)
	gear_selector = EquipmentSelector.new()
	gear_selector.name = "EquipmentSelector"
	add_child(gear_selector)
	gear_selector.setup(controller, _top_bar)
	if controller.site != null:
		var loc_title := _top_bar.get_node_or_null("Title") as Label
		location_selector = LocationSelector.new()
		location_selector.name = "LocationSelector"
		add_child(location_selector)
		location_selector.setup(controller.site, controller, _top_bar, loc_title)
		var loc := controller.site.get_location()
		if loc != null and loc.period_messages.size() >= 4:
			period_messages = loc.period_messages
	# One menu at a time.
	gear_selector.opened_changed.connect(func(o: bool) -> void:
		if o:
			bait_selector.set_open(false)
			if location_selector != null: location_selector.set_open(false))
	bait_selector.opened_changed.connect(func(o: bool) -> void:
		if o:
			gear_selector.set_open(false)
			if location_selector != null: location_selector.set_open(false))
	if location_selector != null:
		location_selector.opened_changed.connect(func(o: bool) -> void:
			if o:
				bait_selector.set_open(false)
				gear_selector.set_open(false))
	controller.equipment_changed.connect(func(_r: RodData, _h: HookData) -> void: _update_hint(controller.state))
	controller.bait_changed.connect(func(_b: BaitData) -> void: _update_hint(controller.state))
	_build_result_gear()
	_aim_rect_normal = [_aim_controls.offset_top, _aim_controls.offset_bottom, _aim_left.custom_minimum_size]
	_hint_rect_normal = [_hint.offset_top, _hint.offset_bottom]
	# The bait button made the top bar wider: the lake title gives way.
	var title := _top_bar.get_node_or_null("Title") as Label
	if title != null:
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_on_state_changed(controller.state)


func _unhandled_input(event: InputEvent) -> void:
	if controller == null or event.is_echo():
		return
	if (bait_selector != null and bait_selector.is_open()) or (gear_selector != null and gear_selector.is_open()) \
			or (location_selector != null and location_selector.is_open()):
		return  # a menu has the input
	# Controller shortcuts for the top-bar buttons (only when the button is shown).
	var pad_button: int = GamepadUI.pressed_button(event)
	if pad_button in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_START]:
		if pad_button == JOY_BUTTON_LEFT_SHOULDER and _view_button.is_visible_in_tree():
			_on_view_pressed()
		elif pad_button == JOY_BUTTON_RIGHT_SHOULDER and _clock_button.is_visible_in_tree():
			_on_clock_pressed()
		elif pad_button == JOY_BUTTON_START and _home_button.is_visible_in_tree():
			go_home()
		get_viewport().set_input_as_handled()
		return
	if _result.visible and event.is_action_pressed("fishing_action"):
		# Space on the results screen = Continue.
		if _result_time >= result_key_delay:
			_on_continue()
		get_viewport().set_input_as_handled()
		return
	if event.is_action("fishing_action"):
		if event.is_pressed():
			controller.press_action()
		else:
			controller.release_action()
	elif event.is_action("fishing_aim_left"):
		_set_aim_held("key_left", event.is_pressed())
	elif event.is_action("fishing_aim_right"):
		_set_aim_held("key_right", event.is_pressed())
	elif event.is_action("fishing_reel_out"):
		_set_out_held("key", event.is_pressed())
	else:
		return
	get_viewport().set_input_as_handled()


func _set_aim_held(source: String, held: bool) -> void:
	_aim_held[source] = held
	if controller == null:
		return
	var left: bool = _aim_held["key_left"] or _aim_held["button_left"]
	var right: bool = _aim_held["key_right"] or _aim_held["button_right"]
	controller.set_aim_input(clampf((1.0 if right else 0.0) - (1.0 if left else 0.0) + _pad_aim, -1.0, 1.0))


func _set_out_held(source: String, held: bool) -> void:
	_out_held[source] = held
	if controller == null:
		return
	if _out_held["key"] or _out_held["mouse"] or _out_held["button"] or _out_held["pad"]:
		controller.press_reel_out()
	else:
		controller.release_reel_out()


func _process(delta: float) -> void:
	if _bite_alert.visible:
		_alert_time += delta
		_bite_alert.scale = Vector2.ONE * (1.0 + 0.08 * sin(_alert_time * 14.0))
	if _result.visible:
		_result_time += delta
	if clock != null:
		_update_clock()
	if controller != null:
		_poll_gamepad()
		var state := controller.state
		if state == FishingController.State.WAITING:
			_ruler_time = maxf(0.0, _ruler_time - delta)
		_power_meter.visible = state == FishingController.State.CHARGING or state == FishingController.State.CASTING \
				or (state == FishingController.State.WAITING and _ruler_time > 0.0)
		_power_meter.modulate.a = clampf(_ruler_time / 0.6, 0.0, 1.0) if state == FishingController.State.WAITING else 1.0
		_aim_controls.visible = state in [FishingController.State.IDLE, FishingController.State.CHARGING, FishingController.State.REELING]
		_reel_out_button.visible = state == FishingController.State.REELING
		if _pad_mode:
			_aim_controls.visible = false
			_reel_out_button.visible = false
		_action_button.visible = state != FishingController.State.RESULT and not _pad_mode
		if state == FishingController.State.CHARGING:
			_action_button.text = "RELEASE\nNOW!" if controller.charge_falling else BUTTON_TEXT[state]


## Controller connect / disconnect, left stick aim and the triggers.
func _poll_gamepad() -> void:
	var pads: Array[int] = Input.get_connected_joypads()
	var pad_mode: bool = GamepadUI.connected()
	if pad_mode != _pad_mode:
		_pad_mode = pad_mode
		if pad_mode:
			# The on-screen buttons hide now; a hidden Button never sends
			# button_up, so drop their holds.
			_aim_held["button_left"] = false
			_aim_held["button_right"] = false
			_out_held["button"] = false
			if _action_button.button_pressed:
				controller.release_action()
		_set_aim_held("button_right", false)
		_set_out_held("button", false)
		_update_hint(controller.state)
	var menu_open: bool = (bait_selector != null and bait_selector.is_open()) \
			or (gear_selector != null and gear_selector.is_open()) \
			or (location_selector != null and location_selector.is_open())
	var x: float = 0.0
	var rt: bool = false
	var lt: bool = false
	if pad_mode and not menu_open:
		for device in pads:
			var ax: float = Input.get_joy_axis(device, JOY_AXIS_LEFT_X)
			if absf(ax) > absf(x):
				x = ax
			rt = rt or Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT) > 0.5
			lt = lt or Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT) > 0.5
	x = 0.0 if absf(x) < PAD_STICK_DEADZONE else signf(x) * (absf(x) - PAD_STICK_DEADZONE) / (1.0 - PAD_STICK_DEADZONE)
	if not is_equal_approx(x, _pad_aim):
		_pad_aim = x
		_set_aim_held("key_left", _aim_held["key_left"])  # re-applies the sum
	if lt != _out_held["pad"]:
		_set_out_held("pad", lt)
	if rt != _pad_rt:
		_pad_rt = rt
		if _result.visible:
			if rt and _result_time >= result_key_delay:
				_on_continue()
		elif rt:
			controller.press_action()
		else:
			controller.release_action()


func go_home() -> void:
	var path: String = home_scene
	if path.is_empty():
		path = ProjectSettings.get_setting("application/run/main_scene")
	var loader: Node = get_tree().root.get_node_or_null("SceneLoader")
	if loader != null and loader.go_to(path, "Heading home", "Back to the family"):
		return
	get_tree().change_scene_to_file.call_deferred(path)


# ----------------------------------------------------------------- input
func _on_touch_area_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null:
		return
	if button.button_index == MOUSE_BUTTON_RIGHT:
		_set_out_held("mouse", button.pressed)
		_touch_area.accept_event()
		return
	if button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		controller.screen_pressed()
	else:
		controller.screen_released()
	_touch_area.accept_event()


func _on_action_down() -> void:
	controller.press_action()


func _on_action_up() -> void:
	controller.release_action()


func _on_view_pressed() -> void:
	if camera_director != null:
		camera_director.toggle_view()
	_update_view_button()


func _update_view_button() -> void:
	if camera_director != null:
		_view_button.text = camera_director.get_view_label()


func _on_clock_pressed() -> void:
	if clock != null and allow_time_skip:
		clock.skip_to_next_period()
		_update_clock()


func _update_clock() -> void:
	_clock_button.text = "%s  %s" % [clock.get_time_text(), clock.get_period_name()]


func _on_period_changed(period: int) -> void:
	if period < period_messages.size() and controller != null \
			and controller.state in [FishingController.State.IDLE, FishingController.State.WAITING]:
		_status.text = period_messages[period]


func _on_continue() -> void:
	_result.hide()
	controller.continue_fishing()


# --------------------------------------------------------------- updates
func _on_state_changed(state: FishingController.State) -> void:
	# A held on-screen button that disappears never sends "released":
	# forget those holds so nothing stays stuck into the next round.
	if state not in [FishingController.State.IDLE, FishingController.State.CHARGING, FishingController.State.REELING]:
		if _aim_held["button_left"] or _aim_held["button_right"]:
			_aim_held["button_left"] = false
			_set_aim_held("button_right", false)
	if state != FishingController.State.REELING and _out_held["button"]:
		_set_out_held("button", false)
	_action_button.text = BUTTON_TEXT.get(state, "")
	_action_button.disabled = state == FishingController.State.CASTING \
			or state == FishingController.State.RESULT
	# The result panel has its own text and button; keep the playfield UI out of its way.
	_status.visible = state != FishingController.State.RESULT and state != FishingController.State.BITE
	_action_button.visible = state != FishingController.State.RESULT and not _pad_mode
	# The results screen covers the HUD; the top bar would poke out at its edges.
	_top_bar.visible = state != FishingController.State.RESULT
	_power_meter.visible = state in [FishingController.State.CHARGING, FishingController.State.CASTING]
	if state != FishingController.State.WAITING:
		_ruler_time = 0.0
	if state != FishingController.State.RESULT:
		_catch_banner.hide()
	_reel_panel.visible = state == FishingController.State.REELING
	if state != FishingController.State.BITE:
		_bite_alert.hide()
	_update_hint(state)
	_layout_for_fight(state == FishingController.State.REELING)
	if state != FishingController.State.RESULT:
		_result.hide()  # however the round was continued
	_catches_label.text = "Catches: %d" % controller.catches.size()


func _update_hint(state: FishingController.State) -> void:
	_hint.text = (PAD_HINT_TEXT if _pad_mode else HINT_TEXT).get(state, "")
	var bait: BaitData = controller.get_current_bait()
	if bait != null and not bait.technique_hint.is_empty():
		if state == FishingController.State.WAITING:
			_hint.text = "%s: %s\n%s" % [bait.display_name, bait.technique_hint, _hint.text]
		elif state == FishingController.State.IDLE:
			_hint.text += "\nBait: %s (%s to change)." % [bait.display_name, "X" if _pad_mode else "Bait button or B"]
	if state == FishingController.State.IDLE:
		_hint.text += "\nGear: %s + %s (%s)." % [controller.get_current_rod().display_name, controller.get_current_hook().display_name, "Y" if _pad_mode else "G"]
		if _pad_mode:
			_hint.text += " Location: View button."


## In the fight the < > buttons steer the rod: they sit (smaller) above
## REEL OUT, and the hint moves up out of their way.
func _layout_for_fight(fighting: bool) -> void:
	if _aim_rect_normal.is_empty():
		return
	var button_size: Vector2 = _aim_rect_normal[2]
	if fighting:
		button_size.y = 72.0
		_aim_controls.offset_top = -240.0
		_aim_controls.offset_bottom = -164.0
		_hint.offset_top = -350.0
		_hint.offset_bottom = -250.0
	else:
		_aim_controls.offset_top = _aim_rect_normal[0]
		_aim_controls.offset_bottom = _aim_rect_normal[1]
		_hint.offset_top = _hint_rect_normal[0]
		_hint.offset_bottom = _hint_rect_normal[1]
	_aim_left.custom_minimum_size = button_size
	_aim_right.custom_minimum_size = button_size


## Adds the rod / hook line under the bait on the results screen.
func _build_result_gear() -> void:
	var caption := _result_bait.get_parent().get_node_or_null("Caption") as Label
	if caption != null:
		caption.text = "BAIT & TACKLE"
	_result_gear = Label.new()
	_result_gear.name = "Gear"
	_result_gear.add_theme_font_size_override("font_size", 14)
	_result_gear.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	_result_gear.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_result_bait.get_parent().add_child(_result_gear)
	_result_place = Label.new()
	_result_place.name = "Place"
	_result_place.add_theme_font_size_override("font_size", 13)
	_result_place.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0, 0.85))
	_result_place.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_result_bait.get_parent().add_child(_result_place)


## 1.0: "Forest River - Deep Pool" for a catch record (legacy records:
## Jambidan Lake, no spot).
static func place_text(record: Dictionary) -> String:
	var id := String(record.get("location_id", ""))
	if id.is_empty():
		id = CatchRecords.LEGACY_LOCATION_ID
	var catalog := LocationCatalog.load_default()
	var loc: FishingLocation = catalog.find(StringName(id)) if catalog != null else null
	var text: String = loc.display_name if loc != null else id.capitalize()
	var spot := String(record.get("hotspot_id", ""))
	if not spot.is_empty():
		var h: FishingHotspot = loc.get_hotspot(StringName(spot)) if loc != null else null
		text += "  -  %s" % (h.display_name if h != null else spot.capitalize())
	return text


## For the results screen and tests: "Basic Rod / Medium Hook" for a catch
## record (legacy records without rod / hook use the neutral gear).
static func gear_text(record: Dictionary) -> String:
	var rod: RodData = RodData.find(String(record.get("rod_id", "")))
	if rod == null:
		rod = RodData.find(RodData.LEGACY_ID)
	var hook: HookData = HookData.find(String(record.get("hook_id", "")))
	if hook == null:
		hook = HookData.find(HookData.LEGACY_ID)
	return "%s / %s" % [rod.display_name if rod != null else "-", hook.display_name if hook != null else "-"]


func _on_charge_changed(power: float) -> void:
	_power_bar.value = power


func _on_reel_updated(progress: float, tension: float) -> void:
	_reel_bar.value = progress
	_reel_label.text = "Reeled in - %.1f m of line out" % controller.get_line_out()
	_tension_bar.value = tension
	_tension_fill.bg_color = Color(0.35, 0.8, 0.4).lerp(Color(0.95, 0.25, 0.2), smoothstep(0.45, 0.85, tension))


func _on_fish_bit(_fish: FishData) -> void:
	_alert_time = 0.0
	_bite_alert.show()


func _on_fish_caught(fish: FishData, size_cm: float) -> void:
	var cls_now: int = fish.get_size_class(size_cm)
	_result_header.text = CATCH_HEADERS[cls_now]
	_result_header.add_theme_color_override("font_color", Color(1, 0.84, 0.55).lerp(FishData.size_class_color(cls_now), 0.35 if cls_now >= FishData.SizeClass.HUGE else 0.0))
	_result_name.text = fish.display_name
	_result_local.text = fish.local_name
	_result_rarity.text = FishData.rarity_name(fish.rarity)
	_result_rarity.add_theme_color_override("font_color", FishData.rarity_color(fish.rarity))
	_result_size.text = "%.1f cm" % size_cm
	var size_class: int = fish.get_size_class(size_cm)
	_result_class.text = FishData.size_class_name(size_class).to_upper()
	_result_class.add_theme_color_override("font_color", FishData.size_class_color(size_class))
	var girth: float = 1.0
	var weight: float = fish.get_weight_g(size_cm)
	if not controller.catches.is_empty() and controller.catches.back().get("fish") == fish:
		girth = controller.catches.back().get("girth", 1.0)
		weight = controller.catches.back().get("weight_g", weight)
	_result_weight.text = FishData.format_weight(weight)
	_result_scale.set_fish(fish, size_cm)
	var record: Dictionary = controller.catches.back() if not controller.catches.is_empty() else {}
	# The bait this fish took (from the catch itself; never made up).
	var bait: BaitData = BaitData.find(String(record.get("bait_id", "")))
	_result_bait.text = bait.display_name if bait != null else "-"
	_result_bait.tooltip_text = bait.local_name if bait != null else ""
	_result_gear.text = gear_text(record)
	_result_place.text = place_text(record)
	_apply_class_colors(size_class)
	_result_top.show_records(CatchRecords.get_top(), int(record.get("record_place", 0)))
	var achievements := get_catch_achievements(fish, size_cm)
	_result_achievement.text = "\n".join(achievements)
	_result_achievement.visible = not achievements.is_empty()
	_result_description.text = fish.description
	_result_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for node in [_result_preview, _result_name, _result_local, _result_stats, _result_scale, _result_class, _result_top]:
		(node as Control).show()
	_show_model(fish, size_cm, girth)
	_continue_button.text = "Continue Fishing"
	_catches_label.text = "Catches: %d" % controller.catches.size()
	if camera_director != null and camera_director.is_catch_pending():
		# Let the catch shot play first; the panel opens when it ends.
		_catch_title.text = "GOT IT!" if size_class < FishData.SizeClass.HUGE else "WHAT A %s!" % FishData.size_class_name(size_class).to_upper()
		_catch_detail.text = "%s  -  %s  -  %.1f cm" % [fish.display_name, FishData.size_class_name(size_class).to_upper(), size_cm]
		_catch_detail.add_theme_color_override("font_color", FishData.size_class_color(size_class))
		_catch_banner.show()
		camera_director.catch_sequence_finished.connect(_show_result, CONNECT_ONE_SHOT)
		get_tree().create_timer(camera_director.catch_time + 3.0).timeout.connect(_show_result)
	else:
		_show_result()


func _on_fish_escaped(_fish: FishData, reason: String) -> void:
	var snapped: bool = reason.begins_with("Snap")
	_result_header.text = "LINE SNAPPED!" if snapped else "The fish got away!"
	_result_header.add_theme_color_override("font_color", Color(1.0, 0.4, 0.3) if snapped else Color(1, 0.84, 0.55))
	if snapped:
		flash(Color(1.0, 0.15, 0.1, 0.45))
	_result_description.text = reason
	_result_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for node in [_result_preview, _result_name, _result_local, _result_stats, _result_scale, _result_class, _result_achievement, _result_top]:
		(node as Control).hide()
	_apply_class_colors(-1)
	_continue_button.text = "Try Again"
	_show_result()


## A short full-screen colour flash (line snapped, big catch...).
func flash(color: Color) -> void:
	_flash.color = color
	var tween := _flash.create_tween()
	tween.tween_property(_flash, "color:a", 0.0, 0.6).set_trans(Tween.TRANS_SINE)


## Shows the results panel, sized to fit what it currently contains.
func _show_result() -> void:
	if controller.state != FishingController.State.RESULT or _result.visible:
		return
	_catch_banner.hide()
	_result_time = 0.0
	_continue_hint.text = "Tap %s or press SPACE" % _continue_button.text.to_upper()
	_result.show()
	_fit_result.call_deferred()


func _fit_result() -> void:
	# Tall screens (phones held upright): stack the preview over the details.
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var stack: bool = vp.x < vp.y * result_stack_below_aspect
	if _result_body.vertical != stack:
		_result_body.vertical = stack
	_result.reset_size()
	_result.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)


## Panel and backdrop in the size class colour (-1: neutral, e.g. escapes).
func _apply_class_colors(size_class: int) -> void:
	if size_class < 0:
		_result_style.bg_color = _result_style_default.bg_color
		_result_style.border_color = _result_style_default.border_color
		return
	var bg: Color = get_result_background(size_class)
	_result_style.bg_color = Color(bg, 0.97)
	_result_style.border_color = FishData.size_class_color(size_class).lerp(Color(1.0, 0.8, 0.4), 0.35)
	_catch_stage.set_backdrop_colors(bg.darkened(0.25), FishData.size_class_color(size_class))


## The results background for a size class (see result_backgrounds).
func get_result_background(size_class: int) -> Color:
	var i: int = clampi(size_class, 0, 5)
	return result_backgrounds[i] if i < result_backgrounds.size() else FishData.size_class_background(i)


## For tests: the results panel background colour now.
func get_result_panel_color() -> Color:
	return _result_style.bg_color


## The caught fish at its real size on the measuring board (CatchStage).
func _show_model(fish: FishData, size_cm: float, girth: float = 1.0) -> void:
	_catch_stage.present(fish, size_cm, girth)


## Highlights for this catch (shown in gold): first of its kind, a new
## personal best, a MONSTER, a legendary fish. Call after the catch is recorded.
func get_catch_achievements(fish: FishData, size_cm: float) -> PackedStringArray:
	var out := PackedStringArray()
	var best: float = -1.0
	var earlier: int = controller.catches.size() - 1  # the last entry is this catch
	for i in earlier:
		var c: Dictionary = controller.catches[i]
		if c.get("fish") == fish:
			best = maxf(best, c.get("size_cm", 0.0))
	if fish.rarity == FishData.Rarity.LEGENDARY:
		out.append("LEGENDARY FISH!")
	if fish.get_size_class(size_cm) == FishData.SizeClass.MONSTER:
		out.append("MONSTER CATCH!")
	# The all-time TOP 3 (CatchRecords), only once there is something to beat.
	var place: int = 0
	if not controller.catches.is_empty() and controller.catches.back().get("fish") == fish:
		place = int(controller.catches.back().get("record_place", 0))
	if place == 1 and CatchRecords.get_total_catches() > 1:
		out.append("NEW RECORD - BIGGEST CATCH EVER!")
	elif place > 1:
		out.append("NEW TOP 3 CATCH - #%d!" % place)
	if best < 0.0:
		out.append("FIRST %s!" % fish.display_name.to_upper())
	elif size_cm > best:
		out.append("NEW PERSONAL BEST! (was %.1f cm)" % best)
	return out


## For tests: the fish model currently shown in the results preview.
func get_preview_model() -> Node3D:
	for child in _model_holder.get_children():
		if not child.is_queued_for_deletion():
			return child as Node3D
	return null
