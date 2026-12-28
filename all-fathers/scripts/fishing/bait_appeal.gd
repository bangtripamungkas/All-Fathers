class_name BaitAppeal
extends RefCounted
## The appeal score (0.7): how tempting the bait is to one fish right now,
## in points. Fish compare it with their caution threshold:
##
##   score = bait + presentation + species + environment - distance
##
##   bait          BaitData.base_appeal x attraction (incl. per species)
##   presentation  BaitData profile x BaitPresentation (still / twitch /
##                 retrieve / pause); positive movement points are scaled by
##                 FishData.moving_bait_interest (hunters like movement)
##   species       FishData.bait_type_appeal for this bait type
##   environment   time-of-day activity, fresh bait, other fish feeding,
##                 size fit for the cast distance, attracted, season
##   distance      per meter between fish and bait, plus a near-dock penalty
##
##   threshold = FishData.caution - (boldness - 1) x appeal_boldness_points
##
## Everything is a pure function of its inputs, so it is easy to test and to
## reuse for future baits, hooks and spots.

## ctx keys (all optional): distance (m), activity (1), crowd (0, other fish
## interested), size_fit (1), attracted (false), dock_distance (m from the
## rod to the bait; INF = far), season_points (0).
static func evaluate(bait: BaitData, fish: FishData, pres: BaitPresentation, ctx: Dictionary,
		config: FishingConfig) -> Dictionary:
	var out := {"bait": 0.0, "presentation": 0.0, "species": 0.0, "environment": 0.0, "distance": 0.0, "total": 0.0}
	if fish == null or config == null:
		return out
	if bait != null:
		out["bait"] = bait.base_appeal * bait.get_attraction(fish)
		out["presentation"] = presentation_points(bait, fish, pres)
		out["species"] = fish.get_bait_type_points(bait.bait_type)
	else:
		out["bait"] = config.appeal_no_bait_points
	out["environment"] = environment_points(pres, ctx, config)
	var dist_scale: float = 1.0
	if bait != null and pres != null and bait.motion_visibility > 0.0:
		dist_scale = 1.0 / (1.0 + bait.motion_visibility * pres.liveliness())
	out["distance"] = -distance_penalty(float(ctx.get("distance", 0.0)) * dist_scale, float(ctx.get("dock_distance", INF)), config)
	out["total"] = float(out["bait"]) + float(out["presentation"]) + float(out["species"]) \
			+ float(out["environment"]) + float(out["distance"])
	return out


## Points from how the bait is worked (see BaitData "Appeal").
static func presentation_points(bait: BaitData, fish: FishData, pres: BaitPresentation) -> float:
	var parts := presentation_parts(bait, fish, pres)
	var total: float = 0.0
	for v in parts.values():
		total += float(v)
	return total


