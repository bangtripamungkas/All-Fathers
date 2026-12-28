extends Node
## Graphics settings for weak devices (Android 1.0.1). Autoload "GraphicsManager".
##
## - 3D render scale: the 3D world can render below screen resolution while
##   the UI stays sharp. Auto on mobile: at most ~1080 lines tall on the high
##   profile and ~720 on the low profile (bilinear upscale). Desktop: 100%.
## - Quality profile: feeds LocationEnvironment.quality_override (fewer
##   plants / stones, smaller fish budget on low). Auto on mobile: the first
##   run measures the frame rate for a few seconds and picks LOW below
##   low_below_fps, else HIGH; the result is saved.
## - Shadows: the main sun's shadows. Auto: on for HIGH, off for LOW (they
##   double the draw calls). The overlay can force them on or off.
##
## Everything is saved in user://graphics.cfg. The debug overlay changes it.

signal changed

const SAVE_PATH := "user://graphics.cfg"
## Render scale steps the debug overlay cycles through (-1 = auto).
const SCALE_STEPS: Array[float] = [-1.0, 1.0, 0.85, 0.7, 0.55, 0.4]

## 3D render height caps for the automatic scale (physical pixels).
@export var auto_height_high: float = 1080.0
@export var auto_height_low: float = 720.0
## Auto-detect: seconds to wait after the first scene appears, then seconds
## to measure. Below low_below_fps average the device counts as low.
@export var detect_warmup: float = 2.5
@export var detect_time: float = 3.0
@export var low_below_fps: float = 45.0

## -1 = auto, else the fraction of the screen resolution the 3D renders at.
var render_scale: float = -1.0
## The player's (or tester's) choice: -1 = auto, 0 = high, 1 = low.
var quality: int = -1
## Result of the automatic detection: -1 = not measured yet, 0 high, 1 low.
var detected_quality: int = -1
## -1 = auto (on for HIGH, off for LOW), 0 = off, 1 = on.
var shadow_mode: int = -1
## Detect even on desktop (tests).
var detect_on_desktop: bool = false

var _detect_clock: float = 0.0
var _detect_frames: int = 0
var _detect_scene: Node


func _ready() -> void:
	_load()
	_apply_quality()
	get_tree().node_added.connect(_on_node_added)
	get_tree().root.size_changed.connect(apply_render_scale)
	apply_render_scale()


func _process(delta: float) -> void:
	if not _is_detecting():
		return
	var scene: Node = get_tree().current_scene
	if scene == null:
		return
	if scene != _detect_scene:
		# A scene change (loading hitch) restarts the measurement.
		_detect_scene = scene
		_detect_clock = 0.0
		_detect_frames = 0
	_detect_clock += delta
	if _detect_clock < detect_warmup:
		return
	_detect_frames += 1
	if _detect_clock < detect_warmup + detect_time:
		return
	var fps: float = _detect_frames / maxf(_detect_clock - detect_warmup, 0.001)
	detected_quality = 1 if fps < low_below_fps else 0
	print("GraphicsManager: measured %.1f FPS -> %s profile" % [fps, "LOW" if detected_quality == 1 else "HIGH"])
	_apply_quality()
	apply_render_scale()
	save()
	changed.emit()


func _is_detecting() -> bool:
	return quality < 0 and detected_quality < 0 and (OS.has_feature("mobile") or detect_on_desktop)


func is_detecting() -> bool:
	return _is_detecting()


## The profile in use: 0 high, 1 low.
func effective_quality() -> int:
	return 1 if LocationEnvironment.is_low_quality() else 0


## The 3D render scale in use (0..1).
func effective_render_scale() -> float:
	if render_scale > 0.0:
		return render_scale
	if not OS.has_feature("mobile"):
		return 1.0
	var size: Vector2i = DisplayServer.window_get_size()
	var height: float = float(mini(size.x, size.y))
	if height <= 0.0:
		return 1.0
	var cap: float = auto_height_low if effective_quality() == 1 else auto_height_high
	return clampf(cap / height, 0.4, 1.0)


func apply_render_scale() -> void:
	var root: Window = get_tree().root
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale = effective_render_scale()


func cycle_render_scale() -> void:
	var i: int = SCALE_STEPS.find(render_scale)
	render_scale = SCALE_STEPS[(i + 1) % SCALE_STEPS.size()]
	apply_render_scale()
	save()
	changed.emit()


## Auto -> High -> Low -> Auto. Auto also forgets the measured result, so
## the next run (or this one) measures again. Scenery follows on the next
## scene load; the render scale changes at once.
func cycle_quality() -> void:
	if quality == -1:
		quality = 0
	elif quality == 0:
		quality = 1
	else:
		quality = -1
		detected_quality = -1
		_detect_clock = 0.0
		_detect_frames = 0
	_apply_quality()
	apply_render_scale()
	save()
	changed.emit()


## Whether the sun casts shadows now.
func effective_shadows() -> bool:
	if shadow_mode >= 0:
		return shadow_mode == 1
	return effective_quality() == 0


## Auto -> On -> Off -> Auto.
func cycle_shadows() -> void:
	shadow_mode = 1 if shadow_mode == -1 else (0 if shadow_mode == 1 else -1)
	apply_shadows()
	save()
	changed.emit()


func set_shadow_mode(value: int) -> void:
	shadow_mode = value
	apply_shadows()
	save()
	changed.emit()


func apply_shadows() -> void:
	for light in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		_apply_shadow(light as DirectionalLight3D)


func _apply_quality() -> void:
	LocationEnvironment.quality_override = quality if quality >= 0 else detected_quality
	if is_inside_tree():
		apply_shadows()


func _on_node_added(node: Node) -> void:
	if node is DirectionalLight3D:
		_apply_shadow(node as DirectionalLight3D)


func _apply_shadow(light: DirectionalLight3D) -> void:
	if light.get_viewport() != get_tree().root:
		return  # preview stages in SubViewports keep their own setup
	if not light.has_meta("scene_shadow"):
		light.set_meta("scene_shadow", light.shadow_enabled)
	light.shadow_enabled = effective_shadows() and bool(light.get_meta("scene_shadow"))


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "render_scale", render_scale)
	cfg.set_value("graphics", "quality", quality)
	cfg.set_value("graphics", "detected_quality", detected_quality)
	cfg.set_value("graphics", "shadow_mode", shadow_mode)
	cfg.save(SAVE_PATH)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	render_scale = float(cfg.get_value("graphics", "render_scale", -1.0))
	quality = int(cfg.get_value("graphics", "quality", -1))
	detected_quality = int(cfg.get_value("graphics", "detected_quality", -1))
	shadow_mode = int(cfg.get_value("graphics", "shadow_mode", -1))
