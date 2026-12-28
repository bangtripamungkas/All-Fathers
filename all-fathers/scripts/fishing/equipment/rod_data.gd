class_name RodData
extends EquipmentData
## A fishing rod (0.9). Chosen before a cast in the Rod & Hook menu
## (EquipmentSelector); the FishingController keeps the rod of a cast for the
## whole fight and stores its id with the catch.
##
## Every stat is normalized so that the default values are NEUTRAL: a rod
## with all defaults (the Basic Rod) fights exactly like Prototype 0.8.
## How much each stat moves the fight is tuned in FishingConfig, group
## "Equipment (0.9)", not here.
##
##   rod_strength        0..1   (0.5 = neutral)
##   rod_flexibility     0..1   (0.5 = neutral)
##   control_efficiency  0..1   (0.5 = neutral)
##   max_line_load_modifier 0.8..1.25 (1 = neutral)

## How much load the rod takes off the line, and its lifting power.
## Higher: a pulling or resisting fish raises the tension less (more so for
## strong fish) and you gain line faster against heavy fish.
@export_range(0.0, 1.0, 0.01) var rod_strength: float = 0.5
## How much the blank bends. Higher: sudden jolts (surges, the shock of a
## run while reeling, a leaping fish) add less tension, a pulling fish loads
## the line more gradually, and a hooked fish shakes the hook less, but the
## soft rod also tires the fish more slowly (longer fights).
@export_range(0.0, 1.0, 0.01) var rod_flexibility: float = 0.5
## How well the rod steers a fish sideways (A / D or < > during the fight,
## against the direction the fish swims). Higher: steering turns runs short
## sooner, pulls the fish back in line faster, tires it more and costs less
## tension.
@export_range(0.0, 1.0, 0.01) var control_efficiency: float = 0.5
## Scales the safe load of the line: the tension at which it starts to
## overload (FishingConfig.break_threshold, capped at 0.995) and how long it
## holds while overloaded (break_time). The existing break rules still apply.
@export_range(0.8, 1.25, 0.01) var max_line_load_modifier: float = 1.0

@export_group("Menu")
## One line for the Rod & Hook menu: what the rod is good (and bad) at.
@export var summary: String = ""
## Colour of the drawn menu icon when `icon` is empty.
@export var icon_color: Color = Color(0.55, 0.4, 0.25)


## Where rod resources live: data/equipment/rod_<id>.tres.
const ROD_PATH := "res://data/equipment/rod_%s.tres"
## Rod assumed for catch records saved before 0.9 (they had no rod field):
## the Basic Rod is the neutral rod, i.e. the one those fish were fought with.
const LEGACY_ID := "basic"


## The rod with this id (as stored in a catch record), or null.
static func find(rod_id: String) -> RodData:
	if rod_id.is_empty():
		return null
	var path := ROD_PATH % rod_id
	return load(path) as RodData if ResourceLoader.exists(path) else null
