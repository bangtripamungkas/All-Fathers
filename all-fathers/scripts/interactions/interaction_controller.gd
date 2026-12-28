class_name InteractionController
extends Area3D
## Lives on the father. Finds the nearest Interactable within reach and
## starts or stops interactions when the player presses E (or Esc to stop).
##
## It knows nothing about the UI: the UI listens to the signals below.

## The nearest usable object changed (null = nothing in reach).
signal focus_changed(interactable: Interactable)
## An interaction that holds the father began (sitting, fridge, ...).
signal interaction_started(interactable: Interactable)
## That interaction ended.
signal interaction_stopped(interactable: Interactable)
## A simple on/off object was switched (e.g. the TV).
signal interaction_toggled(interactable: Interactable)

## The object the father would use if E is pressed now.
var focused: Interactable
## The interaction currently holding the father, if any.
var active: Interactable

@onready var father: CharacterBody3D = get_parent() as CharacterBody3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = Interactable.INTERACTION_LAYER
	monitoring = true
	monitorable = false


func _physics_process(_delta: float) -> void:
	if active == null:
		_set_focus(_find_nearest())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		if active != null:
			stop_active()
		elif focused != null:
			use(focused)
		else:
			return
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact_exit") and active != null:
		stop_active()
		get_viewport().set_input_as_handled()


func use(target: Interactable) -> void:
	if not target.can_interact(father):
		return
	if target.holds_player:
		active = target
		_set_focus(null)
		# Pause walking (and gravity) while busy; the father stays put.
		father.velocity = Vector3.ZERO
		father.set_physics_process(false)
		target.start(father)
		interaction_started.emit(target)
	else:
		if target.is_active:
			target.stop(father)
		else:
			target.start(father)
		interaction_toggled.emit(target)
		focus_changed.emit(target)  # the prompt text changed, e.g. "turn off"


func stop_active() -> void:
	if active == null:
		return
	var target: Interactable = active
	active = null
	target.stop(father)
	father.set_physics_process(true)
	interaction_stopped.emit(target)


func is_busy() -> bool:
	return active != null


func _find_nearest() -> Interactable:
	var best: Interactable = null
	var best_distance: float = INF
	for area in get_overlapping_areas():
		var candidate := area as Interactable
		if candidate == null or not candidate.can_interact(father):
			continue
		var distance: float = global_position.distance_squared_to(candidate.global_position)
		if distance < best_distance:
			best = candidate
			best_distance = distance
	return best


func _set_focus(target: Interactable) -> void:
	if target == focused:
		return
	focused = target
	focus_changed.emit(target)
