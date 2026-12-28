class_name FatherPose
extends Node
## The pose API the interactions use (SeatInteraction, ChoreInteraction...).
## Since 1.2 it only forwards to the FatherAnimator, which blends the poses
## on Pak Bambang's skeleton.

@export var animator: FatherAnimator

var is_sitting: bool = false


## Sit down. `activity` is &"sit" (chairs, sofa) or &"eat" (dining table).
func sit(activity: StringName = &"sit") -> void:
	is_sitting = true
	play(activity)


func stand() -> void:
	is_sitting = false
	play(&"")


## Any activity pose: &"sit", &"eat", &"fish", &"use", or &"" to walk freely.
func play(activity: StringName) -> void:
	if animator == null:
		animator = get_parent().get_node_or_null("Animator") as FatherAnimator
	if animator != null:
		animator.set_activity(activity)
