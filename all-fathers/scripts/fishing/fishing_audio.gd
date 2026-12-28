class_name FishingAudio
extends Node
## Plays fishing sounds in response to the FishingController's signals.
## Uses generated placeholder sounds; swap in real audio files later by
## assigning streams to the exported slots (leave empty to use placeholders).

@export var controller: FishingController
@export_range(-40.0, 6.0) var volume_db: float = -4.0
@export_range(-40.0, 6.0) var ambience_volume_db: float = -16.0
@export_range(-40.0, 6.0) var underwater_volume_db: float = -10.0

@export_group("Custom sounds (optional)")
@export var cast_sound: AudioStream
@export var splash_sound: AudioStream
@export var nibble_sound: AudioStream
@export var bite_sound: AudioStream
@export var catch_sound: AudioStream
@export var escape_sound: AudioStream
@export var ambience_sound: AudioStream
@export var underwater_ambience_sound: AudioStream
@export var bubbles_sound: AudioStream

var _players: Dictionary = {}
var _ambience: AudioStreamPlayer
var _underwater: AudioStreamPlayer
var _fade: Tween


func _ready() -> void:
	_add("cast", cast_sound if cast_sound else PlaceholderSfx.whoosh())
	_add("splash", splash_sound if splash_sound else PlaceholderSfx.splash())
	_add("small_splash", PlaceholderSfx.splash(0.25, 0.5))
	_add("nibble", nibble_sound if nibble_sound else PlaceholderSfx.plip())
	_add("bite", bite_sound if bite_sound else PlaceholderSfx.bite_bell())
	_add("catch", catch_sound if catch_sound else PlaceholderSfx.catch_jingle())
	_add("escape", escape_sound if escape_sound else PlaceholderSfx.escape_bloop())
	_add("bubbles", bubbles_sound if bubbles_sound else PlaceholderSfx.bubbles())
	_ambience = _add("ambience", ambience_sound if ambience_sound else PlaceholderSfx.lake_ambience())
	_ambience.volume_db = ambience_volume_db
	_ambience.play()
	_underwater = _add("underwater", underwater_ambience_sound if underwater_ambience_sound else PlaceholderSfx.underwater_ambience())
	_underwater.volume_db = -60.0
	_underwater.play()

	if controller == null:
		return
	controller.cast_released.connect(func(_p: float) -> void: play("cast"))
	controller.cast_landed.connect(func(_d: float) -> void: play("splash"))
	controller.nibbled.connect(func() -> void: play("nibble"))
	controller.fish_bit.connect(func(_f: FishData) -> void: play("bite"))
	controller.fish_surged.connect(func() -> void: play("small_splash"))
	controller.fish_caught.connect(func(_f: FishData, _s: float) -> void: play("catch"))
	controller.fish_escaped.connect(func(_f: FishData, _r: String) -> void: play("escape"))


func play(sound_name: String) -> void:
	var player: AudioStreamPlayer = _players.get(sound_name)
	if player != null:
		player.play()


## Cross-fades between the lake ambience and the muffled underwater one.
func set_underwater(on: bool) -> void:
	if _fade != null:
		_fade.kill()
	_fade = create_tween().set_parallel(true)
	_fade.tween_property(_ambience, "volume_db", -40.0 if on else ambience_volume_db, 0.4)
	_fade.tween_property(_underwater, "volume_db", underwater_volume_db if on else -60.0, 0.4)


## For tests: the name of every sound that exists.
func get_sound_names() -> Array:
	return _players.keys()


func _add(sound_name: String, stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = sound_name.to_pascal_case() + "Player"
	player.stream = stream
	player.volume_db = volume_db
	add_child(player)
	_players[sound_name] = player
	return player
