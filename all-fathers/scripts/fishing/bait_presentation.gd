class_name BaitPresentation
extends RefCounted
## How the player is working the bait during one cast (0.7). The
## FishingController feeds it every frame while waiting; BaitAppeal turns it
## into appeal points with the bait's profile.
##
##   motion        0..1, smoothed share of recent time the bait was moving
##   twitch_energy short taps of REEL IN; +1 per twitch, fades over time
##   still_time    seconds since the bait last moved
##   move_time     seconds of non-stop movement (0 while still)
##   soak_time     seconds since the bait landed
##   speed         0..1, smoothed retrieve speed while moving (0.8)
##   consistency   0..1, how even the gaps between recent movements are (0.8)

var motion: float = 0.0
var twitch_energy: float = 0.0
var still_time: float = 0.0
var move_time: float = 0.0
var soak_time: float = 0.0
## How lively the bait was when it last stopped (for the pause bonus).
var activity_at_stop: float = 0.0
var twitches: int = 0
var speed: float = 0.0
var consistency: float = 0.0

var _moving: bool = false
var _clock: float = 0.0
var _last_start: float = -1.0
var _intervals: PackedFloat32Array = PackedFloat32Array()

## Gaps longer than this break the rhythm.
const RHYTHM_MAX_GAP := 6.0
## Movements needed before a rhythm counts.
const RHYTHM_MIN_GAPS := 3


func reset() -> void:
	motion = 0.0
	twitch_energy = 0.0
	still_time = 0.0
	move_time = 0.0
	soak_time = 0.0
	activity_at_stop = 0.0
	twitches = 0
	speed = 0.0
	consistency = 0.0
	_moving = false
	_clock = 0.0
	_last_start = -1.0
	_intervals.clear()


## moving: the bait moved this frame. memory: seconds for motion to follow
## (smoothing); twitch_decay: twitch energy lost per second. move_speed:
## 0..1 of full retrieve speed this frame (0.8).
func update(delta: float, moving: bool, memory: float, twitch_decay: float, move_speed: float = 1.0) -> void:
	soak_time += delta
	_clock += delta
	var k: float = 1.0 - exp(-delta / maxf(memory, 0.01))
	motion = lerpf(motion, 1.0 if moving else 0.0, k)
	twitch_energy = maxf(0.0, twitch_energy - twitch_decay * delta)
	if moving and not _moving:
		_movement_started()
	if moving:
		# Speed follows quickly (about 0.4 s) so a speed change shows soon.
		speed = lerpf(speed, clampf(move_speed, 0.0, 1.0), 1.0 - exp(-delta / 0.4))
	if _last_start >= 0.0 and _clock - _last_start > RHYTHM_MAX_GAP:
		consistency = 0.0
		_intervals.clear()
	if moving:
		move_time += delta
		still_time = 0.0
	else:
		if _moving:
			activity_at_stop = liveliness()
		move_time = 0.0
		still_time += delta
	_moving = moving


## A short tap of REEL IN: the bait jumps a little.
func add_twitch() -> void:
	twitch_energy += 1.0
	twitches += 1
	activity_at_stop = maxf(activity_at_stop, liveliness())


## 0..1: how much the bait is "alive" right now (motion + twitches).
func liveliness() -> float:
	return clampf(motion + twitch_energy * 0.5, 0.0, 1.0)


func is_moving() -> bool:
	return _moving


## A new movement (twitch or retrieve) began: measure the rhythm. Even gaps
## give consistency near 1; ragged gaps give 0.
func _movement_started() -> void:
	if _last_start >= 0.0:
		_intervals.append(_clock - _last_start)
		if _intervals.size() > 4:
			_intervals.remove_at(0)
	_last_start = _clock
	if _intervals.size() < RHYTHM_MIN_GAPS:
		consistency = 0.0
		return
	var mean: float = 0.0
	for v in _intervals:
		mean += v
	mean /= _intervals.size()
	var variance: float = 0.0
	for v in _intervals:
		variance += (v - mean) * (v - mean)
	var cv: float = sqrt(variance / _intervals.size()) / maxf(mean, 0.01)
	consistency = clampf(1.0 - cv * 2.5, 0.0, 1.0)
