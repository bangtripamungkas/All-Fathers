class_name FishingConfig
extends Resource
## All tunable fishing numbers in one place. Edit
## res://data/fishing/default_fishing_config.tres in the Inspector.

@export_group("Casting")
## Seconds of holding needed to reach full casting power.
@export var max_charge_time: float = 1.5
## Power used for a very quick tap (0..1).
@export_range(0.0, 1.0) var min_cast_power: float = 0.08
## Cast distance at minimum and at full power, in meters.
@export var min_cast_distance: float = 5.0
@export var max_cast_distance: float = 26.0
## Seconds the float flies through the air.
@export var cast_flight_time: float = 1.0
## Random sideways spread of where the float lands, in meters.
@export var cast_spread: float = 0.8
## Keep holding past 100%: the power stays at the top this long...
@export var overcharge_peak_hold: float = 0.12
## ...then falls back down, reaching auto_cast_power after this many seconds.
@export var overcharge_fall_time: float = 1.3
## Still holding when the falling power reaches this: the cast goes off by itself.
@export_range(0.0, 1.0) var auto_cast_power: float = 0.1
## How far the cast can be aimed left or right of straight ahead, in degrees.
@export var max_aim_degrees: float = 35.0
## Aiming speed while A/D, the arrow keys or the aim buttons are held (degrees per second).
@export var aim_speed_degrees: float = 40.0

@export_group("Bite")
## Random waiting time before a fish bites, in seconds.
@export var bite_wait_min: float = 4.0
@export var bite_wait_max: float = 11.0
## For how long (before the bite) the approaching fish is visible.
@export var approach_time: float = 3.0
## Up to this many small nibbles happen before the real bite.
@export var max_nibbles: int = 2
## Seconds the player has to hook the fish (shorter for difficult fish).
@export var bite_window: float = 1.6
@export var min_bite_window: float = 0.7

@export_group("Reeling")
## Meters of line reeled in per second (REEL IN), for the weakest fish
## (strong fish come in up to 40% slower).
@export var reel_in_speed: float = 3.2
## Meters of line given per second while reeling out (REEL OUT).
@export var reel_out_speed: float = 1.5
## Reeling out drops the tension this many times faster than tension_fall.
@export var reel_out_relief: float = 2.4
## Meters per second the float moves back while you reel in before a bite.
@export var retrieve_speed: float = 1.8
## 0.8: a held REEL IN starts at this share of retrieve_speed (a slow crawl)
## and reaches full speed after retrieve_ramp_time seconds of holding.
## Short holds = slow retrieve, a long hold = fast retrieve.
@export_range(0.05, 1.0) var retrieve_slow_factor: float = 0.3
@export var retrieve_ramp_time: float = 1.6
## The bait is out of the water when the float comes this close (m).
@export var retrieve_end_distance: float = 3.0
## Tension gained per second while reeling in, and lost per second when it eases.
@export var tension_rise: float = 0.45
@export var tension_fall: float = 0.9
## Seconds between the fish's sudden pulls.
@export var surge_interval_min: float = 0.8
@export var surge_interval_max: float = 2.2
## Tension added by a pull (scaled by fish difficulty).
@export var surge_strength: float = 0.3
## The fish escapes if the line stays slack this long (seconds).
@export var escape_after_slack: float = 4.0
## Below this tension (and not reeling in) the line counts as slack.
@export_range(0.0, 1.0) var slack_tension: float = 0.1

@export_group("Line")
## All the line on the reel (m). Give out more and the line snaps.
@export var max_line_length: float = 45.0
## Above this fraction of max_line_length the HUD warns "LINE TOO LONG".
@export_range(0.0, 1.0) var line_warning_ratio: float = 0.82
## The fish is landed when the line is this short (m).
@export var catch_distance: float = 1.5
## Tension at or above this overloads the line...
@export_range(0.0, 1.0) var break_threshold: float = 0.97
## ...and it snaps after this many seconds of overload (time to react).
@export var break_time: float = 0.75
## A short line is stiff (tension changes faster), a long one stretches:
## tension speed multiplier at no line (x) and at max_line_length (y).
@export var line_stiffness: Vector2 = Vector2(1.25, 0.75)

