class_name ChoreInteraction
extends Interactable
## A short household chore (1.1): feeding the aquarium fish, watering the
## garden, checking the pond, the school run... Bapak is busy for `duration`
## real seconds (Esc cancels without reward), then the chore finishes by
## itself: game time moves on by `game_minutes`, the goal and the needs are
## granted, and a "done" line is shown.

signal finished

## Real seconds the chore takes.
@export var duration: float = 2.5
## Game minutes that pass when it is done (e.g. 40 for the school run).
@export var game_minutes: float = 10.0
## Shown when the chore is done.
@export_multiline var done_message: String = ""
## Optional point to face (else the parent furniture).
@export var look_at_node: Node3D
## Pose while busy (1.2): &"use" (hands busy), or &"" to just stand.
@export var pose_activity: StringName = &"use"

var _interactor: Node3D
var _time_left: float = 0.0


func _ready() -> void:
	super()
	holds_player = true
	reward_on_start = false
	set_process(false)


func _on_start(interactor: Node3D) -> void:
	_interactor = interactor
	_time_left = duration
	var target: Node3D = look_at_node if look_at_node != null else get_parent() as Node3D
	if target != null:
		face_towards(interactor, target.global_position)
	_play_pose(interactor, pose_activity)
	set_process(true)


func _on_stop(interactor_node: Node3D) -> void:
	set_process(false)
	_play_pose(interactor_node, &"")


static func _play_pose(interactor: Node3D, activity: StringName) -> void:
	var pose := interactor.get_node_or_null("Pose") if interactor != null else null
	if pose != null and pose.has_method("play"):
		pose.call("play", activity)


func _process(delta: float) -> void:
	_time_left -= delta
	if _time_left > 0.0:
		return
	set_process(false)
	_finish()


func _finish() -> void:
	var clock := _find_clock()
	if clock != null and game_minutes > 0.0:
		clock.advance_minutes(game_minutes)
	grant_rewards()
	finished.emit()
	if not done_message.is_empty():
		var ui := get_tree().get_first_node_in_group(&"interaction_ui")
		if ui != null and ui.has_method("show_toast"):
			ui.call("show_toast", done_message)
	_release()


## Ends the interaction through the father's controller (walking resumes).
func _release() -> void:
	if _interactor == null:
		return
	for child in _interactor.get_children():
		if child is InteractionController:
			(child as InteractionController).stop_active()
			return
	stop(_interactor)


func _find_clock() -> GameClock:
	return get_tree().get_first_node_in_group(&"game_clock") as GameClock
