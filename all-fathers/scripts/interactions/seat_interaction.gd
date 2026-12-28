class_name SeatInteraction
extends Interactable
## Sit on something (sofa, chair). The father moves to SeatPoint, takes a
## sitting pose, and is placed at StandPoint when he stands up.

## Where the father sits. He faces this marker's forward (blue, +Z) axis.
@export var seat_point: Marker3D
## Where the father is placed when he stands up. Must be free floor space.
@export var stand_point: Marker3D
## The pose while seated: &"sit", or &"eat" at the dining table (1.2).
@export var pose_activity: StringName = &"sit"


func _ready() -> void:
	super()
	if seat_point == null:
		seat_point = get_node_or_null("SeatPoint") as Marker3D
	if stand_point == null:
		stand_point = get_node_or_null("StandPoint") as Marker3D


func can_interact(_interactor: Node3D) -> bool:
	return seat_point != null and stand_point != null


func _on_start(interactor: Node3D) -> void:
	interactor.global_position = seat_point.global_position
	_set_facing(interactor, seat_point.global_basis.z)
	var pose := interactor.get_node_or_null("Pose")
	if pose != null and pose.has_method("sit"):
		pose.call("sit", pose_activity)


func _on_stop(interactor: Node3D) -> void:
	var pose := interactor.get_node_or_null("Pose")
	if pose != null and pose.has_method("stand"):
		pose.call("stand")
	interactor.global_position = stand_point.global_position


func _set_facing(interactor: Node3D, forward: Vector3) -> void:
	var visual := interactor.get_node_or_null("Visual") as Node3D
	if visual != null:
		visual.global_rotation.y = atan2(forward.x, forward.z)
