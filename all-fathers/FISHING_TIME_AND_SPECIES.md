# Fishing: time of day, fish activity and planned content

This note covers how the Prototype 0.5 time-of-day system works, how to tune it, and what content is still missing.

## The clock

- **Node:** `GameClock` in `scenes/fishing/fishing_spot.tscn`, script `scripts/world/game_clock.gd`.
- **Independent of real time.** It runs at `minutes_per_second` game minutes per real second. The default is 1, so a full day takes 24 real minutes. The day starts at `start_hour` (06:30).
- **Periods**, set by start hour in the Inspector:

  | Period | Starts at |
  |---|---|
  | Morning | 05:00 |
  | Afternoon | 11:00 |
  | Evening | 16:00 |
  | Night | 19:00 |

- **Persistence:** the time is kept when you go home and come back (`remember_time`).
- **On screen:** the clock is shown in the top bar. Tapping it skips to the next period (`FishingUI.allow_time_skip`, meant for testing; switch it off for release).
- **Lighting:** `DayNightLighting` changes the sun, sky, ambient light and underwater brightness with the hour.

## Fish activity

Every `FishData` has **Activity (time of day)**, `activity_by_period`: four numbers for morning, afternoon, evening and night.

- 1 = normal, 0 = not around at all, above 1 = very active (up to 1.5 counts fully).
- It changes:
  - **How many are in the lake:** `population × activity`. Fish arrive far away and swim in. Leaving fish swim off and vanish out of sight.
  - **How lively they swim:** cruise speed and how often they stop to idle.
  - **Interest in the bait** (× activity) and **bite chance** (× activity, clamped to 0.4–1.5).
  - **Which species bites:** `FishingController.get_bite_weight` multiplies the spawn weight by activity.

Current values:

| Species | Morning | Afternoon | Evening | Night |
|---|---|---|---|---|
| Nile Tilapia (Ikan Nila) | 1.3 | 0.9 | 1.15 | 0.35 |
| Ancient Armorfish (Lapisbaja Purba) | 0.6 | 0.5 | 1.2 | 1.6 |
| Wader Minnow (Ikan Wader, catchable since 1.0.1) | 1.2 | 1.0 | 0.9 | 0.3 |
| Mozambique Tilapia (Ikan Mujair) | 1.2 | 1.15 | 1.0 | 0.4 |
| Silver Barb (Ikan Tawes) | 1.3 | 1.2 | 0.9 | 0.25 |
| Common Carp (Ikan Mas) | 1.25 | 0.9 | 1.1 | 0.6 |
| Giant Gourami (Ikan Gurame) | 1.2 | 1.1 | 0.9 | 0.3 |
| Walking Catfish (Ikan Lele) | 0.4 | 0.3 | 1.2 | 1.8 |
| Sailfin Pleco (Ikan Sapu-sapu) | 0.7 | 0.6 | 1.1 | 1.4 |
| Striped Snakehead (Ikan Gabus) | 1.3 | 0.7 | 1.25 | 0.8 |
| Pangasius Catfish (Ikan Patin) | 0.8 | 0.7 | 1.2 | 1.3 |
| Baung Catfish (Ikan Baung) | 0.6 | 0.5 | 1.25 | 1.6 |
| Giant Snakehead (Ikan Toman) | 1.2 | 0.8 | 1.3 | 1.0 |

Locations can scale these per species (`LocationFish.activity_by_period`). The full species list, with sizes, depths, baits and fight styles, is in [FISHING_GAMEPLAY.md, Fish diversity & destination menu (1.0.1)](FISHING_GAMEPLAY.md#fish-diversity--destination-menu-101).

## Missing content (not implemented on purpose)

Gurame and Lele, planned here before, were added in 1.0.1 with seven other species. See [Adding a species](FISHING_GAMEPLAY.md#adding-a-species) for how to add more.

## Special encounters (future: aquatic snake at night)

`SpecialEncounter` (`scripts/fishing/special_encounter.gd`) is a resource with:
- the periods it can happen in
- a chance per check
- a check interval and a maximum number at once
- a scene to spawn

Put it in `FishPopulation.special_encounters`. During its periods the population rolls the chance, spawns the scene at a random spot in the lake and emits `special_encounter_started(encounter, node)`. The spawned scene's own script handles the behaviour.

**No encounters ship yet:** the aquatic snake is planned but not implemented. The hook is covered by the automated tests, using a temporary dummy encounter.

## Size classes

Each species has its own `size_class_limits_cm`: the upper bounds of MISERABLE, SMALL, MEDIUM, LARGE and HUGE. Anything above is a MONSTER. `size_class_weights` controls how common each class is. Size affects:
- **Fight strength:** `difficulty` plus `size_strength_bonus`.
- **Fight behaviour:** runs are more likely, longer and harder; reeling is slower; tension rises faster.
- **Body proportions:** `girth_growth` makes big fish deeper and thicker.
- **Swimming:** speed, tail beat, turning and boldness.
- **Cast distance (0.6):** long casts favour bigger classes, short casts smaller ones. See the table in [FISHING_GAMEPLAY.md](FISHING_GAMEPLAY.md#cast-distance-and-fish-size).
- **Shape and weight (0.6):** `shape_change` (size-dependent body proportions) and `weight_a` / `weight_b` (weight = a × L^b). See [FISHING_GAMEPLAY.md](FISHING_GAMEPLAY.md#size-visuals).

## Bait response (0.6)

Each species has `moving_bait_interest` (how much a retrieved, moving bait attracts it) and `snatch_chance` (how often it steals the bait from a fish already approaching it). The multi-fish behaviour is described in [FISHING_GAMEPLAY.md](FISHING_GAMEPLAY.md#several-fish-one-bait).

## Jumps (0.6.1)

Each species has `jump_tendency` (how often a hooked fish leaps) and `jump_height` (leap height in metres, smallest..largest size). The full jump rules are in [FISHING_GAMEPLAY.md](FISHING_GAMEPLAY.md#jumps-061).

| Species | `jump_tendency` | `jump_height` (m) | Character |
|---|---|---|---|
| Nile Tilapia (Ikan Nila) | 0.55 | 0.25 – 0.75 | the acrobat |
| Wader Minnow (Ikan Wader) | 0.35 | 0.15 – 0.3 | small hops |
| Ancient Armorfish (Lapisbaja Purba) | 0.3 | 0.45 – 1.25 | rare, but huge |

A new species needs these two values (the defaults are 0.4 and 0.25 – 0.8).

## Bait (0.6.1)

`BaitData.species_attraction` can make a bait more or less attractive to a species (by fish id). The only bait so far is the earthworm, which is neutral (1.0) for every species. See [FISHING_GAMEPLAY.md](FISHING_GAMEPLAY.md#bait-and-equipment-061).
