class_name DayNightLighting
extends Node
## Lights the scene for the GameClock's time of day: sun height, colour and
## strength, sky colours, ambient light and the underwater look (darker at
## night). Kept simple on purpose - gameplay first.
##
## The camera director calls set_underwater() when the camera dives, so the
## sun gets its green underwater tint on top of the time-of-day colour.

@export var clock: GameClock
@export var sun: DirectionalLight3D
@export var world_environment: WorldEnvironment
## The underwater Environment (also used by the camera director).
@export var underwater_look: Environment
@export var underwater_tint: Color = Color(0.72, 0.95, 0.88)
@export var underwater_energy_factor: float = 0.7
## Darkest underwater ambient light at night, compared to daytime.
@export_range(0.0, 1.0) var night_underwater_brightness: float = 0.8
## Extra underwater ambient light at night (moonlight; keeps fish visible).
@export var night_underwater_ambient_boost: float = 1.6
@export_group("Location (1.0)")
## Set by the FishingSite from the location: shade, haze, a greener sky.
## 1 / white = the time-of-day keys unchanged.
@export var sun_energy_scale: float = 1.0
@export var sun_tint: Color = Color.WHITE
@export var ambient_energy_scale: float = 1.0
@export var sky_tint: Color = Color.WHITE

## Keyframes: hour -> [sun energy, sun colour, ambient energy, sky top, sky horizon, sun elevation (deg)].
const KEYS := [
	[0.0, 0.3, Color(0.55, 0.65, 0.95), 0.3, Color(0.02, 0.03, 0.08), Color(0.06, 0.08, 0.15), 38.0],
	[5.0, 0.32, Color(0.6, 0.62, 0.85), 0.3, Color(0.08, 0.1, 0.22), Color(0.4, 0.33, 0.38), 6.0],
	[6.5, 0.9, Color(1.0, 0.74, 0.52), 0.36, Color(0.24, 0.36, 0.6), Color(0.95, 0.74, 0.58), 12.0],
	[9.0, 1.4, Color(1.0, 0.9, 0.76), 0.52, Color(0.27, 0.45, 0.72), Color(0.84, 0.8, 0.72), 38.0],
	[13.0, 1.6, Color(1.0, 0.96, 0.88), 0.56, Color(0.26, 0.46, 0.76), Color(0.84, 0.82, 0.76), 62.0],
	[16.5, 1.35, Color(1.0, 0.84, 0.66), 0.5, Color(0.27, 0.43, 0.68), Color(0.88, 0.78, 0.66), 32.0],
	[18.3, 0.8, Color(1.0, 0.58, 0.34), 0.34, Color(0.2, 0.24, 0.45), Color(0.96, 0.55, 0.34), 7.0],
	[19.5, 0.32, Color(0.6, 0.55, 0.82), 0.3, Color(0.06, 0.07, 0.16), Color(0.24, 0.16, 0.26), 20.0],
	[24.0, 0.3, Color(0.55, 0.65, 0.95), 0.3, Color(0.02, 0.03, 0.08), Color(0.06, 0.08, 0.15), 38.0],
]

var _underwater: bool = false
var _azimuth: float = 0.0
var _uw_ambient: float = 1.0
var _uw_background: Color
var _uw_fog: Color
var _sky: ProceduralSkyMaterial
var _fog_color: Color = Color(0.72, 0.76, 0.78)
## Current sun colour/energy before any underwater tint (for tests).
var day_sun_color: Color = Color.WHITE
var day_sun_energy: float = 1.0


func _ready() -> void:
	if sun != null:
		var dir: Vector3 = -sun.global_basis.z
		_azimuth = atan2(dir.x, dir.z)
	if underwater_look != null:
		_uw_ambient = underwater_look.ambient_light_energy
		_uw_background = underwater_look.background_color
		_uw_fog = underwater_look.fog_light_color
	if world_environment != null and world_environment.environment != null and world_environment.environment.sky != null:
		_sky = world_environment.environment.sky.sky_material as ProceduralSkyMaterial
	if world_environment != null and world_environment.environment != null:
		_fog_color = world_environment.environment.fog_light_color
	_apply()


func _exit_tree() -> void:
	# The underwater Environment is a shared resource: leave it as it was.
	if underwater_look != null:
		underwater_look.ambient_light_energy = _uw_ambient
		underwater_look.background_color = _uw_background
		underwater_look.fog_light_color = _uw_fog


func _process(_delta: float) -> void:
	_apply()


func set_underwater(on: bool) -> void:
	_underwater = on
	_apply()


## 0 at night .. 1 at midday.
func get_daylight() -> float:
	var k: Array = _sample(clock.get_hour() if clock != null else 12.0)
	return clampf(inverse_lerp(0.3, 1.6, k[0]), 0.0, 1.0)


func _apply() -> void:
	var hour: float = clock.get_hour() if clock != null else 12.0
	var k: Array = _sample(hour)
	day_sun_energy = k[0] * sun_energy_scale
	day_sun_color = (k[1] as Color) * sun_tint
	if sun != null:
		sun.light_color = day_sun_color * underwater_tint if _underwater else day_sun_color
		sun.light_energy = day_sun_energy * underwater_energy_factor if _underwater else day_sun_energy
		var elevation: float = deg_to_rad(k[5])
		var dir := Vector3(sin(_azimuth) * cos(elevation), -sin(elevation), cos(_azimuth) * cos(elevation))
		sun.global_basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.FORWARD)
	if world_environment != null and world_environment.environment != null:
		world_environment.environment.ambient_light_energy = k[2] * ambient_energy_scale
		world_environment.environment.fog_light_color = _fog_color * lerpf(0.3, 1.0, get_daylight())
	if _sky != null:
		_sky.sky_top_color = (k[3] as Color) * sky_tint
		_sky.sky_horizon_color = (k[4] as Color) * sky_tint
		_sky.ground_horizon_color = (k[4] as Color) * sky_tint
	if underwater_look != null:
		var day: float = get_daylight()
		var b: float = lerpf(night_underwater_brightness, 1.0, day)
		# The sun is weak at night: ambient light makes up for it a little.
		underwater_look.ambient_light_energy = _uw_ambient * lerpf(night_underwater_ambient_boost, 1.0, day)
		underwater_look.background_color = _uw_background * b
		underwater_look.fog_light_color = _uw_fog * b


static func _sample(hour: float) -> Array:
	for i in KEYS.size() - 1:
		var a: Array = KEYS[i]
		var b: Array = KEYS[i + 1]
		if hour >= a[0] and hour <= b[0]:
			var t: float = smoothstep(0.0, 1.0, inverse_lerp(a[0], b[0], hour))
			return [lerpf(a[1], b[1], t), (a[2] as Color).lerp(b[2], t), lerpf(a[3], b[3], t),
					(a[4] as Color).lerp(b[4], t), (a[5] as Color).lerp(b[5], t), lerpf(a[6], b[6], t)]
	var last: Array = KEYS[KEYS.size() - 1]
	return [last[1], last[2], last[3], last[4], last[5], last[6]]