@export_group("Fight")
## Tension zones, shown on the tension meter: below safe_max is safe,
## from critical_min up the line is close to breaking.
@export_range(0.0, 1.0) var tension_safe_max: float = 0.55
@export_range(0.0, 1.0) var tension_critical_min: float = 0.8
## Chance that a sudden pull turns into a run, for the weakest (x) and
## the strongest (y) fish.
@export var run_chance: Vector2 = Vector2(0.3, 0.65)
## A run lasts this many seconds (x min, y max), longer for strong fish.
@export var run_duration: Vector2 = Vector2(0.4, 0.9)
## While the fish runs, reeling raises the tension this many times faster...
@export var run_tension_multiplier: float = 2.4
## ...and gains only this fraction of the normal line.
@export_range(0.0, 1.0) var run_reel_factor: float = 0.15
## Meters per second a running fish takes off the reel when you do not reel
## in (scaled by strength); reeling out lets it take this on top.
@export var run_line_take: float = 0.65
## Meters per second a resting fish drifts away while the reel is idle.
@export var rest_drift: float = 0.25
## With the reel idle (locked), a pulling fish loads the line up to
## fish_pull x this tension, for the weakest (x) and strongest (y) fish:
## strong runs can break a line you simply stop reeling. Reel out!
@export var idle_pull_tension: Vector2 = Vector2(0.45, 1.35)
## How fast that load builds (tension per second at full pull).
@export var idle_load_speed: float = 1.1
## Meters per second a running fish swims sideways.
@export var run_side_speed: float = 0.9
## Stamina the fish loses per second while the line is tense (it tires and pulls less).
@export var stamina_drain: float = 0.075
## Pull strength of a fully tired fish compared to a fresh one.
@export_range(0.0, 1.0) var tired_pull: float = 0.55

@export_group("Encounters (cast distance)")
## How cast distance changes the size of the fish you meet. Each list holds
## multipliers for the species' size_class_weights (MISERABLE, SMALL,
## MEDIUM, LARGE, HUGE, MONSTER). "Reach" is the real landing distance
## between min_cast_distance (0) and max_cast_distance (1); the four lists
## are for reach 0-25%, 25-50%, 50-75% and 75-100%, blended in between.
## Keep every value above 0: any size stays possible at any distance.
@export var size_bias_short: PackedFloat32Array = PackedFloat32Array([1.6, 1.4, 1.0, 0.55, 0.35, 0.25])
@export var size_bias_medium: PackedFloat32Array = PackedFloat32Array([1.2, 1.2, 1.0, 0.85, 0.7, 0.6])
@export var size_bias_long: PackedFloat32Array = PackedFloat32Array([0.85, 0.95, 1.0, 1.25, 1.35, 1.4])
@export var size_bias_far: PackedFloat32Array = PackedFloat32Array([0.7, 0.85, 1.0, 1.4, 1.7, 2.2])


@export_group("Jumping (0.6.1)")
## Base chance per second that a hooked fish leaps out of the water, before
## species jump_tendency, size, stamina, tension and personality.
@export var jump_rate: float = 0.08
## No jumps in the first seconds of a fight.
@export var jump_min_fight_time: float = 3.0
## Seconds between two jumps of the same fish.
@export var jump_cooldown: float = 7.0
## Jump chance by size class (MISERABLE..MONSTER): small fish hop now and
## then, LARGE / HUGE jump most, MONSTERs rarely (but highest).
@export var jump_size_factor: PackedFloat32Array = PackedFloat32Array([0.6, 0.8, 1.0, 1.35, 1.4, 0.55])
## Tension jolt when the fish breaks the surface shaking its head, and when
## it crashes back in (scaled by fight strength). The line holds a moment
## at the limit before it snaps, so REEL OUT saves it.
@export var jump_breach_tension: float = 0.2
@export var jump_landing_tension: float = 0.14
## Gravity used for the leap (m/s^2), a bit floaty for readability.
@export var jump_gravity: float = 8.0

