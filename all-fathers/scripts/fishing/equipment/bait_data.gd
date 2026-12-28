class_name BaitData
extends EquipmentData
## A bait. 0.8: earthworm (default), bread and an artificial lure are all
## selectable before a cast (BaitSelector, FishingLoadout.available_baits).
##
## 0.7: each bait has an appeal profile (group "Appeal"): how many points it
## scores by itself and how the player's presentation (still, twitched,
## retrieved, paused) adds to or takes from that. See BaitAppeal.

enum BaitType { WORM, BREAD, INSECT, SMALL_FISH, ARTIFICIAL_LURE }
## How the bait is meant to be fished (0.8). Shown in the bait menu; the
## real behaviour comes from the appeal profile below.
enum FishingStyle { ACTIVE, PASSIVE, BOTH }

@export var bait_type: BaitType = BaitType.WORM
## Overall pull on fish (1 = normal). Multiplies base_appeal.
@export var attraction: float = 1.0
## Per-species multipliers, by FishData.id (missing = 1).
@export var species_attraction: Dictionary = {}

@export_group("Technique (0.8)")
@export var preferred_style: FishingStyle = FishingStyle.BOTH
## One line for the bait menu and the waiting hint.
@export var technique_hint: String = ""
## Colour of the drawn menu icon when `icon` is empty.
@export var icon_color: Color = Color(0.75, 0.45, 0.4)

@export_group("Appeal (0.7)")
## Appeal points of the bait itself (before presentation and the fish).
@export var base_appeal: float = 38.0
## Points while the bait rests still. They build up over still_settle_time
## (the bait sinks and settles) and fade after still_fade_time (a bait that
## has not moved for long stops looking alive) down to still_fade_floor.
@export var still_appeal: float = 8.0
@export var still_settle_time: float = 1.5
@export var still_fade_time: float = 25.0
@export_range(0.0, 1.0) var still_fade_floor: float = 0.3
## Points for recent twitches (short taps of REEL IN), at the sweet spot of
## about one twitch every few seconds...
@export var twitch_appeal: float = 16.0
## ...and how fast twitching more than that turns against you (per extra
## twitch of energy; 0 = overworking is never punished).
@export var twitch_overwork: float = 0.8
## Points for a continuous retrieve (holding REEL IN)...
@export var retrieve_appeal: float = 2.0
## ...which fade after this many seconds of non-stop movement (fish get
## suspicious of a bait that never stops). Only positive points fade.
@export var retrieve_fatigue_time: float = 4.0
## Points for a pause right after movement (the classic "twitch, stop" take).
@export var pause_bonus: float = 10.0
## The pause bonus counts from 0.3 s to this many seconds after stopping.
@export var pause_window: float = 2.5
## 0.8. Scales every NEGATIVE movement point (jerky twitches, overworking, a
## retrieve the bait dislikes): 1 = normal, 2 = falls apart when moved.
@export var movement_sensitivity: float = 1.0
## 0.8. Best retrieve speed, 0..1 of full speed (a held REEL IN starts slow
## and speeds up). Positive retrieve points drop to retrieve_speed_floor of
## themselves when the speed is retrieve_speed_tolerance or more off.
@export_range(0.0, 1.0) var retrieve_speed_ideal: float = 0.5
@export var retrieve_speed_tolerance: float = 0.5
@export_range(0.0, 1.0) var retrieve_speed_floor: float = 0.3
## 0.8. Points for a steady rhythm of movements (twitch-twitch-twitch at
## even gaps), x BaitPresentation.consistency.
@export var rhythm_appeal: float = 0.0
## 0.8. A bait left still too long goes "dead": after stale_start seconds
## still, up to stale_penalty points are lost over stale_time seconds
## (lures). 0 = never.
@export var stale_penalty: float = 0.0
## 0.8. A moving bait that flashes or wriggles is seen as clearly from
## farther: the distance penalty is divided by 1 + motion_visibility x
## liveliness (0 = distance counts fully even while moving).
@export var motion_visibility: float = 0.0
@export var stale_start: float = 3.0
@export var stale_time: float = 10.0


## How much this bait appeals to a species (1 = neutral).
func get_attraction(fish: FishData) -> float:
	if fish == null:
		return attraction
	return attraction * float(species_attraction.get(fish.id, 1.0))


static func style_name(value: FishingStyle) -> String:
	return ["Active", "Passive", "Active & passive"][value]


static func type_name(value: BaitType) -> String:
	return ["Worm", "Bread", "Insect", "Small fish", "Artificial lure"][value]


## Where bait resources live: data/equipment/bait_<id>.tres.
const BAIT_PATH := "res://data/equipment/bait_%s.tres"


## The bait with this id (as stored in a catch or a record), or null.
## Never invents a bait: an unknown id gives null.
static func find(bait_id: String) -> BaitData:
	if bait_id.is_empty():
		return null
	var path := BAIT_PATH % bait_id
	return load(path) as BaitData if ResourceLoader.exists(path) else null
