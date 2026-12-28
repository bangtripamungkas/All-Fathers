class_name SleepInteraction
extends ChoreInteraction
## The bed (1.1): Bapak lies down, and after a moment it is the next
## morning. Energy is restored and a new day starts (DailyGoals reset
## through GameClock.day_index). Optionally lies on `seat_point`.

## Hour of the morning Bapak wakes up.
@export var wake_hour: float = 6.0
## Where he lies (optional); he is put back at stand_point afterwards.
@export var seat_point: Node3D
@export var stand_point: Node3D


func _ready() -> void:
	super()
	game_minutes = 0.0


func _on_start(interactor: Node3D) -> void:
	super(interactor)
	if seat_point != null:
		interactor.global_position = seat_point.global_position
	# He is "in bed": hide his body while the night passes.
	var visual := interactor.get_node_or_null("Visual") as Node3D
	if visual != null:
		visual.visible = false


func _on_stop(interactor: Node3D) -> void:
	super(interactor)
	var visual := interactor.get_node_or_null("Visual") as Node3D
	if visual != null:
		visual.visible = true
	if stand_point != null:
		interactor.global_position = stand_point.global_position


func _finish() -> void:
	var clock := _find_clock()
	if clock != null:
		clock.sleep_until(wake_hour)
	super()