@export_group("Underwater")
## How deep the hook and bait hang below the float, in meters.
@export var bait_depth: float = 1.1
## Safety net against AI deadlocks only: if the fish AI has not produced a
## bite this many seconds after the planned bite time, a bite is triggered
## anyway (FishPopulation sends a sure fish earlier, at forced_bite_after).
## 0.7: long, so bites come from appeal and technique, not from the timer.
@export var ai_failsafe_time: float = 90.0

@export_group("Appeal (0.7)")
## How the bait is worked. A tap of REEL IN shorter than this is a twitch.
@export var twitch_max_hold: float = 0.35
## Seconds the presentation "remembers" movement (motion smoothing).
@export var presentation_memory: float = 2.5
## Twitch energy lost per second (1 twitch = 1 energy).
@export var twitch_decay: float = 0.35
## A lively bait (moving or twitched) is noticed from this much farther
## (fraction of the detection radius).
@export var motion_detection_bonus: float = 0.35
## Points per unit of time-of-day activity above / below 1.
@export var appeal_activity_points: float = 20.0
## A freshly landed bait: extra points, fading over appeal_fresh_time (s).
@export var appeal_fresh_points: float = 5.0
@export var appeal_fresh_time: float = 45.0
## Points per other fish already interested (fish notice others feeding).
@export var appeal_crowd_points: float = 4.0
## Points per unit of size fit above / below 1 (FishPopulation.size_fit).
@export var appeal_size_fit_points: float = 12.0
## Points for a fish the population steered toward the bait.
@export var appeal_attracted_points: float = 6.0
## Season modifier (no seasons yet; reserved).
@export var appeal_season_points: float = 0.0
## Appeal of an empty hook (no bait data).
@export var appeal_no_bait_points: float = 20.0
## Points lost per meter between the fish and the bait.
@export var appeal_distance_penalty: float = 4.0
## Close to the jetty fish see the angler: up to near_dock_penalty points
## lost, from near_dock_distance (m from the rod) down to retrieve_end_distance.
@export var near_dock_distance: float = 6.0
@export var near_dock_penalty: float = 22.0
## Caution threshold lowered by this many points per unit of boldness above 1.
@export var appeal_boldness_points: float = 18.0
## Random spread (+- points) of every decision, so fish are not robots.
@export var appeal_noise: float = 8.0
## A fish follows / inspects a bait whose score reaches this share of its
## caution threshold, and strikes at the full threshold.
@export_range(0.0, 1.0) var follow_ratio: float = 0.8
## While inspecting, the fish re-checks the bait every this many seconds...
@export var inspect_check_interval: float = 0.5
## ...strikes at once (chance per check) when the score beats its threshold
## by eager_strike_margin points...
@export var eager_strike_margin: float = 12.0
@export_range(0.0, 1.0) var eager_strike_chance: float = 0.35
## ...and darts off, spooked, when it falls this far below it.
@export var inspect_spook_margin: float = 24.0
## After inspecting: within this many points below the threshold it may
## hesitate (back off, circle, look again) instead of leaving.
@export var hesitate_margin: float = 16.0
## STRIKE: the fish coils back this long (s, random) before it darts.
@export var strike_coil_time: Vector2 = Vector2(0.18, 0.32)

