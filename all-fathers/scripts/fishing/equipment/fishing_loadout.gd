class_name FishingLoadout
extends Resource
## What the angler fishes with: bait (0.6.1), rod and hook (0.9). The
## FishingController copies all three when it casts (cast_bait / cast_rod /
## cast_hook), so the gear of a cast never changes mid-fight. An empty rod or
## hook = neutral stats (the 0.8 fight).
##
## No shop or inventory yet: every item in the available_* lists is always
## offered. Adding equipment = a new .tres in data/equipment/ plus an entry
## in the list here (data/equipment/default_loadout.tres).

@export var bait: BaitData
## 0.8: the baits the bait menu offers.
@export var available_baits: Array[BaitData] = []
## 0.9: the equipped rod and hook.
@export var rod: RodData
@export var hook: HookData
## 0.9: what the Rod & Hook menu offers.
@export var available_rods: Array[RodData] = []
@export var available_hooks: Array[HookData] = []
