class_name CatchRecords
extends RefCounted
## The player's biggest catches, kept between game sessions (a small JSON
## file in user://). Only catch metadata is stored, never scenes:
##   species_id, size_cm, weight_g, size_class, rarity, bait_id,
##   rod_id, hook_id (0.9), location_id, hotspot_id (1.0), timestamp (unix
##   seconds), game_minutes (GameClock time of day).
## Version 1 files (before 0.9) have no rod_id / hook_id: they load with the
## Basic Rod and Medium Hook, the neutral gear those fish were caught with
## (and the earthworm if a record has no bait_id at all).
## Version 1 and 2 files (before 1.0) have no location: every fish then came
## from Jambidan Lake, so they load with location_id "jambidan_lake" and no
## hotspot ("").
## Version 1-3 files (before 1.0.1) have no species_name: it is filled in
## from the species data (res://data/fish/<species_id>.tres).
## Ranking (see `ranking`): by weight, then length - or length, then weight.
## Extensible: more lists (per species, collection...) can be added to the
## same file under new keys; "version" allows migrating old files.

enum Rank { WEIGHT_THEN_LENGTH, LENGTH_THEN_WEIGHT }

const VERSION := 4
const INT_FIELDS: Array[String] = ["size_class", "rarity", "timestamp"]
## Before 0.8 the earthworm was the only bait.
const LEGACY_BAIT_ID := "earthworm"
## Before 1.0 Jambidan Lake was the only place to fish.
const LEGACY_LOCATION_ID := "jambidan_lake"

## Where the records live. Tests point this at a separate file.
static var save_path: String = "user://catch_records.json"
## How many records are kept.
static var top_count: int = 3
static var ranking: Rank = Rank.WEIGHT_THEN_LENGTH

static var _top: Array = []
static var _total: int = 0
static var _loaded_path: String = ""


## The top records, best first (copies).
static func get_top() -> Array:
	_ensure_loaded()
	return _top.duplicate(true)


## Every fish ever landed (all sessions).
static func get_total_catches() -> int:
	_ensure_loaded()
	return _total


static func make_entry(fish: FishData, size_cm: float, weight_g: float, bait_id: StringName, game_minutes: float = -1.0,
		rod_id: StringName = &"", hook_id: StringName = &"", location_id: StringName = &"",
		hotspot_id: StringName = &"") -> Dictionary:
	return {
		"species_id": String(fish.id),
		"species_name": fish.display_name,
		"size_cm": snappedf(size_cm, 0.1),
		"weight_g": roundf(weight_g),
		"size_class": int(fish.get_size_class(size_cm)),
		"rarity": int(fish.rarity),
		"bait_id": String(bait_id),
		"rod_id": String(rod_id) if not String(rod_id).is_empty() else RodData.LEGACY_ID,
		"hook_id": String(hook_id) if not String(hook_id).is_empty() else HookData.LEGACY_ID,
		"location_id": String(location_id) if not String(location_id).is_empty() else LEGACY_LOCATION_ID,
		"hotspot_id": String(hotspot_id),
		"timestamp": int(Time.get_unix_time_from_system()),
		"game_minutes": game_minutes,
	}


## Adds a catch. Returns its place in the top list (1 = new biggest) or 0 if
## it did not make it. Saves at once.
static func submit(entry: Dictionary) -> int:
	_ensure_loaded()
	_total += 1
	var place: int = 0
	for i in _top.size():
		if is_better(entry, _top[i]):
			place = i + 1
			break
	if place == 0 and _top.size() < top_count:
		place = _top.size() + 1
	if place > 0:
		_top.insert(place - 1, entry.duplicate(true))
		while _top.size() > top_count:
			_top.pop_back()
	save()
	return place


## True if catch a ranks above catch b.
static func is_better(a: Dictionary, b: Dictionary) -> bool:
	var wa: float = a.get("weight_g", 0.0)
	var wb: float = b.get("weight_g", 0.0)
	var la: float = a.get("size_cm", 0.0)
	var lb: float = b.get("size_cm", 0.0)
	if ranking == Rank.LENGTH_THEN_WEIGHT:
		return la > lb or (is_equal_approx(la, lb) and wa > wb)
	return wa > wb or (is_equal_approx(wa, wb) and la > lb)


static func save() -> void:
	var data := {"version": VERSION, "total_catches": _total, "top": _top}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		push_warning("CatchRecords: cannot write %s (%s)" % [save_path, error_string(FileAccess.get_open_error())])
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()


## Reads the file again (e.g. after save_path changed). Deliberately not
## called "reload": that is Script's own method, which recompiles this class
## and resets its static variables (the save path included).
static func load_records() -> void:
	_top = []
	_total = 0
	_loaded_path = save_path
	if not FileAccess.file_exists(save_path):
		return
	var text := FileAccess.get_file_as_string(save_path)
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("CatchRecords: %s is not valid, starting fresh" % save_path)
		return
	_total = int(data.get("total_catches", 0))
	for e in data.get("top", []):
		if typeof(e) == TYPE_DICTIONARY and e.has("species_id"):
			# JSON keeps every number as a float: whole-number fields back to int.
			for k in INT_FIELDS:
				if e.has(k):
					e[k] = int(e[k])
			_upgrade_entry(e)
			_top.append(e)
	_top.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return is_better(a, b))
	while _top.size() > top_count:
		_top.pop_back()


## Fills in fields that older files did not have (see the header).
static func _upgrade_entry(e: Dictionary) -> void:
	if String(e.get("bait_id", "")).is_empty():
		e["bait_id"] = LEGACY_BAIT_ID
	if String(e.get("rod_id", "")).is_empty():
		e["rod_id"] = RodData.LEGACY_ID
	if String(e.get("hook_id", "")).is_empty():
		e["hook_id"] = HookData.LEGACY_ID
	if String(e.get("location_id", "")).is_empty():
		e["location_id"] = LEGACY_LOCATION_ID
	if not e.has("hotspot_id") or e["hotspot_id"] == null:
		e["hotspot_id"] = ""
	# 1.0.1 (v4): the species' display name is stored with the catch.
	if String(e.get("species_name", "")).is_empty():
		var fish := find_species(String(e.get("species_id", "")))
		e["species_name"] = fish.display_name if fish != null else String(e.get("species_id", "")).capitalize()


## Forgets everything (tests).
static func clear() -> void:
	_top = []
	_total = 0
	_loaded_path = save_path
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))


## The FishData for a stored species id (data/fish/<id>.tres), or null.
static func find_species(species_id: String) -> FishData:
	var path := "res://data/fish/%s.tres" % species_id
	return load(path) as FishData if ResourceLoader.exists(path) else null


static func _ensure_loaded() -> void:
	if _loaded_path != save_path:
		load_records()