@export_group("Hook set (0.7)")
## Extra seconds for the hook window on touch screens.
@export var hook_window_touch_bonus: float = 0.35
## Taut line: if REEL IN is held (line tight) when the fish takes the bait,
## the fish may hook itself...
@export var taut_line_auto_hook: bool = true
## ...with this chance...
@export_range(0.0, 1.0) var taut_auto_hook_chance: float = 0.35
## ...after this delay (s), so the STRIKE alert still shows.
@export var taut_auto_hook_delay: float = 0.25
## A fish that got away ignores the bait for this many seconds: after a
## missed hook set, and after escaping in the fight.
@export var missed_hook_spook_time: float = 20.0
@export var fight_escape_spook_time: float = 25.0

@export_group("Stamina (0.7)")
## Below this tension the line is slack enough for the fish to rest...
@export_range(0.0, 1.0) var stamina_slack_tension: float = 0.15
## ...and it gets back this much stamina per second on a fully slack line.
@export var stamina_recovery: float = 0.04
## Extra line out (beyond the length at the hook, as a share of it, up to
## 100%) lets it recover up to this many times faster.
@export var stamina_line_recovery: float = 1.0

@export_group("Equipment (0.9)")
## How strongly each rod / hook stat changes the fight. Rod stats are 0..1
## with 0.5 neutral (the factor is 1 there), so the Basic Rod and the Medium
## Hook on a tilapia play exactly like 0.8. See RodData / HookData.
##
## Rod strength: load a pulling / resisting fish puts on the line is x
## (1 - rod_strength_load x (strength - 0.5) x (0.5..1 by fish strength)).
## Used for the reel-in tension rise and the idle pull load.
@export var rod_strength_load: float = 0.5
## Rod strength: reel-in speed x (1 + rod_strength_lift x (strength - 0.5) x
## fish strength) - lifting power, which only matters against strong fish.
@export var rod_strength_lift: float = 0.4
## Rod flexibility: sudden tension (surges, the extra shock of a run while
## reeling in, leap jolts) and hook-throw chances x (1 - rod_flex_spike x
## (flex - 0.5)).
@export var rod_flex_spike: float = 0.8
## Rod flexibility: how fast an idle pull loads the line x (1 - rod_flex_build
## x (flex - 0.5)) - a soft rod builds tension more gradually.
@export var rod_flex_build: float = 0.5
## Rod flexibility: stamina drain x (1 - rod_flex_drain x (flex - 0.5)) - the
## soft rod's trade-off: the fish tires more slowly, fights last longer.
@export var rod_flex_drain: float = 0.5
## Max line load modifier m: overload starts at break_threshold +
## rod_load_threshold x (m - 1) (capped below 0.995) and an overloaded line
## holds break_time x m before it snaps.
@export var rod_load_threshold: float = 0.15
## Steering (0.9): A / D or < > during the fight, against the side the fish
## swims to. Steering power = lerp(x, y, control_efficiency); 1 at neutral.
@export var steer_power_range: Vector2 = Vector2(0.4, 1.6)
## Meters per second the fish is pulled back in line at full steering power.
@export var steer_side_speed: float = 1.4
## Seconds of a run cut per second of full-power steering (turning its head).
@export var steer_run_cut: float = 0.4
## Extra stamina drained per second at full steering power.
@export var steer_stamina_drain: float = 0.02
## Tension added per second while steering (x 1.3 .. 0.7 by control
## efficiency): side pressure is not free.
@export var steer_tension: float = 0.1
## A resting fish only needs steering when it is this far off the line (m).
@export var steer_min_side: float = 0.5
## Hook set: chance that a set fails = hook_miss_poor_fit x (1 - set fit) x
## (1 + hook_miss_late x lateness in the window) / hook_set_efficiency,
## capped at hook_miss_max. A hook that fits the fish never misses.
@export var hook_miss_poor_fit: float = 0.9
@export var hook_miss_late: float = 1.0
@export_range(0.0, 1.0) var hook_miss_max: float = 0.85
## Hook hold below 1: chance to throw the hook per surge (while running or
## above tension_safe_max) and per leap head-shake, x (1 - hold) x tension x
## fish strength x rod flexibility factor.
@export var hook_throw_surge: float = 0.025
@export var hook_throw_breach: float = 0.3
## Hook hold scales the slack escape time (escape_after_slack), clamped here.
@export var hook_slack_hold_range: Vector2 = Vector2(0.5, 1.5)

