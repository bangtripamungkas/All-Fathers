class_name HookData
extends EquipmentData
## A fishing hook (0.9). Chosen before a cast in the Rod & Hook menu
## (EquipmentSelector); kept for the whole bite and fight, stored with the
## catch.
##
## The hook never sets itself: the player still has to press inside the
## hook-set window (FishingController._hook). The hook changes how long that
## window is, how likely a set takes hold, and how well it stays in.
##
## Defaults are NEUTRAL (a hook with all defaults = Prototype 0.8 rules).
##   hook_set_efficiency 0.6..1.5  (1 = neutral)
##   hook_hold_strength  0.5..1.5  (1 = neutral)
##   fish_size_affinity  Vector2(min_cm, max_cm): fish lengths it fits well

enum HookSize { SMALL, MEDIUM, LARGE }

## Physical size category (shown in the menu; the gameplay comes from the
## affinity range below).
@export var hook_size: HookSize = HookSize.MEDIUM
## How easily the point goes in. Scales the hook-set window (more time to
## react) and divides the chance that a set on a badly fitting fish fails.
@export_range(0.6, 1.5, 0.01) var hook_set_efficiency: float = 1.0
## How well the hook stays in once set. Below 1 a fish can throw the hook on
## sudden moves (surges while running or under high tension, head shakes when
## it leaps) and a slack line loses it sooner; above 1 a slack line is
## forgiven longer. It never makes a fish impossible to lose (slack, snap and
## line-out escapes always apply).
@export_range(0.5, 1.5, 0.01) var hook_hold_strength: float = 1.0
## Fish lengths (cm) the hook fits well: inside the range the fit is 1.
## Outside it the fit falls off (see affinity_falloff). A fish SMALLER than
## the range has trouble taking the hook (hook-set misses); a fish LARGER
## than the range tears or bends it (poor hold).
@export var fish_size_affinity: Vector2 = Vector2(0.0, 10000.0)
## How fast the fit drops outside the range: fit = (ratio) ^ falloff, ratio =
## size / min or max / size. 0.5 = gentle, 1 = steep.
@export_range(0.1, 2.0, 0.05) var affinity_falloff: float = 0.5
## How much a too-small hook on a big fish hurts the hook SET (0 = not at
## all, 1 = as much as the fit). Bony big mouths make small hooks skid a bit.
@export_range(0.0, 1.0) var oversize_set_weight: float = 0.25
## How much a too-big hook on a small fish hurts the HOLD once it is set.
@export_range(0.0, 1.0) var undersize_hold_weight: float = 0.3

@export_group("Menu")
## One line for the Rod & Hook menu: what the hook is good (and bad) at.
@export var summary: String = ""
@export var icon_color: Color = Color(0.8, 0.82, 0.86)


## 0..1: how well a fish of this length fits the hook (1 = inside the range).
func get_size_fit(size_cm: float) -> float:
	if size_cm <= 0.0:
		return 1.0
	var lo: float = maxf(fish_size_affinity.x, 0.001)
	var hi: float = maxf(fish_size_affinity.y, lo)
	if size_cm < lo:
		return pow(size_cm / lo, affinity_falloff)
	if size_cm > hi:
		return pow(hi / size_cm, affinity_falloff)
	return 1.0


## Fit for setting the hook: mostly hurt by a fish too small for the hook.
func get_set_fit(size_cm: float) -> float:
	var fit: float = get_size_fit(size_cm)
	if size_cm > fish_size_affinity.y:
		return lerpf(1.0, fit, oversize_set_weight)
	return fit


## Fit for keeping the hook in: mostly hurt by a fish too big for the hook.
func get_hold_fit(size_cm: float) -> float:
	var fit: float = get_size_fit(size_cm)
	if size_cm < fish_size_affinity.x:
		return lerpf(1.0, fit, undersize_hold_weight)
	return fit


## Hold quality on a fish of this size (1 = neutral, below 1 it can be lost
## on sudden moves).
func get_hold(size_cm: float) -> float:
	return hook_hold_strength * get_hold_fit(size_cm)


static func size_name(value: HookSize) -> String:
	return ["Small", "Medium", "Large"][value]


const HOOK_PATH := "res://data/equipment/hook_%s.tres"
## Hook assumed for catch records saved before 0.9 (they had no hook field):
## the Medium Hook is the neutral hook on every fish then in the lake.
const LEGACY_ID := "medium"


## The hook with this id (as stored in a catch record), or null.
static func find(hook_id: String) -> HookData:
	if hook_id.is_empty():
		return null
	var path := HOOK_PATH % hook_id
	return load(path) as HookData if ResourceLoader.exists(path) else null
