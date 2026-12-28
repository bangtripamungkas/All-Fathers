class_name FishingTripInteraction
extends Interactable
## The Fishing Gear on the terrace (1.0.1): pressing E opens the destination
## menu (panel_scene, FishingDestinationPanel) instead of leaving at once.
## Choosing a playable location starts the trip (FishingSite.start_trip, the
## same path the in-fishing location menu uses); E / Esc or Cancel closes
## the menu and Bapak stays home. Bait, rod and hook stay as last chosen
## (FishingSite.session_loadout).

## The locations to offer. Empty = data/locations/location_catalog.tres.
@export var catalog: LocationCatalog

var _interactor: Node3D


func _ready() -> void:
	super()
	holds_player = true
	if catalog == null:
		catalog = LocationCatalog.load_default()


func can_interact(_interactor_node: Node3D) -> bool:
	return catalog != null and not catalog.locations.is_empty()


func get_locations() -> Array[FishingLocation]:
	var out: Array[FishingLocation] = []
	if catalog != null:
		for l in catalog.locations:
			if l != null:
				out.append(l)
	return out


## Leaves for a location. False (and nothing happens) if it is not playable.
func go(location_id: StringName) -> bool:
	return FishingSite.start_trip(get_tree(), location_id, catalog)


## Closes the menu: Bapak puts the gear down and can walk again.
func cancel() -> void:
	if _interactor == null:
		return
	for child in _interactor.get_children():
		if child is InteractionController:
			(child as InteractionController).stop_active()
			return
	stop(_interactor)


func _on_start(interactor: Node3D) -> void:
	_interactor = interactor
	face_towards(interactor, get_parent().global_position)


func _on_stop(_interactor_node: Node3D) -> void:
	pass
