class_name SpecialEncounter
extends Resource
## A rare non-fish event at the fishing spot, tied to the time of day
## (for example an aquatic snake at night - planned, NOT implemented yet).
##
## How it plugs in: add a SpecialEncounter resource to
## FishPopulation.special_encounters. Whenever the GameClock enters one of
## `periods` (and then every `check_interval` seconds during it), the
## population rolls `chance`; on success it instances `scene` at a random
## swim spot and emits FishPopulation.special_encounter_started. The
## scene's own script does the rest. No encounters ship yet.

@export var id: StringName = &""
@export var display_name: String = ""
## GameClock.Period values during which it can happen (0 morning, 1 afternoon, 2 evening, 3 night).
@export var periods: PackedInt32Array = PackedInt32Array([3])
## Chance per check (0..1).
@export_range(0.0, 1.0) var chance: float = 0.1
## Seconds between checks while in one of the periods.
@export var check_interval: float = 60.0
## At most this many at once.
@export var max_active: int = 1
## The encounter itself (a Node3D scene with its own behaviour).
@export var scene: PackedScene


func is_active_in(period: int) -> bool:
	return period in periods
