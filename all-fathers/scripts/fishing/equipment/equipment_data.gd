class_name EquipmentData
extends Resource
## Base for fishing equipment: BaitData (0.6.1), RodData and HookData (0.9).
## Each piece of equipment is a .tres file in data/equipment/
## (bait_<id>, rod_<id>, hook_<id>), found again by id with find().
##
## Selection goes through FishingLoadout: the bait menu and the Rod & Hook
## menu set loadout.bait / .rod / .hook (via FishingController.select_*);
## the FishingController copies them when it casts.

@export var id: StringName = &""
@export var display_name: String = ""
## Indonesian name, shown under the display name.
@export var local_name: String = ""
@export_multiline var description: String = ""
## Small picture for menus and the results screen (optional).
@export var icon: Texture2D
