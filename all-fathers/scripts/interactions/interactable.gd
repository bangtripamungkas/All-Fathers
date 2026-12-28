class_name Interactable
extends Area3D
## Base class for anything the father can interact with.
##
## How to use: add a node with this script (or one of its subclasses) as a
## child of a furniture piece, and give it a CollisionShape3D covering the
## floor area where the father must stand to use it. The father's
## InteractionController finds it automatically; no other wiring is needed.
##
## Subclasses customise behaviour by overriding _on_start() and _on_stop().

signal started(interactor: Node3D)
signal stopped(interactor: Node3D)

## Physics layer 4 ("interaction"), used only for finding interactables.
const INTERACTION_LAYER: int = 1 << 3

## Name shown on screen, e.g. "Sofa".
@export var display_name: String = "Object"
## What pressing E does when idle, e.g. "sit down" -> "Press E to sit down".
@export var start_prompt: String = "interact"
## What pressing E does while active, e.g. "stand up".
@export var stop_prompt: String = "stop"
## Text shown on screen while the interaction is active (or switched on).
@export_multiline var active_description: String = ""
## Text shown when a toggle object is switched off (e.g. TV off).
@export_multiline var inactive_description: String = ""
## true:  the father stays busy until he stops (sitting, using the fridge).
## false: E simply switches the object on/off and he can walk away (TV).
@export var holds_player: bool = true
## Optional UI panel shown while the interaction is active.
@export var panel_scene: PackedScene
@export_group("Home life (1.1)")
## A DailyGoals id this interaction completes, e.g. &"breakfast". Empty = none.
@export var goal_id: StringName = &""
## FatherNeeds changes, e.g. {"energy": 0.2, "mood": 0.1}.
@export var need_changes: Dictionary = {}
## true: goal and needs are granted when the interaction starts.
## Chores (ChoreInteraction) grant them when they finish instead.
@export var reward_on_start: bool = true

var is_active: bool = false


func _ready() -> void:
	collision_layer = INTERACTION_LAYER
	collision_mask = 0
	monitoring = false
	monitorable = true


func get_prompt() -> String:
	return stop_prompt if is_active else start_prompt


func get_description() -> String:
	return active_description if is_active else inactive_description


## Override to block an interaction under certain conditions.
func can_interact(_interactor: Node3D) -> bool:
	return true


func start(interactor: Node3D) -> void:
	if is_active:
		return
	is_active = true
	_on_start(interactor)
	started.emit(interactor)
	if reward_on_start:
		grant_rewards()


func stop(interactor: Node3D) -> void:
	if not is_active:
		return
	is_active = false
	_on_stop(interactor)
	stopped.emit(interactor)


## Completes goal_id and applies need_changes (1.1).
func grant_rewards() -> void:
	FatherNeeds.apply(need_changes)
	if goal_id != &"":
		DailyGoals.complete(goal_id)


## Override in subclasses: what happens when the interaction begins.
func _on_start(_interactor: Node3D) -> void:
	pass


## Override in subclasses: what happens when the interaction ends.
func _on_stop(_interactor: Node3D) -> void:
	pass


## Helper: turn the father's body to face a point in the world.
static func face_towards(interactor: Node3D, target: Vector3) -> void:
	var visual := interactor.get_node_or_null("Visual") as Node3D
	if visual == null:
		return
	var direction: Vector3 = target - interactor.global_position
	direction.y = 0.0
	if direction.length_squared() > 0.0001:
		visual.global_rotation.y = atan2(direction.x, direction.z)
