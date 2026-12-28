class_name GameClock
extends Node
## In-game clock, independent of the real-world time. Time runs at
## `minutes_per_second` game minutes per real second and is split into four
## periods (morning, afternoon, evening, night). Other systems read
## get_period() or listen to period_changed (fish activity, lighting, and
## later special encounters such as night-only creatures).
##
## The time is remembered when the scene changes (e.g. going home and back).

signal period_changed(period: Period)
## Emitted once per in-game minute.
signal minute_passed(total_minutes: int)

enum Period { MORNING, AFTERNOON, EVENING, NIGHT }
const PERIOD_NAMES := ["Morning", "Afternoon", "Evening", "Night"]

## Time of day when the game starts, in hours (6.5 = 06:30).
@export_range(0.0, 24.0, 0.25) var start_hour: float = 6.5
## Game minutes that pass per real second (1 = a full day in 24 minutes).
@export var minutes_per_second: float = 1.0
@export var paused: bool = false
## Keep the time when leaving and coming back to a scene.
@export var remember_time: bool = true
@export_group("Periods (start hour)")
@export_range(0.0, 24.0, 0.25) var morning_start: float = 5.0
@export_range(0.0, 24.0, 0.25) var afternoon_start: float = 11.0
@export_range(0.0, 24.0, 0.25) var evening_start: float = 16.0
@export_range(0.0, 24.0, 0.25) var night_start: float = 19.0

## Minutes since midnight (0..1440).
var minutes: float = 0.0

static var _saved_minutes: float = -1.0
## Days passed since the start date (1.1). Static, so it survives scene
## changes like the time does. A new day starts when the clock passes midnight.
static var day_index: int = 0
## The calendar date of day 0 (Monday 14 December 2026).
const START_DATE := {"year": 2026, "month": 12, "day": 14}
const DAY_NAMES := ["Min", "Sen", "Sel", "Rab", "Kam", "Jum", "Sab"]
const MONTH_NAMES := ["Jan", "Feb", "Mar", "Apr", "Mei", "Jun", "Jul", "Agu", "Sep", "Okt", "Nov", "Des"]

var _period: Period = Period.MORNING
var _last_minute: int = -1


func _ready() -> void:
	add_to_group(&"game_clock")
	minutes = _saved_minutes if remember_time and _saved_minutes >= 0.0 else start_hour * 60.0
	_period = _period_at(get_hour())
	_last_minute = int(minutes)


func _exit_tree() -> void:
	if remember_time:
		_saved_minutes = minutes


func _process(delta: float) -> void:
	if paused:
		return
	advance_minutes(delta * minutes_per_second)


## Moves the clock forward (wraps around midnight).
func advance_minutes(amount: float) -> void:
	var raw: float = minutes + amount
	if raw >= 1440.0:
		day_index += int(raw / 1440.0)
	minutes = fposmod(raw, 1440.0)
	FatherNeeds.decay(amount)
	var m: int = int(minutes)
	if m != _last_minute:
		_last_minute = m
		minute_passed.emit(m)
	_check_period()


## Sets the time of day, in hours (e.g. 18.5 = 18:30).
func set_time(hours: float) -> void:
	minutes = fposmod(hours * 60.0, 1440.0)
	_last_minute = int(minutes)
	_check_period()


## Jumps to the start of the next period (for testing / a "wait" button).
func skip_to_next_period() -> void:
	var starts := [morning_start, afternoon_start, evening_start, night_start]
	set_time(starts[(int(_period) + 1) % 4])


## Sleeps until the next time the clock shows `hours` (counts the day
## change when that is tomorrow). Starts a new day for the daily goals.
func sleep_until(hours: float) -> void:
	if get_hour() >= hours:
		day_index += 1
	set_time(hours)


## "Sen, 14 Des 2026" (Indonesian short day and month names).
static func get_date_text() -> String:
	var start: int = Time.get_unix_time_from_datetime_dict({"year": START_DATE.year,
			"month": START_DATE.month, "day": START_DATE.day, "hour": 12})
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(start + day_index * 86400)
	return "%s, %d %s %d" % [DAY_NAMES[d.weekday], d.day, MONTH_NAMES[d.month - 1], d.year]


func get_hour() -> float:
	return minutes / 60.0


func get_period() -> Period:
	return _period


func get_period_name() -> String:
	return PERIOD_NAMES[_period]


## "06:45"
func get_time_text() -> String:
	var m: int = int(minutes)
	return "%02d:%02d" % [m / 60, m % 60]


static func period_name(p: int) -> String:
	return PERIOD_NAMES[clampi(p, 0, 3)]


func _check_period() -> void:
	var p: Period = _period_at(get_hour())
	if p != _period:
		_period = p
		period_changed.emit(p)


func _period_at(hour: float) -> Period:
	if hour >= night_start or hour < morning_start:
		return Period.NIGHT
	if hour >= evening_start:
		return Period.EVENING
	if hour >= afternoon_start:
		return Period.AFTERNOON
	return Period.MORNING