## The presentation points split up (0.8): still, stale, twitch, retrieve,
## rhythm, pause. Handy for tuning and tests.
static func presentation_parts(bait: BaitData, fish: FishData, pres: BaitPresentation) -> Dictionary:
	var out := {"still": 0.0, "stale": 0.0, "twitch": 0.0, "retrieve": 0.0, "rhythm": 0.0, "pause": 0.0}
	if pres == null or bait == null:
		return out
	var move_scale: float = fish.moving_bait_interest if fish != null else 1.0
	var sensitivity: float = maxf(bait.movement_sensitivity, 0.0)
	# Still: settles in, then fades if it never moves.
	var settle: float = clampf(pres.still_time / maxf(bait.still_settle_time, 0.01), 0.0, 1.0)
	var fade: float = 1.0
	if pres.still_time > bait.still_fade_time:
		fade = lerpf(1.0, bait.still_fade_floor, clampf((pres.still_time - bait.still_fade_time) / maxf(bait.still_fade_time, 0.01), 0.0, 1.0))
	out["still"] = bait.still_appeal * settle * fade * (1.0 - pres.motion)
	# Stale (0.8): a bait that needs movement slowly dies when left still.
	if bait.stale_penalty > 0.0 and pres.still_time > bait.stale_start:
		out["stale"] = -bait.stale_penalty * clampf((pres.still_time - bait.stale_start) / maxf(bait.stale_time, 0.01), 0.0, 1.0)
	# Twitches: good up to about one "unit" of energy, then overworked.
	var e: float = pres.twitch_energy
	var twitch: float
	if bait.twitch_appeal >= 0.0:
		var good: float = e if e <= 1.0 else maxf(1.0 - (e - 1.0) * bait.twitch_overwork, -1.0)
		twitch = bait.twitch_appeal * good
	else:
		twitch = bait.twitch_appeal * minf(e, 2.0)  # a bait that should not jump
	out["twitch"] = twitch * move_scale if twitch > 0.0 else twitch * sensitivity
	# Continuous retrieve: positive points fade with non-stop movement and
	# need the right speed (0.8).
	var retrieve: float = bait.retrieve_appeal * pres.motion
	if retrieve > 0.0:
		var fatigue: float = 1.0
		if pres.move_time > bait.retrieve_fatigue_time:
			fatigue = lerpf(1.0, 0.2, clampf((pres.move_time - bait.retrieve_fatigue_time) / maxf(bait.retrieve_fatigue_time, 0.01), 0.0, 1.0))
		retrieve *= fatigue * move_scale * speed_match(bait, pres.speed)
	else:
		# A disliked retrieve hurts more the faster it is dragged.
		retrieve *= sensitivity * lerpf(0.6, 1.2, pres.speed)
	out["retrieve"] = retrieve
	# Rhythm (0.8): even gaps between movements.
	if bait.rhythm_appeal != 0.0:
		var r: float = bait.rhythm_appeal * pres.consistency
		out["rhythm"] = r * move_scale if r > 0.0 else r * sensitivity
	# Pause right after movement.
	if not pres.is_moving() and pres.still_time >= 0.3 and pres.still_time <= bait.pause_window:
		var pause: float = bait.pause_bonus * pres.activity_at_stop
		out["pause"] = pause * move_scale if pause > 0.0 else pause
	return out


## 1 at the bait's ideal retrieve speed, down to retrieve_speed_floor when
## the speed is retrieve_speed_tolerance (or more) off.
static func speed_match(bait: BaitData, speed: float) -> float:
	var off: float = absf(speed - bait.retrieve_speed_ideal) / maxf(bait.retrieve_speed_tolerance, 0.01)
	return lerpf(1.0, bait.retrieve_speed_floor, clampf(off, 0.0, 1.0))


static func environment_points(pres: BaitPresentation, ctx: Dictionary, config: FishingConfig) -> float:
	var activity: float = clampf(float(ctx.get("activity", 1.0)), 0.0, 1.6)
	var p: float = config.appeal_activity_points * (activity - 1.0)
	if pres != null:
		p += config.appeal_fresh_points * (1.0 - clampf(pres.soak_time / maxf(config.appeal_fresh_time, 0.01), 0.0, 1.0))
	p += config.appeal_crowd_points * float(ctx.get("crowd", 0))
	p += config.appeal_size_fit_points * (float(ctx.get("size_fit", 1.0)) - 1.0)
	if bool(ctx.get("attracted", false)):
		p += config.appeal_attracted_points
	p += float(ctx.get("season_points", config.appeal_season_points))
	return p


## Points lost for distance (fish to bait), and close to the angler.
static func distance_penalty(distance: float, dock_distance: float, config: FishingConfig) -> float:
	var p: float = config.appeal_distance_penalty * maxf(distance, 0.0)
	if dock_distance < config.near_dock_distance:
		var inner: float = config.retrieve_end_distance
		var t: float = 1.0 - clampf((dock_distance - inner) / maxf(config.near_dock_distance - inner, 0.01), 0.0, 1.0)
		p += config.near_dock_penalty * t
	return p


## The score this fish needs to strike.
static func threshold(fish: FishData, boldness: float, config: FishingConfig) -> float:
	return fish.caution - (boldness - 1.0) * config.appeal_boldness_points
