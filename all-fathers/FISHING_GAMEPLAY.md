# Fishing gameplay (Prototype 1.0.1)

How the fish species and the destination menu at home (1.0.1, see [Fish diversity & destination menu](#fish-diversity--destination-menu-101)), the fishing locations (1.0: Jambidan Lake and Forest River, see [Locations](#locations-10)), casting, reeling, the fish AI (0.7: appeal-based bites and hook set, see [Bites: appeal, strike and hook set](#bites-appeal-strike-and-hook-set-07); 0.8: three baits and active / passive fishing, see [Bait selection and fishing styles](#bait-selection-and-fishing-styles-08); 0.9: rods, hooks and steering, see [Rod & hook equipment](#rod--hook-equipment-09)), jumps, the camera, the catch screen and records, bait data, lake litter and the related visuals work, and where to tune them. Time of day and species are covered in [FISHING_TIME_AND_SPECIES.md](FISHING_TIME_AND_SPECIES.md).

Almost every number below is an exported value:
- Fishing values live in `data/fishing/default_fishing_config.tres` (script `scripts/fishing/fishing_config.gd`). Select it in the FileSystem dock and edit it in the Inspector.
- Fish AI values are exported on the `FishPopulation` node.
- Camera values are exported on the `CameraDirector` node in `scenes/fishing/fishing_spot.tscn`.
- Location values (water, fish distribution, hotspots) live in `data/locations/*.tres` (1.0).
- Species values (size, behaviour, bait taste, fight style, depth) live in `data/fish/*.tres` (1.0.1).

## Controls

| Action | PC | Mobile |
|---|---|---|
| Choose bait (between casts only) | **Bait** button in the top bar, or B; then 1 / 2 / 3 or click a card; Esc / Space / Enter close | Tap the **Bait** button, then tap a card; Done or tap outside closes |
| Choose rod and hook (between casts only, 0.9) | **Rod / Hook** button in the top bar (shows both names), or G; then 1–3 = rod, 4–6 = hook, or click a card; Esc / Space / Enter close | Tap the **Rod / Hook** button, then tap cards; Done or tap outside closes |
| Aim left / right (before casting) | A / D or Left / Right | `<` `>` buttons, bottom-left |
| Cast (hold, release) | Left mouse, Space, or the big button | Big button (right thumb) or tap the screen |
| Twitch the bait (before a bite) | Tap left mouse / Space / button (shorter than 0.35 s) | Tap the big button |
| Retrieve the bait (before a bite) | Hold left mouse / Space / button. It starts as a slow crawl and speeds up the longer you hold (0.8) | Hold the big button (same speed ramp) |
| Fish passively | Let go: the bait rests; watch the float and the water | Same |
| Hook (fresh press within the window) | Click / Space / **Down** / S / right mouse | Tap the screen or the big HOOK! button |
| Reel in | Hold left mouse / Space / button | Hold the big button |
| Reel out (give line) | Hold right mouse, S or Down | Hold the blue REEL OUT button, bottom-left |
| Steer the rod against the fish (fight, 0.9) | Hold A / D or Left / Right opposite to the side it swims to | `<` `>` buttons above REEL OUT |
| Go fishing from home (1.0.1) | Walk to the Fishing Gear by the entrance, press E; then 1–9 or click a card; Cancel, Esc or click outside closes | Interact button at the Fishing Gear, then tap a card; Cancel or tap outside closes |
| Change location (between casts only, 1.0) | Location button in the top bar (shows the current place), or L; then 1–9 or click a card; Esc / Space / Enter close | Tap the location button, then tap a card; Done or tap outside closes |
| Continue after a catch | Continue button or Space | Continue button |

The Bait and Rod / Hook buttons and the aim buttons appear only before the cast, and the REEL OUT button only during a fight. In the fight (0.9) the `<` `>` buttons come back, smaller, above REEL OUT to steer, and the hint text moves up out of their way. The left-thumb area never has two controls in the same spot. All buttons are anchored to the screen corners, so they work on any aspect ratio. The game's base layout is 1152×648; wider phones get extra space at the sides.

## Casting

- **Aim:** up to ±`max_aim_degrees` (35°) at `aim_speed_degrees` (40°/s). The view turns with the aim (`FishingController.aim_turns_view`). On the water, a dashed line and a ring show where the float will land: gold while the power rises, red while it falls. The ring's radius is `cast_spread`, the random scatter of a cast.
- **Power:** rises to 100%, holds for `overcharge_peak_hold` (0.12 s), then falls over `overcharge_fall_time` (1.3 s).
  - Releasing while it falls casts with the power shown at that moment.
  - If you are still holding when it reaches `auto_cast_power` (10%), the line casts by itself at 10%.
  - The ruler shows "Power N% ^" while rising and a red striped "v OVERCHARGE" while falling, and it marks where an auto-cast would land.
- **Landing point:** direction + power → distance between `min_cast_distance` (5 m) and `max_cast_distance` (26 m). The point is kept inside the fishing area (`fishing_area_min` / `fishing_area_max` on the controller).

## Waiting, reel in, reel out

- **Before a bite**, holding REEL IN retrieves the float at `retrieve_speed` (1.8 m/s). Each movement makes a small ripple. Reaching `retrieve_end_distance` (3 m) brings the bait home. A short tap is a **twitch**. How you work the bait sets its appeal (see below).
- **During the fight**, the line length is real: the fish sits at the end of `line_length`.
  - **REEL IN** shortens the line by `reel_in_speed` (3.2 m/s). It is slower for heavy fish and while the fish runs, and the tension rises.
  - **REEL OUT** lets out `reel_out_speed` (1.5 m/s) of line, plus whatever a running fish takes, and the tension falls quickly (`reel_out_relief`). It never lands the fish by itself.
  - **Doing nothing**, the fish slowly takes line (`rest_drift`, more during runs) and the tension settles toward the fish's pull (`idle_pull_tension`).
- **Landing:** the line gets down to `catch_distance` (1.5 m).
- **Line snaps:**
  - The line exceeds `max_line_length` (45 m): "Snap! The fish ran off with all your line." The LINE OUT bar turns amber from `line_warning_ratio` (82%).
  - The tension stays at `break_threshold` (97%) or above for `break_time` (0.75 s): "Snap! The line broke - too much tension." A short spike only fills the overload timer, which drains again 1.5× as fast.
  - Each snap shows a red flash and a "LINE SNAPPED!" panel, and you can cast again.
- **Slack:** with the reel idle and the tension below `slack_tension`, slack builds up. Too much slack and the fish gets away.
- **Slack and stamina (0.7):** a tight, working line drains stamina (`stamina_drain` × tension). Below `stamina_slack_tension` (0.15) the fish **recovers** up to `stamina_recovery` (0.04/s). It recovers faster the slacker the line is, and up to ×2 (`stamina_line_recovery`) with extra line given since the hook. There is no recovery during a jump. Reel Out still saves a line from snapping, but holding it gives the fish rest. A rested fish pulls harder (`tired_pull`) and runs longer.
- **What drives the tension:**
  - the fish's pull (species difficulty plus size bonus)
  - its stamina (`stamina_drain`)
  - runs (`run_tension_mult`, sideways line drift)
  - surges
  - the reel mode
  - line stiffness (`line_stiffness`: a short line is stiffer, a long line stretches)
- **HUD advice** (tension gauge), always matching the real state. In priority order:
  1. DANGER - REEL OUT!
  2. LINE TOO LONG - REEL IN!
  3. FISH RUNNING - REEL OUT!
  4. WARNING - ease off
  5. SLACK LINE - REEL IN!
  6. SAFE - REEL IN!
- The gauge also shows the LINE OUT bar ("12.4 / 45 m") with the reel direction arrow, and flashes "SNAPPING!" while the overload timer fills.

Tuning check (`scratchpad/fight_sim6.gd`, 30 simulated fights each, at 18 m):
- A sensible player (reel in when calm, ease off on runs, reel out when high) lands every fish: Tilapia in 10–17 s, Armorfish in 27–67 s.
- Never reeling out loses big Armorfish.
- Holding reel-in non-stop, spamming reel-out, or doing nothing all lose.

## Jumps (0.6.1)

A hooked fish sometimes leaps out of the water. A leap is part of the hooked state: the fish stays on the line, and the fight goes on.

**The leap** (`FishAgent.start_jump`, using the fish's own model):
1. **Rise:** it rushes up to the surface on a smooth curve from its current speed.
2. **Air:** a real ballistic arc (gravity `jump_gravity` 8 m/s²). The body points along its flight, with a twist and a fast tail.
3. **Dive:** back under on a smooth curve.
4. **Settle:** 0.7 s back into the normal fight. The distance the leap carried it is handed to the fish's surge offset, which fades at a set speed, so it swims back to the line instead of being pulled.

Nothing teleports: positions and speeds are continuous, and the test checks every frame.

**Effects** (`FishActivityIndicators.splash`, pooled, nothing runs between splashes):
- one-shot droplet particles
- a spray crown (shader `splash_crown.gdshader`, drawn only for a camera above the water)
- three ripples, bubbles under the water, and the splash sound
- nearby floating litter rocks

Splashes happen at the breach and at the landing.

**When:** a chance per second, after `jump_min_fight_time` (3 s) and `jump_cooldown` (7 s) after the last leap:

`jump_rate (0.06) × species jump_tendency × jump_size_factor[class] × lerp(0.25, 1.2, stamina) × lerp(0.6, 1.6, tension) × boldness (0.6–1.5)`

| | Value |
|---|---|
| `jump_size_factor` (MISERABLE → MONSTER) | 0.6, 0.8, 1.0, 1.35, 1.4, 0.55 |
| Tilapia `jump_tendency` | 0.55 (the jumper) |
| Wader `jump_tendency` | 0.35 |
| Armorfish `jump_tendency` | 0.3 (rare, but the highest leaps) |
| Leap height | per species `jump_height` (min..max over its sizes): Tilapia 0.25–0.75 m, Wader 0.15–0.3 m, Armorfish 0.45–1.25 m |

So small fish leap rarely and low, LARGE / HUGE fish leap most, and a MONSTER rarely leaps, but very high.

**Gameplay:**
- The breach jolts the line (`jump_breach_tension` 0.2) and so does the landing (`jump_landing_tension` 0.14), more for bigger fish.
- The HUD says "IT'S JUMPING! - REEL OUT!" when that matters.
- A leap never frees the fish by itself: the usual rules (line snap, slack, line too long) still apply.
- Slack doesn't build while the fish is in the air, and a catch waits until it is back in the water.

## Several fish, one bait

All of this lives in `FishPopulation`, group "Bait attraction".
- Up to `max_interested` (4) fish can be interested at once, of any species. Each one watches from its own slot around the bait, `watch_distance` 0.55–1.3 m away, at a different angle, circling slowly. They keep their spacing.
- Whether a fish gets interested is decided by the appeal score (0.7, below). Crowd and size fit are now appeal points.
- Watchers decide every 1.2–2.6 s:
  - take the bait if nobody has it
  - snatch it from a fish that is inspecting it (`snatch_chance` per species, rare; 0.7: only when the bait beats the watcher's own threshold by `eager_strike_margin`)
  - push in if clearly bigger or bolder (`push_in_chance`)
  - lose interest and swim off (0.7: also when the bait's appeal drops below its follow level)
- Only one fish can bite (`engaged`). A displaced fish either goes back to watching or leaves. When a fish bites or is hooked, the others scatter or linger at a distance (`bite_scare_chance`, `bite_linger_chance`).
- The camera and controller always follow the hooked fish (`FishPopulation.get_hooked()`).
- The "summon a fish" safety net (a fish that always strikes) only kicks in `ai_failsafe_time` (90 s) × `forced_bite_after` (0.75) after the planned bite, about 70 s. It exists for AI deadlocks only. Before that, every `attract_interval` seconds the population steers one nearby fish toward the bait, and that fish still decides by appeal.

## Bites: appeal, strike and hook set (0.7)

Bites are earned by bait choice and technique, not rolled on a timer. Code: `scripts/fishing/bait_appeal.gd` (score), `bait_presentation.gd` (how the bait is worked), `FishPopulation` (decisions), `FishAgent` (states), `FishingController` (hook set, stamina).

### Appeal score

`score = bait + presentation + species + environment − distance`, in points, compared with the fish's **threshold** = `FishData.caution` − (boldness − 1) × `appeal_boldness_points` (18).

| Part | Source |
|---|---|
| Bait | `BaitData.base_appeal` × `attraction` (× `species_attraction`) |
| Presentation | `BaitData` profile × `BaitPresentation`. **Still** points build over `still_settle_time` and fade after `still_fade_time`. **Twitch** points peak at about one twitch every few seconds, and over-twitching turns them negative (`twitch_overwork`). **Retrieve** points fade with non-stop movement (`retrieve_fatigue_time`). **Pause** bonus applies 0.3 s to `pause_window` after moving. Positive movement points × `FishData.moving_bait_interest`. |
| Species | `FishData.bait_type_appeal` (worm, bread, insect, small fish, lure) |
| Environment | `appeal_activity_points` × (time-of-day activity − 1), fresh bait (`appeal_fresh_points`, fades over `appeal_fresh_time`), `appeal_crowd_points` per fish already interested, `appeal_size_fit_points` × (size fit − 1), `appeal_attracted_points`, `appeal_season_points` (reserved) |
| Distance | `appeal_distance_penalty` (4) per m fish → bait. **Near the jetty:** up to `near_dock_penalty` (22) from `near_dock_distance` (6 m from the rod) down to `retrieve_end_distance` (3 m). Calibrated to the 5–26 m casts. |

Every decision adds ±`appeal_noise` (8) points of randomness. Bait profiles: see [Bait selection and fishing styles](#bait-selection-and-fishing-styles-08).

Species values: Tilapia caution 66 (likes worm and bread, mildly dislikes lures: −2 since 0.8); Armorfish caution 78 (predator: likes small fish and lures, dislikes bread, `moving_bait_interest` 1.4).

### Behaviour states

`WANDER (IDLE/WANDERING) → NOTICE (DETECTING) → FOLLOW (APPROACHING) → INSPECT (INSPECTING) → STRIKE (STRIKING) → BITE (BITING) → HOOKED`

- **Notice:** the fish comes within `detection_radius`, up to +35% for a lively bait (`motion_detection_bonus`).
- **Follow:** the score at its distance reaches `follow_ratio` (0.8) × threshold. Otherwise it ignores the bait for `ignore_cooldown`. At most `max_interested` (4) fish follow one bait; the others watch from slots around it.
- **Inspect:** every `inspect_check_interval` (0.5 s) it re-checks the bait. It strikes at once at `eager_strike_margin` (+12) over the threshold (chance `eager_strike_chance`), and darts off spooked at `inspect_spook_margin` (−24). At the end: score ≥ threshold → strike. Within `hesitate_margin` (16) below → it hesitates (backs off at an angle, circling, then comes back, up to `max_inspections`). Lower → it leaves.
- **Strike:** a coil back of `strike_coil_time` (0.18–0.32 s) with a tail flick, then a dart at burst speed, mouth wide. It looks different from the slow inspection.
- **Bite:** the mouth reaches the bait, which triggers the bite (float plunge, `bite` sound, STRIKE! alert, vibration on mobile). The other fish scatter or linger, as before.

### Hook set

- Window: `bite_window` (1.6 s) × (1 → 0.6 for difficult fish), at least `min_bite_window` (0.7 s), then × the hook's `hook_set_efficiency` (0.9), plus `hook_window_touch_bonus` (0.35 s) on touch screens.
- 0.9: a press inside the window can still fail if the hook does not fit the fish (see [Rod & hook equipment](#rod--hook-equipment-09)). It is "missed_hook" like a late press, so the fish is spooked the same way.
- It needs a **fresh press** (press events only): Space / click / tap / the HOOK! button (`hook_set_by` "action"), or Down / S / right mouse ("down"). The Down press is used up: it does not keep reeling out in the fight. Holding any of these from before the bite never counts.
- **Taut line:** if REEL IN is held when the fish takes the bait, it may hook itself (`taut_line_auto_hook`, `taut_auto_hook_chance` 0.35, after `taut_auto_hook_delay` 0.25 s) ("taut").
- **Missed:** "Too slow! The fish stole the bait." The round ends as before. The fish darts off and ignores the bait for `missed_hook_spook_time` (20 s). A fish lost in the fight ignores it for `fight_escape_spook_time` (25 s). `FishingController.last_escape_kind` gives the reason: missed_hook / snap / line_out / slack / thrown (0.9) / pulled_out.

### Known limitations

- At a species' peak hour, a still worm still gets bites from bold individuals. Technique matters most for cautious species and off-peak hours (see Tests).
- Interest is per fish per check. Fish have no long memory of a bait beyond `ignore_cooldown` / spook times.
- The scripted bite (no `fish_ai`) still uses the timer; only the hook-set rules apply to it.
- `FishData.interest_chance` / `bite_chance` are no longer used (kept so older data loads).

## Bait selection and fishing styles (0.8)

Three baits can be chosen before each cast. Each has its own appeal profile, so the bait decides which technique works. Nothing is hardcoded in the controller: all of it is BaitData values read by `BaitAppeal`.

### Bait menu

- `scripts/fishing/ui/bait_selector.gd` (`BaitSelector`), built in code by `FishingUI._ready`; no scene changes.
- A **Bait: <name>** button sits in the top bar after Home. It opens a full-screen picker with one card per bait: drawn icon (or `BaitData.icon` if set), name, local name, style tag (ACTIVE / PASSIVE / ACTIVE & PASSIVE FISHING), description, technique hint, and EQUIPPED on the current bait (gold frame).
- Only available in IDLE. The button hides and the menu closes as soon as a cast starts. `FishingController.select_bait()` refuses any change while casting, waiting, at the bite, during the fight or on the result screen, so the bait of a catch is always the bait that was in the water.
- While the menu is open it takes all input: the dim overlay blocks taps on the playfield, and keys do not cast.
- The list comes from `FishingLoadout.available_baits` (`data/equipment/default_loadout.tres`). The earthworm is the default. The selection is kept for the session, because the loadout resource is shared. There is no shop, money, inventory or unlocking.
- The HUD hint shows the bait's `technique_hint` while waiting.

### New BaitData values (group "Technique (0.8)" and the end of "Appeal")

| Value | Meaning |
|---|---|
| `preferred_style` | ACTIVE / PASSIVE / BOTH (menu tag only) |
| `technique_hint`, `icon_color` | Menu text and drawn-icon colour |
| `movement_sensitivity` | Scales every negative movement point (jerky twitches, a disliked retrieve) |
| `retrieve_speed_ideal`, `_tolerance`, `_floor` | Best retrieve speed (0–1 of full). Positive retrieve points drop to `floor` × themselves when the speed is `tolerance` or more off. A disliked retrieve hurts more the faster it is |
| `rhythm_appeal` | Points × `BaitPresentation.consistency`: even gaps between the last 3–4 movements = 1, ragged = 0, a gap over 6 s resets it |
| `stale_penalty`, `stale_start`, `stale_time` | A bait left still too long goes dead: after `stale_start` s still, up to `stale_penalty` points are lost over `stale_time` s |
| `motion_visibility` | A moving, flashing bait keeps its pull over distance: the distance penalty is ÷ (1 + value × liveliness) |

Retrieve speed (FishingConfig): a held REEL IN starts at `retrieve_slow_factor` (0.3) × `retrieve_speed` and reaches full speed after `retrieve_ramp_time` (1.6 s) beyond the twitch tap. Short holds give a slow crawl; a long hold gives a fast retrieve. `BaitPresentation.speed` is the smoothed value.

### The three baits

| | Earthworm (default) | Bread | Artificial Lure |
|---|---|---|---|
| File | `bait_earthworm.tres` | `bait_bread.tres` | `bait_lure.tres` (id `lure`) |
| Style | Active & passive | Passive | Active |
| Base | 38 | 36 | 35 |
| Still | +8, fades after 25 s | +16, fades slowly (45 s, floor 0.5) | −2, plus **stale** up to −24 from 2 s to 12 s still |
| Twitch | +16 at about one every few s; over-twitching goes negative | −10 per twitch energy × sensitivity 1.5 | +10, rhythm +10 |
| Retrieve | +4 at a slow crawl (ideal 0.3), nothing when fast | −18 × 1.5, worse when fast | +32 at ideal 0.7, fades after 12 s non-stop |
| Pause bonus | +10 (2.5 s) | none | +14 (1.5 s) |
| Distance | `motion_visibility` 0.2 | 0 | 0.9 (seen from afar while moving) |
| Species | neutral | Tilapia ×1.1, Wader ×1.15, Armorfish ×0.85 | Armorfish ×1.15 |

Example scores, morning Tilapia at the bait (threshold about 62–66): worm still 62, twitch + pause 72, over-twitched 42. Bread still 74, twitched 52, retrieved 32. Lure still after 20 s 16, steady retrieve 60, retrieve + pause 62. For the Armorfish (threshold about 74–78, same activity): lure retrieve + pause about 94, worm twitch + pause 81, bread still 49.

### Active vs passive

- **Active:** tap to twitch, hold to retrieve (speed by hold length), and pause between movements. It rewards rhythm, a pause right after movement, and the right speed for the bait. Endless reeling is never best (fatigue), and over-twitching scares fish (overwork). A fish close behind a moving bait can start inspecting it, and fish that like movement (`moving_bait_interest` > 0.5) chase a moving bait up to 60% faster (`FishAgent` APPROACHING; `FishPopulation.is_bait_moving`). A Tilapia still can't keep up with a fast retrieve. After a retrieve, reel the lure home and cast again.
- **Passive:** cast and let go. Fish notice, follow, inspect and strike without input, and the float nibbles and the shadows, ripples and bubbles show activity. The bite still needs a fresh press in the hook window. An unattended bite is a missed hook, and the fish is spooked. Still worm and still bread get bites, bread more than the worm. A still lure gets nothing.

### Validation (0.8, `validate_0_8.gd`, headless)

Final run: 49/49 checks, morning (07:00) unless noted. Bites per minute over 8 sessions of 45 s:

| Bait / technique | Bites |
|---|---|
| Worm twitch | 3.9 /min |
| Worm still | 3.5 /min |
| Bread still | 3.4 /min |
| Bread twitched | 1.6 /min |
| Lure active, morning | 0.6 /min (Tilapia) |
| Lure active, evening (18:30) | 0.35 /min (1 Armorfish, 1 Tilapia) |
| Lure still, morning or evening | 0 |

The rates vary a lot from run to run with this few sessions (worm still went from 1.4 to 3.5 per minute between runs). The lure gets far fewer bites than the worm on Tilapia. Its niche is the Armorfish: in every run, the lure was the only bait that got Armorfish bites. Armorfish peak at night, not in the evening, so the evening lure rate is not higher than the morning one (printed as info, not checked). Also checked: selection refused while waiting, at the bite and in the fight; Space with the menu open does not cast; catch record and result screen show the bait used (bread, lure); no press at the bite = missed; the reel in / reel out fight still lands a fish.

### Known limitations (0.8)

- The lure has no spinning visual: the float and line look the same for every bait. Icons are drawn shapes, not art.
- Retrieve speed is set by hold length only; there is no separate speed control.
- The lure's bite rate depends a lot on how many Armorfish are present (population 2, deep water, most active at night). On Tilapia it is about 1/6 of the worm's rate; this needs playtesting.
- Wader Minnows have `detection_radius` 0 (decorative school), so bread's Wader bonus has no effect yet.
- Bait is unlimited; no bait is used up or lost.

### Future: size by spawn location (recommendation, not built)

Sizes now come from `FishData.roll_size_cm(config.get_size_bias(reach))`. They are rolled when fish are gathered or attracted for a cast (`FishPopulation._on_cast_landed` / `_attract`). A location system would add a `FishingSpotZone` resource: an area in lake x/z with its own size-bias list and a species weight. `FishPopulation` would multiply the zone's bias into the reach bias at those same two places, and when respawning (`_respawn`) it would pick spots by zone weight. Keep the reach bias, so long casts still matter.

## Fish diversity & destination menu (1.0.1)

1.0.1 adds 9 new species (12 in total), gives each location its own mix of fish, and moves the trip start into a menu at home: Bapak presses **E at the Fishing Gear** and picks where to go.

### Species

Everything a fish does comes from its `FishData` file in `data/fish/`. Nothing is hard-coded per species. Fight times are from the validation bot (an average of 1–3 fights each), so treat them as relative, not exact.

| Species (id) | Scientific name | Rarity | Size cm | Depth m | Active | Best bait | Fight style | Bot fight |
|---|---|---|---|---|---|---|---|---|
| Nile Tilapia (`ikan_nila`) | *Oreochromis niloticus* | Common | 12–45 | 0.5–2.5 | morning, evening | worm | Balanced (the 1.0 fight) | 6.7 s |
| Mozambique Tilapia (`ikan_mujair`) | *Oreochromis mossambicus* | Common | 10–35 | 0.5–2.5 | day | lure / worm | Darting sprinter: quick bursts, many turns | 11.7 s |
| Silver Barb (`ikan_tawes`) | *Barbonymus gonionotus* | Common | 8–30 | 0.5–2.5 | day | worm | Darting sprinter, big schools | 6.3 s |
| Wader Minnow (`ikan_wader`) | *Rasbora argyrotaenia* | Common | 5–14 | 0.3–1.6 | day | worm | Darting sprinter, tiny: needs the Small Hook | 4.8 s |
| Walking Catfish (`ikan_lele`) | *Clarias batrachus* | Common | 18–50 | 0.8–3.5 | **night** | worm | Bottom digger: heavy, sulks low | 8.7 s |
| Sailfin Pleco (`ikan_sapu_sapu`, added after 1.2) | *Pterygoplichthys pardalis* | Common | 15–50 | 0.6–3.5 | evening, night | bread / worm | Bottom digger: slow and heavy, long sulks | not measured |
| Common Carp (`ikan_mas`) | *Cyprinus carpio* | Uncommon | 20–70 | 1–4 | morning | worm / bread | Bulldog: long steady runs, lots of stamina | 11.3 s |
| Giant Gourami (`ikan_gurame`) | *Osphronemus goramy* | Uncommon | 20–65 | 0.8–3 | day | **bread** | Bulldog: very shy, holds and sulks, few turns | 10.9 s |
| Striped Snakehead (`ikan_gabus`) | *Channa striata* | Uncommon | 22–80 | 0.4–2 | morning, evening | **lure** | Ambush brawler: still, then explosive surges | 12.4 s |
| Pangasius Catfish (`ikan_patin`) | *Pangasianodon hypophthalmus* | Uncommon | 30–100 | **2.5–6** | evening, night | lure / worm | Long runner: long fast runs | 17.0 s |
| Baung Catfish (`ikan_baung`) | *Hemibagrus nemurus* | Uncommon | 20–60 | 1–4.5 | evening, night | worm | Bottom digger, but faster and stronger than Lele | 11.3 s |
| Giant Snakehead (`ikan_toman`) | *Channa micropeltes* | Rare | 35–110 | 1.2–4.5 | morning, evening | **lure** | Powerhouse: strong surges and runs | 16.0 s |
| Ancient Armorfish (`lapisbaja_purba`) | (legendary) | Legendary | 70–190 | 2.5–6 | evening, night | lure | Powerhouse (the 1.0 fight, unchanged) | 17.8 s |

All species are catchable. Wader Minnow was background-only in 1.0. It now has spawn weight 20, difficulty 0.04 and its own bait taste, but at 5–14 cm it mostly falls off the Medium Hook, so it really wants the Small Hook.

### New `FishData` values

- **Identity & habitat (1.0.1):**
  - `scientific_name`, `family`, `habitat`, `habitat_tags`. Not shown in-game yet; this is the data a future encyclopedia will read.
  - `preferred_depth` (metres, x..y) and `depth_affinity` (0 = depth doesn't matter, 1 = only spawns there).
- **Fight style (1.0.1):** `fight_style` is a label (Balanced, Long runner, Bulldog, Bottom digger, Darting sprinter, Ambush brawler, Powerhouse). The fight itself is shaped by multipliers (1 = the 1.0 fight) that `FishingController._update_reeling` applies on top of the shared fight model:

  | Value | What it changes |
  |---|---|
  | `fight_stamina` | how slowly the fish tires (stamina drain ÷ this) |
  | `run_frequency`, `run_length`, `run_speed` | how often it runs, how long, how fast it pulls sideways |
  | `turn_frequency` | how often it switches sides |
  | `holding_pull` | the steady pull when it is not running |
  | `sulk_length` | how long the "sulk" phase lasts |
  | `surge_power` | strength of sudden surges |

  Nile Tilapia and Ancient Armorfish keep all multipliers at 1, so they fight exactly as in 1.0.
- Older values still matter: size range and weight formula, `caution`, `bait_type_appeal` (worm, bread, live, lure, small fish), `moving_bait_interest`, speed/burst/acceleration, `swim_height`, `schooling`, `activity_by_period`, `difficulty`.
- `FishData.load_all("res://data/fish")` returns every species, sorted by name.

### Models

- **Mujair, Lele and Sapu-sapu are textured Blender models** (3,270–3,611 vertices plus lower-detail versions, one 2048×1024 texture set each). See [tools/fish_builder/README.md](tools/fish_builder/README.md). The rest of this section is about the procedural fish.
- Every other species has its own procedural mesh: `assets/models/fish/<id>.res` and `scenes/fishing/fish/<id>.tscn`. The meshes are built by `scripts/fishing/fish_species_meshes.gd` (new species) and `fish_mesh_builder.gd` (Nila, Wader, Armorfish).
- Each species has its own body profile, fins, tail, head, and colours and pattern (bars, band, mottling, scale style):
  - Lele and Baung have barbels; Gurame has thread-like pelvic fins.
  - Toman has teeth and a dark band.
  - Gabus and Toman have long snakehead bodies with long fins.
  - Patin has a shark-like body.
  - Mas has a deep, golden body.
- 936–2,536 vertices each (Armorfish 4,715). The shared fish shaders are reused; only material parameters differ per species.
- **Rebuild after editing a shape:** open `tools/rebuild_fish_meshes.gd` in the Script editor and use File → Run (Ctrl+Shift+X). It keeps hand-edited materials (`assets/materials/fish/`) unless `OVERWRITE_MATERIALS` is on.

### Adding a species

1. **Data:** duplicate a file in `data/fish/` (pick one with a similar fight), give it a new `id` and names, and set its values in the Inspector.
2. **Model:** add a build function and a `material_defs` entry for the id in `scripts/fishing/fish_species_meshes.gd`, add the id to its species list, and run the rebuild tool. It writes `assets/models/fish/<id>.res` and `scenes/fishing/fish/<id>.tscn`. Set that scene as the species' `model_scene`, and `model_length_cm` to the model's length.
3. **Location:** add a `LocationFish` entry to the location's `fish_distribution` with `fish` = the new species, a `spawn_weight`, and `use_species_depth` on. Optionally add it to hotspot multipliers. It then spawns, bites, and appears in the destination and L menu cards (the species count updates by itself).

No script needs changing for a species that uses the existing fight styles and bait types.

### Location distribution

Each location lists its fish in `fish_distribution` (`LocationFish`). New in 1.0.1: `use_species_depth` makes an entry use the species' own `preferred_depth` / `depth_affinity` instead of the location entry's.

| Jambidan Lake | weight | Forest River | weight |
|---|---|---|---|
| Nila | 85 | Nila | 40 |
| Mujair | 55 | Tawes | 45 (×1.3 population) |
| Tawes | 30 (×0.8 population) | Wader | 30 |
| Mas | 26 | Baung | 28 |
| Lele | 26 | Lele | 14 |
| Gabus | 14 | Patin | 14 |
| Gurame | 12 | Gabus | 12 |
| Patin | 9 | Armorfish | 8 |
| Wader | 8 | **Toman** | 7 (rare) |
| Armorfish | 6 | Sapu-sapu | 12 |
| Sapu-sapu | 10 | | |

- **Only Jambidan:** Mujair, Mas, Gurame (still, warm pond water).
- **Only Forest River:** Baung, Toman (river fish).
- **Hotspots** multiply spawn weight per species and size:
  - Jambidan Lily Pad Shade: Gabus ×1.9, Gurame ×1.7, Patin ×0.5.
  - Jambidan Deep Edge: Patin ×1.8, Armorfish ×1.6.
  - River Deep Pool: Patin ×2.0, Armorfish ×2.4, Baung ×1.6, Toman ×1.5.
  - River Fig Root Shade: Gabus ×2.0, Toman ×1.7.
  - River Boulder Seam: Wader ×2.5, Tawes ×1.9.
- Measured bite share over the whole water, all times of day:

  | Location | Bite share |
  |---|---|
  | Jambidan | Nila 33%, Mujair 17%, Lele 11%, Mas 10%, Tawes 8%, Patin 7%, Armorfish 5%, Gabus 4%, Gurame 4%, Wader 2% |
  | Forest River | Baung 19%, Nila 19%, Tawes 19%, Lele 9%, Wader 9%, Patin 8%, Gabus 7%, Armorfish 5%, Toman 5% |

  A bite is never guaranteed: caution, bait appeal, time of day and hook size all still apply.
- **Fish budget:** `FishPopulation` caps the fish in the water at `max_fish` (42), or `max_fish_low_quality` (28) when adaptive quality drops. With 9–10 species each count is scaled down together (`_budget_scale`), so the mix stays in proportion.

### Destination menu at home

- **Open:** walk to the Fishing Gear by the house entrance and press **E** (mobile: the interact button). Bapak stands still and the info box hides.
- **Cards** (the same `LocationCard` as the in-game L menu):
  - a preview picture, the name, the description, water type, current and clarity, depth, temperature;
  - the number of catchable species with their names, and the number of fishing spots.
- **Status line:**
  - Jambidan Lake and Forest River: "Tap to go fishing [1]" / "[2]".
  - Forgotten Lake: greyed out, "COMING SOON - Not surveyed yet - coming later", and it cannot be chosen.
- **Choose:** click / tap a card, or press 1–9. The trip starts only after a choice.
- **Close:** Cancel ("Cancel - stay home"), Esc, or click/tap outside the panel. Bapak can walk again.
- The cards wrap into as many columns as fit, and the panel scrolls on small or portrait screens.
- **Loadout:** bait, rod and hook are kept per session (`FishingSite.session_loadout`): home → any destination, and L-menu travel. The in-game L menu still works and uses the same `FishingSite.can_visit` / `start_trip` path, so there is only one travel path.
- **Files:**
  - `scripts/interactions/fishing_trip_interaction.gd` (`FishingTripInteraction` on `House/Entrance/FishingGear/GoFishingInteraction`).
  - `scripts/ui/fishing_destination_panel.gd` + `scenes/ui/fishing_destination_panel.tscn`.
  - `scripts/fishing/ui/location_card.gd`.
  - `FishingLocation.preview_image` (`assets/ui/locations/*_preview.jpg`).

### Catch records (version 4)

- Each record now also stores `species_name` (the display name at catch time) next to the fields it already had:
  - `species_id`, `size_cm`, `weight_kg`, `rarity`;
  - `location_id`, `hotspot_id`;
  - `bait_id`, `rod_id`, `hook_id`, and the time.
- Older files (version 1–3) still load; a missing `species_name` is filled in from the species id.

### Performance

- Fish far from the camera (over 9 m, `far_steer_distance`) update their schooling and separation every 4 frames (`far_steer_interval`) instead of every frame.
- Fish models are not drawn past 32 m. A hooked or caught fish is always drawn.
- Separation and schooling checks skip far pairs early (squared distance).
- Meshes stay between 1–2.5k vertices, and the shaders are shared.
- **Measured on the desktop only:**
  - Fish in the water: 42 (about 32 visible).
  - Surface draw calls: Jambidan 1,678 (1.0: 1,687), Forest River 806 (1.0: 876).
- **Not measured on the POCO X7 Pro or the Advan Tab VX yet.** The 60 / 30 FPS targets still need checking on the devices.

### Measured (`validate_1_0_1.gd`, windowed, 60/60)

- **Fish:**
  - 12 species, each with its own mesh; the closest silhouettes are Mas/Patin.
  - 12 different size ranges, 7 fight styles, caution 54–78.
  - The closest behaviour pair is Tawes/Wader.
  - Every species can be tempted by some bait. The best baits: worm for 6 species, lure for 5, bread for 1.
- **Catching:** every species was hooked, fought and landed in each location. Records and the catch screen show the right species.
- **Spawning:**
  - Depth: Patin spawns about 0.5–1.3 m deeper than shallow-water fish.
  - Hotspots: Lily Pad / Fig Root draw Gabus, Deep Edge / Deep Pool draw Patin and bigger Mas / Patin.
  - Time of day: Lele 19–28% of bites at night vs 3% in the morning.
  - Rare fish: 5% of bites (Jambidan) and 10% (Forest River).
- **Locations:** the bite mix differs between the two locations by 45%.
- **Records:** v1 and v3 files load.
- **Home menu:**
  - E opens it, and nothing starts before a choice.
  - Forgotten Lake is blocked. Cancel closes it, and so does Esc after reopening.
  - Clicking Forest River and pressing 1 for Jambidan both load the place.
  - The loadout is kept; the L menu still travels.
  - The menu fits 1280×720, 1600×720 (20:9 phone), 720×1440 (portrait) and 1024×768 (4:3 tablet).

### Known limitations (1.0.1)

- No device measurements yet (see Performance).
- Wader Minnow mostly falls off the Medium Hook. That's on purpose, but nothing in the game tells the player to switch to the Small Hook.
- Striped and Giant Snakehead have similar shapes. Toman is bigger, darker, banded and toothed.
- Worm is the best bait for half the species; bread only clearly wins for Gurame.
- The fish budget means each species has only 2–13 fish in the water at once.
- The menu previews are static renders, not live views.
- `scripts/interactions/scene_change_interaction.gd` is no longer used by any scene; it is kept as a generic "walk through to another scene" interaction.
- The encyclopedia fields (scientific name, family, habitat) are stored but not shown anywhere yet.

## Locations (1.0)

There are now several places to fish. One shared fishing scene (`scenes/fishing/fishing_spot.tscn`) holds all the fishing systems: controller, fish AI, rod, cameras, UI, audio and day/night. A **location** says what is different about one place: the scenery, the water, which fish live there and where they gather. Changing location reloads the shared scene with a different location. Casting, bait, rods and hooks, bites, the fight, the cameras and the catch screen work exactly as before at every location.

| Location | Status | In short |
|---|---|---|
| **Jambidan Lake** (Danau Jambidan) | Playable (default) | The 0.9.2 jetty lake, unchanged. Murky, still, warm; deeper the further out you cast. |
| **Forest River** (Sungai Hutan) | Playable (new) | A slow tropical river through forest. Clearer, cooler, with a gentle current. Shallow gravel run in front, a deep pool mid-river, an overhanging fig on the far bank, a boulder seam. |
| **Forgotten Lake** (Danau yang Terlupakan) | Shown as "Not surveyed yet - coming later" | Data only, with no scenery. It is there to show that the menu and the catalog handle more locations. |

### Architecture

```
data/locations/location_catalog.tres   LocationCatalog: the list of locations + the default
 ├─ jambidan_lake.tres                 FishingLocation
 ├─ forest_river.tres                  FishingLocation ──► forest_river_depth.tres (WaterDepthProfile)
 └─ forgotten_lake.tres                FishingLocation (available = false)

FishingLocation ─┬─ environment_scene ──► scenes/locations/<id>/<id>_environment.tscn (LocationEnvironment)
                 ├─ water_depth_profile (WaterDepthProfile)
                 ├─ available_fish[]    (LocationFish → FishData)
                 └─ hotspot_definitions[] (FishingHotspot)

fishing_spot.tscn
 ├─ FishingController, FishPopulation, UnderwaterEnvironment, FishingRig, CameraDirector, UI, Audio, DayNightLighting …
 └─ FishingSite  (last child)  ──► applies the location, instances the environment scene as its child "Environment"
```

- **`FishingSite`** (`scripts/fishing/location/fishing_site.gd`) is the last node of the shared scene. It runs in `_enter_tree`, before any other node's `_ready`. It picks the location: the catalog's choice (`LocationCatalog.selected_id`), otherwise its own `location` export (Jambidan). Then it:
  - gives the fish population and the controller the location's species, areas and itself (`site`). They ask it for spawn spots, bite weights, hotspot effects and the current.
  - writes the depth profile and the hotspot dents into `UnderwaterEnvironment`, which then builds the lake bed, plants and rocks as before.
  - applies the atmosphere (sky / fog environment, sun and ambient tints, underwater fog from clarity, ambience sound, the fish-shadow look).
  - instances the location's environment scene. It moves the angler (`FishingRig`) to the scene's `AnglerSpot` and hands the scene's solid objects to the camera, its boulders to the fish avoidance and the current to the water shader.
  - adds `HotspotCues`, the signs on the water.
- **`LocationEnvironment`** (`scripts/fishing/location/location_environment.gd`) is the root of an environment scene. It holds the scenery only, with no fishing logic. Its exports:

  | Export | Meaning |
  |---|---|
  | `angler_spot` | Marker3D where the angler stands and looks out (its −Z is the casting direction) |
  | `solid_objects` | Nodes the cameras must not look through (the jetty, the ledge). Nodes in the group `fishing_solid` count too |
  | `lily_pad_parent` | Node whose children are lily pads, for the underwater pad shadows (optional) |
  | `underwater_overrides` | Dictionary of `UnderwaterEnvironment` properties to set for this place: plant counts, materials, water size, the clear lane |
  | `water_surfaces` | Water meshes that get the current's `flow` |
  | `obstacles` | Boulders in the water as `Vector4(x, z, radius, top height)`: fish swim round them |

  `LocationEnvironment.is_low_quality()` is true on mobile devices with a small screen (or when `quality_override` = 1). Scenery scripts use it to thin out vegetation.
- **No location state is kept anywhere else.** `LocationCatalog.selected_id` (static) remembers the choice for the session. Bait, rod and hook are carried across the reload. Nothing is saved to disk except catch records.
- **Travel:** the location button in the top bar opens the location menu, and choosing a card calls `FishingSite.travel_to(id)`. That sets the choice, keeps the loadout and reloads `fishing_spot.tscn`. Travel is allowed only while the line is in (state IDLE).

### Location resource properties (`FishingLocation`, `scripts/fishing/location/fishing_location.gd`)

| Property | Meaning |
|---|---|
| `location_id` | Unique id, saved in catch records (`jambidan_lake`, `forest_river`) |
| `display_name`, `local_name`, `description` | Shown on the location card and the top-bar button |
| `available`, `unavailable_text` | An unavailable location is shown, greyed out, with this text |
| `environment_type` | LAKE, RIVER, POND, RESERVOIR, SWAMP, ESTUARY (label; RIVER also implies a current) |
| `environment_scene` | The scenery scene (root `LocationEnvironment`) |
| `water_depth_profile` | `WaterDepthProfile`, the shape of the bed (below) |
| `water_clarity` | 0 murky … 1 clear. 0.5 = Jambidan = the 0.9.2 values (see Environmental modifiers) |
| `water_temperature` | °C, shown on the card (informational for now) |
| `water_current_strength`, `current_direction` | 0..1 and an x/z direction. 0 = still water |
| `available_fish` | `LocationFish` entries (Fish distribution, below) |
| `time_modifiers` | Activity of all fish here per period [morning, afternoon, evening, night], on top of each species' own times |
| `deep_bias_by_cast_distance` | true = the 0.9.2 rule "the farther the cast, the more deep fish". A river turns it off: depth is set by the bed shape instead |
| `hotspot_definitions` | `FishingHotspot` entries (below) |
| `swim_area_min/max`, `fishing_area_min/max` | x/z rectangles where fish swim and where the bait may land |
| `world_environment`, `underwater_look` | Optional own sky / fog and underwater look. Empty = the shared scene's |
| `sun_energy_scale`, `sun_tint`, `ambient_energy_scale`, `sky_tint` | Multiply the day/night lighting (the forest canopy dims and greens the light) |
| `ambience_sound` / `ambience_preset`, `ambience_volume_db` | Ambience loop. `ambience_preset` `lake` or `river` uses the built-in placeholder sound |
| `period_messages` | The 4 time-of-day messages ("The river is cool and quiet…"); empty = the default ones |
| `current_drift_speed`, `current_drift_max`, `current_fight_bonus` | What the current does (Environmental modifiers) |

**`WaterDepthProfile`** (`water_depth_profile.gd`): the area and cell size of the bed mesh; `shallow_depth` at `shallow_z` going to `deep_depth` at `deep_z`, or an optional `depth_curve` between `curve_z_start` and `curve_z_end` (the river uses it for a gravel run → pool → far shallows). Also `noise_amplitude`, `detail_amplitude`, `min_depth`, `bed_floor`, `edge_blend`, `random_seed`, and `deep_zone` (z band where deep-water species prefer to swim, far / near). `describe()` gives the "0.3 – 4.0 m" text on the card.

### Fish distribution configuration (`LocationFish`, `location_fish.gd`)

Each entry in `available_fish` takes one `FishData` (the species data itself is unchanged) and says how it lives here:

| Property | Meaning |
|---|---|
| `spawn_weight` | Bite weight here. −1 = the species' own `spawn_weight`. 0 = lives here but never bites (the wader) |
| `population_multiplier` | × the number of fish of this species in the water |
| `size_class_bias` | × the species' size-class weights (Small, Medium, Large, Trophy). Empty = unchanged |
| `preferred_depth`, `depth_affinity` | Depth range in metres, and how strictly the species keeps to it (0 = anywhere … 1 = strictly). Affects where fish spawn and swim and how likely a bite is at a bait outside the range |
| `activity_by_period` | Extra activity [morning, afternoon, evening, night] for this species here |

How it adds up for a bite: weight = `spawn_weight` × (cast-distance deep bias, if on) × depth factor at the bait × hotspot multiplier × location time modifier × species-here time modifier, on top of the species' own time-of-day rules (FISHING_TIME_AND_SPECIES.md). The fish AI's appeal, notice and strike rules, and the bait/technique effects, are unchanged on top of this.

Current values:

| | Jambidan Lake | Forest River |
|---|---|---|
| Tilapia | weight 85 | weight 60, population ×0.8, smaller sizes, 0.6–2.2 m (affinity 0.55), most active morning/afternoon |
| Armorfish | weight 12 | weight 16, population ×1.5, bigger sizes, 2.4–5 m (affinity 0.8), most active evening/night |
| Wader (ambient) | 0 | 0, population ×1.4, 0.3–1.6 m |

### Hotspot configuration (`FishingHotspot`, `fishing_hotspot.gd`)

A hotspot is a round area in a location where fish gather. **It never guarantees a bite:** it adds some appeal, draws fish towards it and shifts which species and sizes bite. The bait, technique and hook set still decide.

| Property | Meaning |
|---|---|
| `hotspot_id`, `display_name`, `description` | Id saved in catch records (`deep_pool`); the name appears on the catch screen ("Forest River - Deep Pool") |
| `center`, `radius` | x/z centre and radius in metres. Influence is 1 at the centre (out to 35% of the radius) and fades smoothly to 0 at the radius |
| `depth_offset` | Metres the bed is dug deeper at the centre (a pool), 0 = none |
| `species_multipliers` | `{species_id: ×}` on the bite weight inside the hotspot (e.g. `lapisbaja_purba: 2.4`, `ikan_nila: 0.6`) |
| `appeal_points` | Extra appeal for a bait at the centre, scaled by influence, strength and the species multiplier (capped). Default 4; a fish still needs its normal caution threshold from bait, technique and other appeal |
| `attraction` | Chance that a fish picks a swim spot inside the hotspot |
| `gather_bonus` | Extra chance that a fish comes to look at a bait that lands inside |
| `size_class_bias` | × size-class weights for fish caught here |
| `activity_by_period` | Hotspot strength per period [morning, afternoon, evening, night] |
| `cues` | Flags: Ripples, Bubbles, Vegetation (the scenery provides it), Fish movement |
| `cue_rate` | How often signs appear. The real rate also rises with the time-of-day strength and with how many fish are actually nearby |

**Natural cues** (`HotspotCues`): soft ripple rings, a few rising bubbles and now and then a fish rolling with a small plip. They are small, not markers or UI, and they come more often when the hotspot is active and fish are near. Vegetation cues are the scenery itself: lily pads, the fig roots, the reeds.

Current hotspots:

| Location | Hotspot | Where | Favours | Best time |
|---|---|---|---|---|
| Jambidan | Lily Pad Shade | Lily pads right of the jetty | Tilapia ×1.5 | Morning |
| Jambidan | Deep Edge | Far left, deep water | Armorfish ×1.6, bigger sizes | Evening / night |
| Forest River | Deep Pool | Mid-river, 4 m deep | Armorfish ×2.4, bigger sizes | Evening / night |
| Forest River | Fig Roots | Under the fig on the far left bank | Tilapia ×1.7 | Afternoon |
| Forest River | Boulder Seam | Behind the boulder, right | Tilapia ×1.3 (and the waders) | Morning |

### Environmental modifiers

| Modifier | Where it comes from | What it does |
|---|---|---|
| Depth | `water_depth_profile` + hotspot `depth_offset` | Shape of the bed, so where each species swims (`preferred_depth`), how deep the bait sinks and where the deep pool is |
| Clarity | `water_clarity` (0.5 = 0.9.2) | Underwater fog density lerp 0.16 → 0.04; fish detection range × lerp 0.8 → 1.2 (fish see the bait from further); caution (+ strike threshold) (clarity − 0.5) × 12, so clear water makes fish a little warier; fish shadows from above stronger and visible deeper (strength 0.24 → 0.44, max depth 1.6 → 3.6 m) |
| Current | `water_current_strength`, `current_direction` | A resting bait drifts downstream (`current_drift_speed` × strength, at most `current_drift_max` m from where it landed); the water surface and current lines flow; a hooked fish pulls a little harder (strength + `current_fight_bonus` × current) |
| Light / atmosphere | sun / ambient / sky tints, `world_environment` | Forest River: shaded, greener light (sun ×0.82, ambient ×1.12), a misty river sky |
| Ambience | `ambience_preset` / `ambience_sound` | River: running water and forest birds and insects (placeholder) instead of the lake sound |
| Fish activity | `time_modifiers`, `activity_by_period` (species and hotspot) | When fish are active here; the hotspot cues and the bite weights follow it |
| Temperature | `water_temperature` | Shown on the card only (no gameplay effect yet) |

Jambidan has clarity 0.5, current 0 and all multipliers at 1. With these neutral values every formula gives exactly the 0.9.2 numbers, so the lake plays as before. Outside its hotspots the bite weights are identical to 0.9.2 (checked by `validate_1_0.gd`).

### Location menu

- **Open:** the location button in the top bar (it shows the current place's name), or **L**. Only between casts. It closes the bait and gear menus.
- **Cards:** name and local name, type, current and clarity, depth range, water temperature, the fish there, the number of fishing spots and a description. The current place says "YOU ARE HERE"; an unavailable place is greyed out with its text.
- **Choose:** click / tap a card, or press 1–9. **Close:** Done, tap outside, or Esc / Space / Enter.
- The cards wrap into as many columns as fit, and the panel scrolls on small or portrait screens.
- No costs, unlocks or travel time.

### Catch records

Each record also stores `location_id` and `hotspot_id` (empty when not caught in a hotspot). File version 3 (4 since 1.0.1, which adds `species_name`). Older records (version 1 and 2) load as `jambidan_lake` with no hotspot, since that was the only place there was. The catch screen shows the place under the fish ("Forest River - Deep Pool").

### Adding a new location

1. **Scenery:** create `scenes/locations/<id>/<id>_environment.tscn` with a `Node3D` root and attach `scripts/fishing/location/location_environment.gd`. Add:
   - A `Marker3D` named `AnglerSpot` where the angler stands, facing −Z to the water. Assign it to `angler_spot`. The water surface is y = 0 and fish swim at negative z in front of the angler.
   - The water surface mesh (use `lake_water.gdshader` or a copy of `assets/materials/river_water_material.tres`). Add it to `water_surfaces`.
   - Banks, props and plants. Put anything the camera must not pass through in `solid_objects` or the group `fishing_solid`. Add boulders in the water to `obstacles`.
   - Optionally, `underwater_overrides` for the underwater plants and materials, using the keys from `forest_river_environment.tscn`.
   You can open and edit this scene on its own in the editor.
2. **Depth:** create a `WaterDepthProfile` resource (`forest_river_depth.tres` is an example) so that its area covers the water.
3. **Location:** create a `FishingLocation` resource in `data/locations/` (duplicate `forest_river.tres`). Set the id and names, the environment scene, the depth profile, clarity, temperature and current, the fish entries, hotspots, swim / fishing areas and atmosphere.
4. **Catalog:** add it to `locations` in `data/locations/location_catalog.tres`. It appears in the location menu at once. Leave `available` off and the scene empty to show it as "coming later".
5. **Check:** start the game, press L, travel there, and cast into each hotspot. If the bait lands on land or fish swim through banks, adjust the areas. If the bed does not match the scenery, adjust the depth profile.

No script needs changing for a new location, as long as it uses the existing species, cues and preset ambiences.

### Measured (`validate_1_0.gd`, windowed, 70/70)

- **Jambidan unchanged:** the lake bed matches the 0.9.2 formula; the bite weights outside hotspots equal 0.9.2.
- **Forest River depths:** gravel run 1.2 m, deep pool 4.0 m, far shallows 0.7 m.
- **Fish:** the river holds 10 tilapia, 5 armorfish and 24 waders (lake: 12 / 4 / 17). Armorfish swim 3.2 m deep on average (395/400 samples deeper than 2.2 m); tilapia 2.1 m.
- **Armorfish share of bites in the evening:** 74% in the pool, 8% on the run, 3% at the seam.
- **Sizes:** river tilapia mean class 1.65 (lake 1.86); pool armorfish 2.75 (lake 2.17).
- **Pool activity:** ×3.1 at night against ×2.0 in the morning.
- **Hotspot appeal:** +4.2 for armorfish and +1.7 for tilapia in the pool; 0 outside. Bites are still decided by the appeal rules.
- **Current:** the bait drifted 0.30 m in 3 s; fight strength 0.600 → 0.645.
- **Fight and records:** the first-person fight camera works at the river. The catch record has `forest_river` / `deep_pool`, and the result screen shows "Forest River - Deep Pool". Legacy v1 / v2 records load as `jambidan_lake`.
- **Menu and travel:** the menu and top bar fit at 1280×720, 1600×720, 720×1440 and 1024×768. Travel works both ways, and bait, rod and hook carry over.
- **Draw calls (desktop, same view):** Jambidan ~1690, Forest River ~880 at most.

### Known limitations (1.0)

- Water temperature is only shown on the card; it has no gameplay effect yet.
- No quality setting in a menu. Low quality (fewer plants, ×0.55) is chosen automatically on small mobile screens. Real-device FPS on the POCO X7 Pro and Advan Tab VX has not been measured yet; only desktop draw calls and primitives were compared.
- `fishing_spot.tscn` shows no scenery in the editor any more (it is loaded at runtime). To edit scenery, open `scenes/locations/<id>/…_environment.tscn`.
- Starting from the house always enters the last location chosen this session (Jambidan after a restart).
- The river scenery is procedural placeholder art (rocks, foliage MultiMeshes, a canopy backdrop). The pool rim looks a bit hard from some angles.
- The current only drifts a resting bait and adds a little fight strength. Fish are not pushed downstream.
- Closing the game straight after loading can print "4 ObjectDB instances were leaked" (two ambience playbacks). The 0.9.2 scene does the same: the audio server just needs a few more frames, and it does not happen in play.

## First-person fight (0.9.2)

The fight is now seen through the angler's own eyes. Camera order: under water at the bait and the bite (Bait focus / Fish focus, unchanged) → **cut** to first person on the hook → **cut** to the catch camera on a catch.

### Camera (`FishingCameraDirector`, group "First-person fight (0.9.2)")
- New shot **First person** (`Shot.FIGHT_POV`). It uses the jetty eye camera itself (`FishingRig/FishingCamera`), the camera the rod is mounted on. The old fight camera was an underwater fish shot plus a side-of-rod shot (Rod focus) that stood about 1.5 m to the side of the rod. Now the camera is where the angler's head is and the rod is held from it.
- On the cut, the eye turns at once so the fish is just above the middle (`pov_fish_above_center` 4°). After that the view stays still while the fish is inside a dead zone: `pov_dead_zone_degrees` 16° across, never more than half the frame on narrow screens, and `pov_pitch_dead_zone` 7° up and down. Only when the fish leaves the dead zone does the view turn, at no more than `pov_turn_speed` (40°/s) with a soft start and stop (`pov_turn_response`).
- Pitch stays inside `pov_pitch_limits` (−36°..−5°) and the view never rolls, so the horizon is always level.
- **View button** during a fight: swaps first person and the underwater fish shot (an instant cut). The button reads "View: First person" or "View: Underwater"; the casting preference is not changed.
- From the underwater view, dangerous tension now cuts up to first person (where the bent rod is in view) instead of the side-of-rod shot. It cuts back down once the line is safe. With `fight_first_person` on, Rod focus is no longer used; turn it off to get the 0.9.1 behaviour back.
- The eye goes back to its casting pose when the next cast starts (IDLE).
- The controller remembers the rest rod-tip point at the hook (`_fight_origin`). The fish, line and catch point are measured from it, so turning the view (and with it the rod) never moves the fish.

### Rod and hands (`FishingRod`, group "First-person fight (0.9.2)")
- In a fight the rod is held up in front of the eye: `fight_offset` (0.06, 0.36, −0.05) in eye space and `fight_pitch_degrees` −12. This happens in the same frame as the cut. The reel and hands sit in the right of the view, above the REEL IN button.
- **Hands:** simple capsules built in code (`show_hands`, `skin_color`, `sleeve_color`).
  - One fist grips the handle behind the reel foot, with the thumb on top and the forearm and sleeve leading off the bottom of the screen.
  - The other hand holds the crank knob and follows it round.
  - No shadows; a dozen low-poly meshes.
- **Sweep = steering:** the controller's `rod_sweep` (−1..1) follows the steering input (A / D, < >) at `rod_sweep_speed` 4/s. It comes back to 0 at `rod_return_speed` 3/s when the input is let go.
  - `_update_steering` reads `rod_sweep`, not the raw input. It is updated before the fight logic each frame, so the steering power is exactly the sweep of the rod on screen.
  - The rod turns `sweep_degrees` 24° and rolls `sweep_roll_degrees` 10° with it.
- **Lift:** the rod goes up `lift_up_degrees` 9° while reeling in and down `lift_down_degrees` 12° toward the fish while giving line. This follows the existing REEL IN / REEL OUT input; there is no separate up / down input.
- **Bend:** the bend with tension is unchanged. New: the tip also bends sideways toward the line (`side_bend_degrees` 28°, more under tension), from `get_line_side_pull()`.
- The line still runs from the tip node, so it stays attached through every sweep, lift and bend.

### Lateral runs (`FishingConfig`, group "First-person fight (0.9.2)")
- A new run sometimes goes the same way as the last one (a second burst, `run_repeat_chance` 0.3). Otherwise it picks a side that favours open water, away from how far the fish already is off the line (`run_open_water_bias` 0.3).
- Together with the 0.9.1 mid-run turns, runs are neither a coin flip nor a left-right swing. Measured: 52% right, 53% same side as the last run.
- Strong fish may get further sideways: `run_side_limit` (0.3, 0.45) × line out, by strength. It used to be a fixed 0.3.
- Wake: a hooked fish running within `wake_max_depth` (1.6 m) of the surface leaves rings every `wake_interval` (~0.3 s). The water is too murky to see the fish itself from the jetty unless it is near the top, so this shows the run in first person.

### Breaches
- Same jump system as 0.6.1. The base `jump_rate` went from 0.06 to 0.08 so a short tilapia fight has a fair chance of one leap.
- Leaps go mostly across the view, the way the fish is running (`jump_across_view` 0.7), so the arc reads clearly in first person. Before, the direction was random within ±40° of its heading.
- A fish already close under the surface (< 0.4 m) leaps sooner and 20% lower.
- A ring on the water marks where it is coming up.
- The splash (droplets + crown) on leaving and on landing is unchanged and on the visible layer.
- A jump never frees the fish by itself: the tension spike, the hook throw roll and the line rules decide that.

### Measured (`validate_0_9_2.gd`, windowed, 34/34)
- **Fights** (same bot as 0.9.1):
  - Tilapia 30 cm, Basic Rod: 12.9 s (13.3 in 0.9.1).
  - Armorfish 150 cm, Large Hook: Basic 49.2 s, Strong 32.0 s, Flexible 61.3 s.
  - Armorfish with the Small Hook lands 40%.
  - Steering keeps it more in line: mean 0.05 m off the line, against 0.22 m unsteered.
  - Holding REEL IN still snaps the line 8/8.
- **Sideways range:** armorfish up to 1.67 m, tilapia 0.64 m.
- **Camera:**
  - The hook cuts to the eye camera (0.7 m behind the grip); the old side camera stood 17 m away from it.
  - Pitch −10°, no roll; the eye turns at most 0.1° per frame.
  - Every change is a cut: First person, Fish focus, First person, Catch camera.
- **Screen:** at 16:9, 4:3 and 20:9 the hands are in the lower right, and the rod tip and the line's water entry are on screen.
- **Rod:**
  - The tip moves about 100–150 px with the sweep and is back at rest about 0.33 s after the input is let go.
  - Bend 0.40 → 0.84 with tension.
  - Lift +9° reeling in, −11° giving line.
- **Leap:** 49 frames in the air, all on screen, 2 splashes; still hooked and back under water afterwards.
- **Line:** no gap at the tip, float or hook in 1670 frames.

### Known limitations (0.9.2)
- From the jetty a small fish 10+ m out is only a few pixels tall even in the air. Runs mostly show through the line, the float, the wake rings and the rod. Whether that is enough needs playtesting.
- The hands are simple capsules (no fingers or animation), meant as placeholders for real first-person arm models.
- At 16:9 the fight HUD covers the reel a little; the hands stay clear.
- There is no separate up / down rod input; the rod's height comes from REEL IN / REEL OUT.

## Visual & fight polish (0.9.1)

### Fishing line
- With a real (AI) fish on, the line runs straight from the rod tip to the fish's mouth. The float is moved to where that line crosses the water (`FishingController.get_line_entry_point()`), so the surface line (`FishingLine`: rod tip → float) and the underwater line (`FishingBait`: float → hook / mouth) form one angled line. It follows the rod tip, the fish's sideways runs and the reeling. Before a bite, the hook still hangs straight below the float, as a float rig does.
- The hooked fish is now anchored to the controller's fight point (`get_fish_line_point()`) instead of the float, so moving the float does not feed back into the fish.
- The underwater line sags a little on a slack line and is straight under tension. Both lines draw after the fish and the controller have moved (`process_priority` 10), so they never lag a frame (measured gap 0 m).

### Bait visuals
- `FishingBait` builds all three models once: the earthworm on the hook, a piece of bread (soft lumps with a crust bit) on the hook, and a crankbait lure with its own treble hook (the plain hook is hidden). `show_bait()` picks one by `BaitData.bait_type`. It runs at start, on `bait_changed` and at every cast, and the model then stays for the whole cast, bite and fight. The lure wobbles harder while it is retrieved. Appeal and bites are unchanged.

### Fight behaviour (FishingConfig "Fight behaviour (0.9.1)")
- **Phases:** active phases (`fight_active_time` 5–9 s, longer for strong fish) alternate with sulks (`fight_sulk_time` 1.5–3.5 s, shorter for strong fish, longer when tired). While sulking, runs are ×0.3, surges ×0.6 and the resting pull ×0.8. While active, runs are ×1.2, so the average stays about the 0.9 rate. Signal `fight_phase_changed`, query `is_fish_sulking()`.
- **Runs:** sideways run speed × lerp(0.8, 1.8, fish strength). A run can reverse at any moment (`run_turn_rate` 0.6/s × strength; signal `fish_turned`).
- **Steering:** against a run, it brakes the sideways speed by `steer_run_brake` × power (0.4, max 85%) instead of cancelling it. Off a run, it pulls the fish back in line as before. A steered running fish may cut back the other way (`steer_turn_chance` 0.8/s × strength), so the player has to re-steer.
- **Motion (FishAgent, visual only):** the fish leads its run sideways and dives on runs and sulks (deeper for strong fish, never below the lake bed + half a body). It rises when tired and in the last meters. Surges are lunges in its fighting direction (1.4–2.4 body lengths by strength, small while sulking). A turn gives a sideways burst. It shakes its head and pulls away while you REEL IN, and turns its head toward the rod while steered. Its tail beat follows the phase.

### Camera
- `FishingCameraDirector.instant_cuts` (on): every shot change is a cut. That covers jetty ↔ underwater (dive and rise), fish ↔ rod, return to fish and the catch shot. On a cut, the position and turning springs start at rest on the new pose, and the fog / light update in the same frame. Inside a shot the camera still follows its subject as before (dead zone, lead, jump framing). The bait shot now starts framed instead of circling round from the dive side. Turning `instant_cuts` off restores the old blends.

### Measured (`validate_0_9_1.gd`, windowed, 32/32)
| | 0.9 | 0.9.1 |
|---|---|---|
| Tilapia 30 cm, Basic / Medium | 12.6 s | 13.3 s, 1 sulk, 1 turn per fight |
| Armorfish 150 cm, Basic / Large | 54 s | 50 s, 4.4 sulks, 6.8 turns, up to 1.7 m sideways |
| Flexible / Strong (same fish) | 68 / 33 s | 60 / 33 s |
| Steering (Basic / Large) | 37 s | 39 s, sideways mean 0.04 m (0.23 unsteered), still up to 0.5 m, 10.8 turns |
| Armorfish, Small Hook | 47% landed | 35% landed |

Scene, with a real tilapia on the line: the underwater line runs at a median of 74° from vertical, the float stays on the rod–mouth line, and there are no gaps. The line leans to the fish's side in 466/466 samples. The fish's depth varies over 1.9 m (including leaps), with bursts up to 5.7 m/s. Every shot change is a cut. After the fish → rod cut, the camera moves 0.07 m / 1.4° in the next 0.5 s.

### Known limitations (0.9.1)
- A frame-perfect steering bot keeps the fish nearly in line; human steering will be looser. The steering numbers are still first guesses.
- The Small Hook now loses big armorfish a bit more often (35% landed vs 47%): with more direction changes, more surges count as hard moves.
- Bursts of a 44 cm tilapia reach about 5–6 m/s on screen; check that they read as lunges, not teleports.
- The float sits where the line enters the water during the fight (it no longer stays above the fish).

## Rod & hook equipment (0.9)

A rod and a hook are chosen before each cast, like the bait. They are data (Resources), and they change the fight and the hook set without taking the work out of either. The player still has to press inside the hook window, read the tension, reel in and out, and (new) steer. Neutral gear plays exactly like 0.8: the **Basic Rod** and the **Medium Hook** on any tilapia give factor 1 everywhere, checked in the tests.

### Architecture

- **Data:** `RodData` and `HookData` (`scripts/fishing/equipment/rod_data.gd`, `hook_data.gd`) extend `EquipmentData`, like `BaitData`. Files: `data/equipment/rod_<id>.tres` and `hook_<id>.tres`, found by `RodData.find(id)` / `HookData.find(id)`.
- **Loadout:** `FishingLoadout.rod`, `.hook`, `.available_rods`, `.available_hooks` (`default_loadout.tres`: Basic Rod + Medium Hook equipped, all three of each offered).
- **Controller:** `FishingController.select_rod()` / `select_hook()` refuse unless the state is IDLE (`can_change_equipment()`; `can_change_bait()` uses the same rule). The cast copies the gear into `cast_rod` / `cast_hook`. `get_current_rod()` / `get_current_hook()` never return null: an empty slot is a neutral rod / hook. The signal `equipment_changed` fires on a change.
- **Cheap per frame:** all rod and hook factors are worked out once when the fish is hooked (`_apply_equipment()`: `_rod_load`, `_rod_lift`, `_rod_spike`, `_rod_build`, `_rod_drain`, `_steer_power`, `_break_threshold`, `_break_time`, `hook_hold`, `_slack_limit`). The fight update only multiplies by them. `get_rod_factors()` returns them for tests and debugging.
- **Tuning:** how strongly each stat acts is in `FishingConfig`, group **"Equipment (0.9)"**. Per-item values are on the .tres files.
- **UI:** `EquipmentSelector` (`scripts/fishing/ui/equipment_selector.gd`), built in code by `FishingUI` next to the bait menu. It is one panel with a rod row and a hook row. Each card shows a drawn icon, name, local name, stat pips, a one-line summary and EQUIPPED; the full description is the tooltip. Only one of the two menus is open at a time. The panel scrolls if the screen is too short or narrow (measured 802×586 at 1152×648). The results screen shows the bait plus "Rod / Hook" under it ("BAIT & TACKLE" card); this did not make the panel taller.

### Rod properties (0..1, 0.5 = neutral; load modifier 0.8..1.25, 1 = neutral)

| Property | Effect in the fight | Config knob |
|---|---|---|
| `rod_strength` | Load a pulling fish puts on the line (reel-in tension rise, idle pull load) × (1 − 0.5 × (s − 0.5) × (0.5..1 by fish strength)). Reel-in speed × (1 + 0.4 × (s − 0.5) × fish strength): lifting power, which matters against heavy fish | `rod_strength_load`, `rod_strength_lift` |
| `rod_flexibility` | Sudden tension (surges, the extra shock of reeling into a run, leap jolts) and hook-throw chances × (1 − 0.8 × (f − 0.5)). An idle pull loads the line × (1 − 0.5 × (f − 0.5)) as fast. **Trade-off:** stamina drain × (1 − 0.5 × (f − 0.5)), so a soft rod tires the fish more slowly | `rod_flex_spike`, `rod_flex_build`, `rod_flex_drain` |
| `control_efficiency` | Steering power lerp(0.4, 1.6, c). Steering tension cost × lerp(1.3, 0.7, c) | `steer_power_range` |
| `max_line_load_modifier` | Overload starts at `break_threshold` + 0.15 × (m − 1) (capped at 0.995, never below `tension_critical_min` + 0.02). An overloaded line holds `break_time` × m. The 0.6 rule (snap after holding at the limit) is unchanged; only its two numbers move | `rod_load_threshold` |

### Steering (new in 0.9: the "directional rod control")

Before 0.9 there was no directional control in the fight. The aim keys only worked before the cast. Now, while REELING, the aim input (A / D, arrows, `<` `>`) steers the rod:

- The fish's side (`get_fish_side_direction()`) is the direction of its run while it runs, or of its offset once it is `steer_min_side` (0.5 m) off the line while it rests.
- Holding the **opposite** direction (`steer_counter` 0..1) pulls it back in line (`steer_side_speed` 1.4 m/s × power). It cuts the run short (`steer_run_cut` 0.4 s per s × power), drains extra stamina (`steer_stamina_drain` 0.02/s × power), and adds a little tension (`steer_tension` 0.1/s × cost).
- Steering the same way as the fish, or with nothing to steer against, does nothing. Without input the fight is exactly the 0.8 fight.
- HUD: the FISH PULL row of the tension gauge says "RUNNING RIGHT - steer <", "resting - off to the left, steer >", or "TURNING IT!" while it works.

### Hook properties

| Property | Effect | Config knob |
|---|---|---|
| `hook_size` | SMALL / MEDIUM / LARGE category (menu and icon). The gameplay comes from the affinity | — |
| `fish_size_affinity` | Fish lengths (cm) the hook fits (fit 1). Outside the range, fit = (size / min) or (max / size) ^ `affinity_falloff` (0.5). A fish **smaller** than the range hurts the **set**; a fish **larger** than the range hurts the **hold**. The other direction counts only a little (`oversize_set_weight` 0.25, `undersize_hold_weight` 0.3) | — |
| `hook_set_efficiency` | Hook window × efficiency. Set failure chance = 0.9 × (1 − set fit) × (1 + lateness in the window) ÷ efficiency, max 0.85. **A hook that fits never misses**, so timing (pressing inside the window) is still the whole skill there. A badly fitting hook also rewards a fast press | `hook_miss_poor_fit`, `hook_miss_late`, `hook_miss_max` |
| `hook_hold_strength` | Hold = strength × hold fit. Below 1: each surge while running or above `tension_safe_max` may throw the hook, chance 0.025 × (1 − hold) × tension × fish strength × the rod's flex factor. A leap's head-shake may also throw it, chance 0.3 × the same factors. Escape kind "thrown". The slack escape time is × hold (clamped 0.5..1.5). Hold above 1 only lengthens the slack time: snap, line-out and slack escapes always remain | `hook_throw_surge`, `hook_throw_breach`, `hook_slack_hold_range` |

A thrown hook is decided inside the fish AI's breach callback but takes effect in the next fight update, so the AI never sees the fish vanish mid-callback.

### Initial equipment

| | Strength | Flex | Control | Line load | Summary |
|---|---|---|---|---|---|
| **Basic Rod** (`rod_basic`) | 0.5 | 0.5 | 0.5 | 1.0 | Neutral; exactly the 0.8 fight |
| **Flexible Rod** (`rod_flexible`) | 0.3 | 0.9 | 0.65 | 0.9 | Soft jolts and runs, good steering; weak lift, longer fights, lower overload limit |
| **Strong Rod** (`rod_strong`) | 0.9 | 0.2 | 0.35 | 1.2 | Low load, fast lift on heavy fish, high limit; harsh jolts, poor steering |

| | Set efficiency | Hold | Fits (cm) | Window (Tilapia) |
|---|---|---|---|---|
| **Small Hook** (`hook_small`) | 1.2 | 0.75 | 6–28 | 1.73 s |
| **Medium Hook** (`hook_medium`) | 1.0 | 1.0 | 10–110 | 1.44 s |
| **Large Hook** (`hook_large`) | 0.85 | 1.35 | 45–200 | 1.22 s |

Set-failure chance (prompt press / press at 90% of the window) and hold, by fish length:

| | 15 cm | 30 cm | 42 cm | 100 cm | 160 cm |
|---|---|---|---|---|---|
| Small | 0 / 0, hold 0.75 | 0.01 / 0.01, 0.72 | 0.03 / 0.07, 0.61 | 0.09 / 0.17, 0.40 | 0.11 / 0.21, 0.31 |
| Medium | 0 / 0, 1.0 | 0 / 0, 1.0 | 0 / 0, 1.0 | 0 / 0, 1.0 | 0.04 / 0.07, 0.83 |
| Large | 0.45 / 0.85, 1.18 | 0.19 / 0.37, 1.28 | 0.04 / 0.07, 1.34 | 0 / 0, 1.35 | 0 / 0, 1.35 |

Tilapia are 12–45 cm and Armorfish 70–190 cm, so no hook is best everywhere: small for small tilapia, medium for all tilapia and mid armorfish, large for big armorfish.

### Measured (fight sim in `validate_0_9.gd`, 60 fights each)

The sim uses a standalone controller with no fish AI (so no leaps) and a frame-perfect bot (reel in below 0.5 tension unless running, reel out above 0.78) unless noted.

| Fish | Gear | Landed | Fight time | Surge jolt | Notes |
|---|---|---|---|---|---|
| Tilapia 30 cm | Basic / Medium | 100% | 12.6 s | +0.164 | = 0.8 |
| Tilapia 30 cm | Flexible / Medium | 100% | 13.3 s | +0.112 | |
| Tilapia 30 cm | Strong / Medium | 100% | 11.4 s | +0.200 | |
| Armorfish 150 cm | Basic / Large | 100% | 54 s | +0.246 | steering: 40 s |
| Armorfish 150 cm | Flexible / Large | 100% | 68 s | +0.168 | steering: 47 s (−21 s) |
| Armorfish 150 cm | Strong / Large | 100% | 33 s | +0.306 | steering: 28 s (−5 s) |
| Armorfish 150 cm | Basic / Medium | 82% | 54 s | | 10 thrown, 1 failed set |
| Armorfish 150 cm | Basic / Small | 47% | 51 s | | 19 thrown, 13 failed sets |
| Tilapia 20 cm | Basic / Large | 70% | | | 18 failed sets |
| Tilapia 20 cm | Basic / Small | 93% | | | 4 thrown |

A greedy player (reels through runs, gives line only at 0.985, 0.35 s reactions) on a 150 cm Armorfish spends this long overloaded per fight: Strong 2.1 s < Basic 3.2 s < Flexible 4.6 s. Holding REEL IN on a 170 cm Armorfish snaps the line 20/20 times, with the Strong Rod too.

### Balancing assumptions

- 0.5 / 1.0 are neutral so the 0.8 balance stays the reference. Every item is "neutral ± a trade-off", never a straight upgrade: Strong pays in jolts and steering, Flexible in fight length and overload limit, Small in hold, Large in sets on small fish.
- Rod effects scale with fish strength where it makes sense (load, lift), so on a light tilapia rods differ mainly in jolts (±30%) and a second or two of fight time. On the armorfish they differ by up to 2×.
- Hook effects only kick in outside the fit range; within it the 0.8 rules apply. The bite / appeal formulas and all bait behaviour are untouched.

### Known limitations (0.9)

- The sim has no fish AI, so leap head-shakes (`hook_throw_breach`) are untested in numbers; the scene test only checks the plumbing. Small / Medium hooks on big leaping armorfish may lose more fish than the table shows.
- The perfect bot lands every armorfish with the Large Hook on any rod: the fight (unchanged from 0.8) is forgiving for flawless timing. Real difficulty depends on human reactions; playtest.
- Steering is strong for the Flexible Rod on long fights (−31%). The steering numbers are first guesses.
- The rod model does not change with the equipped rod (no visual difference in the 3D rod); icons are drawn shapes.
- The selection is kept for the session (shared loadout resource), not saved between game sessions.
- The Wader Minnow (4–11 cm, where the Small Hook would shine) is decorative and never bites.

## Cast distance and fish size

Reach = where the cast landed between `min_cast_distance` (0%) and `max_cast_distance` (100%), using the real landing distance after scatter and clamping. Reach multiplies each species' `size_class_weights` by the bands in the config, group "Encounters (cast distance)". The bands are blended smoothly between their centres at 12.5%, 37.5%, 62.5% and 87.5%. Time of day still picks which species are active. Every class stays possible at every distance; a MONSTER is never guaranteed.

Size-class chances at each band centre (MISERABLE / SMALL / MEDIUM / LARGE / HUGE / MONSTER):

| Species | Cast | MIS | SMA | MED | LAR | HUG | MON |
|---|---|---|---|---|---|---|---|
| Nile Tilapia | no bias | 14.0% | 28.0% | 30.0% | 17.0% | 8.0% | 3.0% |
| | Short | 21.4% | 37.5% | 28.7% | 8.9% | 2.7% | **0.7%** |
| | Medium | 16.4% | 32.9% | 29.3% | 14.1% | 5.5% | 1.8% |
| | Long | 11.4% | 25.4% | 28.6% | 20.3% | 10.3% | 4.0% |
| | Far | 9.1% | 22.1% | 27.9% | 22.1% | 12.6% | **6.1%** |
| Ancient Armorfish | no bias | 10.0% | 22.0% | 30.0% | 22.0% | 11.0% | 5.0% |
| | Short | 17.0% | 32.8% | 31.9% | 12.9% | 4.1% | **1.3%** |
| | Medium | 12.3% | 27.0% | 30.7% | 19.1% | 7.9% | 3.1% |
| | Long | 7.8% | 19.2% | 27.6% | 25.3% | 13.7% | 6.4% |
| | Far | 6.0% | 16.1% | 25.8% | 26.5% | 16.1% | **9.5%** |
| Wader Minnow | Short / Far | 16.0 / 6.3% | 35.1 / 19.3% | 35.1 / 31.7% | 9.9 / 22.8% | 3.2 / 13.9% | 0.8 / 6.0% |

Deep-water species (`prefers_deep_water`, the Armorfish) are also picked more often far out: about 14% of bites on far casts against 3% on short ones in the encounter test. The same bias resizes the fish already gathering around a fresh cast, so the fish you see match what you can catch.

## Signs of fish (no markers)

`FishActivityIndicators` (scripts/fishing/underwater/fish_activity_indicators.gd):
- **Soft shadows** under fish swimming shallower than `shadow_max_depth` near the bait. A pool of `max_shadows` (8), visible only in the surface view.
- **Small ripples** when a fish moves fast near the surface.
- **A few bubbles** near the bait when fish compete or nibble. Underwater layer only; 3 small one-shot emitters.
- **Plants stir** as fish brush past: three shader globals `fish_stir_0..2`, read by `aquatic_plant.gdshader`.

All of it is cheap (no physics, no shadow casting): about 5 ms per frame for the whole scene in tests.

## Camera

Shots: Surface, Bait focus, Fish focus, Rod focus, Return to fish, Catch camera, and (0.9.2) First person. Since 0.9.2 the fight is in first person and Rod focus is unused; see [First-person fight](#first-person-fight-092).
- Rod focus starts at tension ≥ `rod_tension_enter` (0.86) and returns to the fish below `rod_tension_exit` (0.6). The rod shot is forced while the line is overloaded.
- Fish shots lead the fish by `fish_lead_time` (0.3 s) and turn faster (up to `max_track_turn_speed`) when the fish nears the frame edge.

### Comfort (0.6.1)

All values are in the "Comfort (0.6.1)" group on `CameraDirector`.

| What | How | Setting |
|---|---|---|
| Position | A critically damped spring follows the planned camera path; acceleration and speed are capped, so the velocity never jumps. | `follow_stiffness` 9, `max_camera_accel` 40 m/s², `max_camera_speed` 12 m/s |
| Rotation | An angular spring with an angular-velocity vector: a turn in progress carries over a shot change and eases out. | `turn_stiffness` 9, `turn_accel` 900°/s² |
| Small fish moves | A dead zone around the fish: moves inside it do not move the camera. | `fish_dead_zone` 0.2 m + half the body length |
| Fish speed | The camera's idea of the fish's speed (for leading and backing off) is smoothed. | `fish_speed_smoothing` 2.5 |
| Jumps | See below. | `jump_*` |

**What caused the 0.6 jolts (0.09–0.13 m/frame), measured with a frame-by-frame camera log:**
1. A Return-to-fish flight at about 28 m/s was cut by Rod focus. The old momentum carry was capped at 1.5 m, so the camera stopped dead (0.226 m/frame).
2. Just after the hook the fish lunges (3 → 5 m/s), and the old pose jumped with it.
3. A remaining turning jolt: when a new blend started, the planned rotation began exactly at the camera's own rotation, and the turn snapped to a stop in one frame (up to 2.9°/frame change). Fixed by the angular-velocity spring.

The test limits were not changed.

**During a jump:**
- The camera rises to just above the water (`jump_rise` 0.3 m) and backs off (`jump_back_off` 0.7 m + the leap height).
- It looks up part of the way (`jump_look_up` 0.6) and frames the middle of the leap; it does not chase the fish.
- It blends in quickly (`jump_blend_in` 4/s), so it is above the surface when the fish breaks it, and sinks back once the fish is under again (`jump_blend_out` 1.2/s).
- No cut to the rod during a leap or for `jump_hold_time` (1.5 s) after it. The HUD still warns.

**Measured in the camera test** (3 full fights, 2 forced jumps each):

| Phase | Largest change of motion (limit 0.12 m/frame) |
|---|---|
| hook | 0.06–0.07 |
| track, rod, jump, after jump, catch | ≤ 0.011 |

- Largest turn change: ≤ 0.71°/frame (limit 1.5).
- Hooked fish off-screen in fish shots: hook 0–2%, track 0.6–2.6%, after a jump 0% (limit 3%).
- During the leap itself the fish may cross the frame edge (3–7%; the limit for "does not chase" is 35%).

The camera never enters the jetty.

## Night lights

Two `DockLantern`s (scripts/world/dock_lantern.gd) stand on the jetty posts:
- Each is a warm OmniLight3D: range 5–6 m, no shadows (mobile-friendly), lighting the rod, deck and nearby water only.
- An emissive glass lamp, plus an additive glow on the water below.
- Brightness follows `DayNightLighting.get_daylight()`: off above 0.36 daylight (all day, up to about 18:20), fading in over dusk, full below 0.12, off again at dawn.
- A soft flicker (`flicker`).

## Catch screen

`ResultPanel` in `scenes/fishing/fishing_ui.tscn`, plus `CatchStage` (`scripts/fishing/ui/catch_stage.gd`) and `TopCatchesPanel` (`scripts/fishing/ui/top_catches_panel.gd`). Original artwork; the "trophy board" feel is only an inspiration.

- **Left, top:** the fish in 3D, side-on, at its real size: the same scale, girth and body proportions as in the lake.
  - It lies on a measuring board with a centimetre ruler, nose at 0, in front of a sunburst.
  - The board's length is between the fish's length and the species' maximum (`board_species_share` 0.5), so a MISERABLE fish lies small on a long board and a MONSTER fills it.
  - The camera fits the board, so the fish is never cut off. A big size-class stamp sits in the corner.
- **Left, bottom:** TOP 3 BIGGEST CATCHES (see Catch records).
- **Right:**
  - name and local name
  - LENGTH / WEIGHT / RARITY / BAIT cards
  - the six-segment size scale
  - highlights: NEW RECORD - BIGGEST CATCH EVER!, NEW TOP 3 CATCH - #n!, FIRST <species>!, NEW PERSONAL BEST!, MONSTER CATCH!, LEGENDARY FISH!
  - the description (at most 3 lines)
- **Colours by size class:** the panel background, its border and the sunburst take the class colour. The colours are dark, so white text and the fish stay readable.

  | Class | Background |
  |---|---|
  | MISERABLE | blue |
  | SMALL | blue / cyan |
  | MEDIUM | teal / green |
  | LARGE | gold |
  | HUGE | orange / red |
  | MONSTER | maroon |

  The palette lives in `FishData.SIZE_CLASS_BACKGROUNDS` / `SIZE_CLASS_COLORS`. Override it per scene with `FishingUI.result_backgrounds`.
- **Escapes:** a neutral panel without the fish or the records.
- **Layout:**
  - Fits 1152×648, 1200×540 and 1024×768.
  - On tall screens (width < height × `result_stack_below_aspect`) the two columns stack vertically.
  - The top bar is hidden while a result is shown, since it would stick out at the edges. The catch count works as before.
- **Header** by class, from "A tiddler... but it counts!" to "WHAT A MONSTER!".
- **Continue:** the big button, or Space after `result_key_delay` (0.5 s).
- **Weight** = `weight_a × L^weight_b × girth²` (grams, L in cm), per species.

## Catch records (0.6.1)

`CatchRecords` (`scripts/fishing/catch_records.gd`, static, no node needed).

- **Saved in** `user://catch_records.json`, at once on every catch. It survives scene changes and restarts. A damaged file is ignored and the list starts fresh.
- **Keeps** the TOP 3 (`top_count`) and the number of all catches ever.
- **Ranking:** `ranking` = WEIGHT_THEN_LENGTH by default (heavier first; on equal weight, longer first). LENGTH_THEN_WEIGHT is the alternative. The panel shows which rule is used ("by weight").
- **Each record is data only:**

  ```
  species_id, size_cm, weight_g, size_class, rarity, bait_id,
  rod_id, hook_id (0.9), timestamp (real time), game_minutes (game clock),
  location_id, hotspot_id (1.0)
  ```

  New fields can be added; old files still load. File `version` 3 since 1.0 (2 since 0.9). Records without a location load as `jambidan_lake`. Version 1 records (no rod / hook) load as Basic Rod + Medium Hook, the neutral gear they were caught with. A record without `bait_id` loads as the earthworm.
- **The panel:**
  - Three cards: gold, silver and bronze rank, a picture of the species, name, size class, length and weight.
  - Empty places say "Empty slot - Your next big catch?".
  - A catch that just made the list is outlined, pulses and says NEW!.
  - Species pictures are rendered once per species from the real model (`FishThumbnails`, a small SubViewport that only draws while making a picture) and cached for the session.
- `FishingController.catches[i]["record_place"]` is 1–3 if that catch entered the list, otherwise 0.
- Tests use their own file (`CatchRecords.save_path`), never the player's.

## Bait and equipment (0.6.1)

The data layer for baits, rods and hooks. Since 0.8 (bait) and 0.9 (rod and hook) they can be chosen in menus. There is no inventory or shop.
- **`EquipmentData`** (`scripts/fishing/equipment/equipment_data.gd`): id, display_name, local_name, description, icon.
- **`BaitData`** (extends it): `bait_type` (WORM, BREAD, INSECT, SMALL_FISH, ARTIFICIAL_LURE), `attraction`, and `species_attraction` (per-species multipliers by fish id). `BaitData.find(id)` loads `data/equipment/bait_<id>.tres`, and an unknown id gives nothing.
- **`FishingLoadout`** (`fishing_loadout.gd`): what the angler has equipped: `bait` and, since 0.8, `available_baits` (the bait menu's list); since 0.9 `rod`, `hook`, `available_rods`, `available_hooks`.
- **Baits (0.8):** earthworm (default), bread and the artificial lure, all selectable; see [Bait selection and fishing styles](#bait-selection-and-fishing-styles-08).
- **Flow:**
  1. `FishingController.loadout` (default `data/equipment/default_loadout.tres`).
  2. Casting copies the bait into `cast_bait`, so it stays with that cast and its fish.
  3. Bait attraction scales the bite chance and the fish's interest (×1 now).
  4. The catch stores `bait_id`.
  5. The record stores `bait_id`, and the results screen shows the bait's name. It shows "-" if a catch has no known bait.
- **Adding a bait later:**
  1. Create `data/equipment/bait_<id>.tres` (a BaitData).
  2. Add it to `available_baits` in `default_loadout.tres`: it appears in the bait menu.
  3. Rods and hooks work the same way (0.9): `rod_<id>.tres` / `hook_<id>.tres`, listed in `available_rods` / `available_hooks`.

## Lake litter (0.6.1)

`LakeTrash` (`scripts/world/lake_trash.gd`, node `LakeTrash` in `fishing_spot.tscn`). Environmental storytelling: everyday litter that ends up in a lake, shown plainly and sparingly. It is not a joke about anyone.

- **Pieces:** plastic bottles, cups (gelas plastik), cans, kresek bags (red, black, white, blue), a soggy cardboard flap, sandal jepit, a rubber duck, a toy ball, a styrofoam food box and snack wrappers. They are low-poly procedural meshes with muted colours and no brands or text.
- **Where:**
  - Most of the lake is clean.
  - Litter collects against the jetty (floating) and on the bottom below it, in three dirty corners (`dirty_corners`: reeds and lily pads), and around water plants (`UnderwaterEnvironment.get_plant_spots()`).
  - A few lone pieces lie out in the lake.
  - Kresek bags hang under the surface.
  - No floating litter in the casting lane (`keep_clear`).
  - Pieces on the bottom are partly sunk in the silt and tinted by algae.
- **Motion:** floating pieces bob, drift and turn gently (`bob_height`, `drift_radius`, `drift_speed`, `turn_speed`), and splashes rock them. It is maths only: no physics or collision.
- **Decoration only:** it can't be hooked, there are no quests or meters, and the fish ignore it.
- **Cost:**
  - 45 pieces, 9 shared meshes, 2 materials, one MultiMesh per kind (9 draw calls), no shadows.
  - Not drawn beyond `draw_distance` (60 m).
  - Measured: 0.17 ms per frame.
- **Tune the amounts** in the "Amounts" group (`dock_floating`, `dock_bed`, `corner_floating`, `plant_bed`, `suspended_bags`, `scattered`).

## Size visuals

From MISERABLE to MONSTER a fish changes in three ways:
1. **Scale** (`get_body_scale`): length grows linearly. Height and width grow faster (`girth_growth`), and each individual has its own `girth`.
2. **Shape** (`size_morph`, −1..+1 × `shape_change`, done in the vertex shader `fish_swim.gdshaderinc`): small fish are slim with big heads; big fish have a deep back, a thick tail base and larger fins. The tail grows taller, not longer.
3. **Behaviour:** swimming speed, tail beat, turning and fight strength.

Measured ratios, MISERABLE → MONSTER:

| Species | Length | Depth |
|---|---|---|
| Tilapia | ×3.75 | ×6 |
| Armorfish | ×2.7 | ×3.5 |

The morph is purely visual, so animation, collision and navigation are unchanged.

## Tests

All of these live in the session scratchpad. They are not part of the project.

| Suite | Covers |
|---|---|
| `validate_1_0_1.gd` | 1.0.1 (windowed, 60 checks): 12 species with unique meshes and silhouettes, size / behaviour / bait differences, encyclopedia fields, v1 / v3 record upgrade, per location: roster ≥ 8, budget, depth and hotspot spawning, hotspot / night bite shares, rare share, every species hooked, fought and landed with the record and result screen checked; bite mix compared between locations, fight lengths per species; home: E at the Fishing Gear, cards, Forgotten Lake locked, layout at 4 screen sizes, Cancel / Esc, click and key travel, loadout kept, L menu. `ONLY_HOME=1` runs only the home part |
| `validate_1_0.gd` | 1.0 (windowed): Jambidan bed and bite weights equal 0.9.2, location catalog and resources, river depths, per-location population, species depth preference, hotspot species shift / time strength / size bias / appeal (no forced bites), cues, clarity and current effects, first-person fight at the river, catch record location + hotspot and legacy load, result screen place text, location menu (keys, clicks, lock, layout at 4 screen sizes), travel both ways with loadout |
| `validate_0_9_2.gd` | 0.9.2 (windowed): fight sim (fight lengths, rod / hook effects, steering via the rod sweep, wider runs for strong fish, run sides not a fixed pattern, line still snaps), then a real AI fish: underwater bait / bite views, hook cut to first person (eye viewpoint, horizon level), hands / rod tip / line on screen at 16:9, 4:3, 20:9, rod sweep left / right and back to rest, steering = sweep, bend, lift, fish left / right and reversals on screen, a leap seen in first person and back under still hooked, view button swap, catch cut, all cuts instant, line joined throughout, eye turns gently |
| `validate_0_9_1.gd` | 0.9.1 (windowed): fight sim (rod / hook order kept, phases, turns, steering brake and cut-backs, line still snaps), bait model per bait through cast / wait / bite / fight with a real AI fish, line geometry (angle, entry on the rod–mouth line, gaps, side), fish depth and bursts, camera cuts (dive, fish ↔ rod, rise) |
| `validate_0_9.gd` | 0.9: rod / hook profiles load, hook miss / hold table, hook-set window and real set rolls, fight sim (standalone controller, bot with optional steering, reaction delay and greedy mode) per rod × hook × fish, line still snaps, records + legacy v1 file, scene: menu (keys, and card clicks when windowed), lock in every state, catch record + result screen, steering input. `SKIP_SIM=1` skips the sim |
| `validate_0_8.gd` | 0.8: per-bait appeal matrix, bait menu and selection lock, bait in catch record and result screen, bite rates per bait / technique (morning and evening), missed hook, fight (`ONLY_LURE=1` / `TRACE=1` env for lure-only runs) |
| `validate_0_7.gd` | 0.7: appeal scores, notice/inspect/strike sequence, hook set (fresh press, Down, held keys, taut line, miss + spook), slack stamina, fight balance (`validate_0_7_lapis.gd`: evening Armorfish, twitch vs still) |
| `validate_0_6_1.gd` | 0.6.1, sections: records, bait, result, trash, jump, camera (+ `records_write` / `records_read` as two runs for a real restart, `jumpshots` for pictures) |
| `validate_0_6.gd` | 0.6, sections: cast, reel, encounter, ai, camera, visual, result, regression |
| `validate_fishing.gd`, `validate_underwater.gd`, `validate_0_5.gd`, `validate_0_2.gd`, `validate_0_3.gd` | Earlier milestones |

Run them windowed with `--fixed-fps 60 --disable-vsync -s <script>` (`validate_0_7`, `validate_0_8` and `validate_0_9` also run headless; `validate_0_9` clicks cards only when windowed and checks layout at the real 1152×648 only when windowed). After 0.8 `validate_0_7` gives 37/37; its "no forced bites" check can fail now and then, when a still worm happens to wait more than about 67 s.

0.7 results: 37/37 checks. Morning Tilapia: twitch 8/8 bites (23 s average), still 8/8 (24 s). Evening Armorfish: twitch 5/8 (48 s), still 0/8. No forced bites while waiting up to 120 s. Sensible fight bot 6/6 for both species; reel-out spam and hold-in lose every fight.