@export_group("Fight behaviour (0.9.1)")
## The fight alternates active phases (this many seconds, longer for strong
## fish)...
@export var fight_active_time: Vector2 = Vector2(5.0, 9.0)
## ...and sulks (shorter for strong fish, longer for a tired one).
@export var fight_sulk_time: Vector2 = Vector2(1.5, 3.5)
## Run chance x this while active / while sulking. 1.2 / 0.3 keep the
## average run rate about the 0.9 one.
@export var active_run_factor: float = 1.2
@export var sulk_run_factor: float = 0.3
## Surge tension and resting pull x this while sulking.
@export var sulk_surge_factor: float = 0.6
@export var sulk_pull_factor: float = 0.8
## Chance per second during a run that the fish turns the other way
## (x 0.6..1.3 by fish strength).
@export var run_turn_rate: float = 0.6
## Sideways run speed (run_side_speed) x lerp(x, y, fish strength).
@export var run_side_strength: Vector2 = Vector2(0.8, 1.8)
## Chance per second (at full steering) that a steered running fish cuts
## back the other way instead of giving in.
@export var steer_turn_chance: float = 0.8
## Steering against a run cuts its sideways speed by this x steering power
## (capped at 85%): it slows the fish, it does not stop it.
@export var steer_run_brake: float = 0.4

@export_group("First-person fight (0.9.2)")
## The rod follows the steering input at this speed (sweep units / s, the
## sweep runs -1 left .. 1 right) and comes back to rest at return speed
## when it is let go. Steering power comes from this sweep, so what you see
## the rod do is exactly what steers the fish.
@export var rod_sweep_speed: float = 4.0
@export var rod_return_speed: float = 3.0
## Chance that a new run goes the same way as the last one (a second burst)
## instead of picking a side afresh; a fresh pick favours open water (away
## from how far the fish is off the line already).
@export_range(0.0, 1.0) var run_repeat_chance: float = 0.3
## How strongly a fresh run picks open water (0 = coin flip).
@export_range(0.0, 0.5) var run_open_water_bias: float = 0.3
## How far sideways the fish may get, as a share of the line out:
## lerp(x, y, fish strength). Strong fish take wider runs.
@export var run_side_limit: Vector2 = Vector2(0.3, 0.45)
## Jumps go mostly across the view (this much of the leap's heading is
## sideways), so a leap reads clearly in first person.
@export_range(0.0, 1.0) var jump_across_view: float = 0.7


## 0..1: how far a landing distance is, between the shortest and longest cast.
func get_reach(landing_distance_m: float) -> float:
	return clampf(inverse_lerp(min_cast_distance, max_cast_distance, landing_distance_m), 0.0, 1.0)


## Size-class weight multipliers (6 values) for a reach (0..1), blended
## between the four distance bands.
func get_size_bias(reach: float) -> PackedFloat32Array:
	var bands: Array = [size_bias_short, size_bias_medium, size_bias_long, size_bias_far]
	var f: float = clampf(reach * 4.0 - 0.5, 0.0, 3.0)  # band centres at 12.5%, 37.5%, 62.5%, 87.5%
	var i: int = mini(int(f), 2)
	var t: float = f - float(i)
	var out := PackedFloat32Array()
	for c in 6:
		var a: float = (bands[i] as PackedFloat32Array)[c] if c < (bands[i] as PackedFloat32Array).size() else 1.0
		var b: float = (bands[i + 1] as PackedFloat32Array)[c] if c < (bands[i + 1] as PackedFloat32Array).size() else 1.0
		out.append(maxf(lerpf(a, b, t), 0.001))
	return out

