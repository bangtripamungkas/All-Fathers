class_name DailyGoals
extends RefCounted
## Today's goals (1.1, "Tujuan Hari Ini" on the home HUD). An interaction
## with a goal_id completes its goal (Interactable.goal_id). Static, so
## progress survives scene changes; a new calendar day (GameClock.day_index)
## clears the ticks.

signal changed

## [id, Indonesian label] in HUD order.
const GOALS := [
	[&"breakfast", "Sarapan bersama keluarga"],
	[&"feed_aquarium", "Beri makan ikan di akuarium"],
	[&"check_pond", "Cek empang belakang"],
	[&"water_plants", "Siram tanaman di taman"],
	[&"school_run", "Antar anak ke sekolah"],
]

static var done := {}
static var _day: int = -1
static var events: DailyGoals = DailyGoals.new()


static func is_done(id: StringName) -> bool:
	_check_day()
	return done.has(id)


## Marks a goal as done. Returns true if it was not done yet.
static func complete(id: StringName) -> bool:
	_check_day()
	if id == &"" or done.has(id) or not has_goal(id):
		return false
	done[id] = true
	events.changed.emit()
	return true


static func has_goal(id: StringName) -> bool:
	for g in GOALS:
		if g[0] == id:
			return true
	return false


static func get_label(id: StringName) -> String:
	for g in GOALS:
		if g[0] == id:
			return g[1]
	return ""


static func count_done() -> int:
	_check_day()
	return done.size()


static func reset() -> void:
	done.clear()
	_day = GameClock.day_index
	events.changed.emit()


static func _check_day() -> void:
	if _day != GameClock.day_index:
		_day = GameClock.day_index
		done.clear()
