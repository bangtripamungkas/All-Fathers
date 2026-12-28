class_name FatherNeeds
extends RefCounted
## Bapak's needs (1.1), shown on the home HUD: energy, fullness ("Lapar"),
## hygiene and mood, each 0..1 (1 = fully satisfied). Static, so the values
## survive scene changes (going fishing and coming home).
##
## The GameClock calls decay() as game time passes; interactions restore
## needs through Interactable.need_changes (see apply()).

signal changed

const KEYS: Array[StringName] = [&"energy", &"hunger", &"hygiene", &"mood"]
## Loss per game hour for each need (energy lasts ~16 h, a meal ~8 h).
const DECAY_PER_HOUR := {&"energy": 0.06, &"hunger": 0.11, &"hygiene": 0.07, &"mood": 0.08}

static var values := {&"energy": 0.62, &"hunger": 0.7, &"hygiene": 0.9, &"mood": 0.66}
## One shared emitter, so UI can listen to a static class.
static var events: FatherNeeds = FatherNeeds.new()


static func get_value(key: StringName) -> float:
	return float(values.get(key, 0.0))


static func set_value(key: StringName, value: float) -> void:
	values[key] = clampf(value, 0.0, 1.0)
	events.changed.emit()


## Adds the given changes, e.g. {"energy": 0.3, "mood": 0.1}.
static func apply(changes: Dictionary) -> void:
	if changes.is_empty():
		return
	for k in changes:
		var key := StringName(k)
		if values.has(key):
			values[key] = clampf(float(values[key]) + float(changes[k]), 0.0, 1.0)
	events.changed.emit()


## Called by the GameClock with the game minutes that passed.
static func decay(game_minutes: float) -> void:
	if game_minutes <= 0.0:
		return
	for key in KEYS:
		values[key] = clampf(float(values[key]) - DECAY_PER_HOUR[key] * game_minutes / 60.0, 0.0, 1.0)
	events.changed.emit()


## One word for the HUD (Indonesian), from the lowest need.
static func get_mood_word() -> String:
	var lowest: StringName = &"mood"
	for key in KEYS:
		if get_value(key) < get_value(lowest):
			lowest = key
	var v: float = get_value(lowest)
	if v >= 0.55:
		return "Senang" if get_average() > 0.85 else "Santai"
	match lowest:
		&"energy":
			return "Lelah"
		&"hunger":
			return "Lapar"
		&"hygiene":
			return "Gerah"
	return "Bosan"


static func get_average() -> float:
	var total := 0.0
	for key in KEYS:
		total += get_value(key)
	return total / KEYS.size()
