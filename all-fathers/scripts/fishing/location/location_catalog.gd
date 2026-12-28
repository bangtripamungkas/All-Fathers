class_name LocationCatalog
extends Resource
## Every fishing location in the game, in menu order (1.0), and the
## player's current choice. Add a location by creating its FishingLocation
## .tres and adding it to data/locations/location_catalog.tres.

const DEFAULT_PATH := "res://data/locations/location_catalog.tres"

@export var locations: Array[FishingLocation] = []
## Used when the player has not chosen a location yet.
@export var default_location_id: StringName = &"jambidan_lake"

## The location the player chose (kept between scenes, like the clock).
## Empty = the catalog's default.
static var selected_id: StringName = &""


static func load_default() -> LocationCatalog:
	return load(DEFAULT_PATH) as LocationCatalog if ResourceLoader.exists(DEFAULT_PATH) else null


func find(id: StringName) -> FishingLocation:
	for l in locations:
		if l != null and l.location_id == id:
			return l
	return null


## The chosen location, else the default one, else the first available.
func get_selected() -> FishingLocation:
	var l: FishingLocation = find(selected_id) if selected_id != &"" else null
	if l == null or not l.available:
		l = find(default_location_id)
	if l == null:
		for c in locations:
			if c != null and c.available:
				return c
	return l
