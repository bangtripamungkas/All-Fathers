extends CanvasLayer
## Loading screen between scenes (1.2.1). Autoload "SceneLoader".
##
## go_to(path, title, subtitle, image) fades in a full-screen card (the
## location's picture, name, local name, a fishing tip and a progress bar),
## frees the current scene FIRST (so the house and the fishing ground are
## never in memory together - lower peak memory on small devices), loads the
## new scene in the background (ResourceLoader threaded request), switches
## to it, keeps the card up while the new scene builds its scenery and its
## first frames settle, then fades out. Input is blocked meanwhile.
##
## Used by FishingSite.start_trip (house -> fishing ground, ground -> ground)
## and FishingUI.go_home.

signal finished(path: String)

enum Phase { IDLE, FADE_IN, UNLOAD, LOADING, SETTLING, FADE_OUT }

## Seconds for the fades.
@export var fade_time: float = 0.25
## The card stays at least this long (no flash on fast devices).
@export var min_show_time: float = 1.2
## Frames to wait after the new scene is in, before fading out (its _ready
## work and first shader compiles happen here).
@export var settle_frames: int = 10

const TIPS := [
	"Earthworms suit almost every fish. Try bread for the bottom feeders.",
	"Fish run hard when hooked: REEL OUT when the tension turns red.",
	"Steer the rod against a fish's run to turn it around.",
	"A slack line lets a tired fish rest - but too slack and it slips away.",
	"Different fish wake up at different times of day.",
	"Cast farther for the bigger fish in deeper water.",
	"Twitch the bait now and then, then let it rest.",
	"Watch for bubbles and ripples - fish gather there.",
]

var phase: Phase = Phase.IDLE
var target_path: String = ""

var _root: Control
var _image: TextureRect
var _title: Label
var _subtitle: Label
var _tip: Label
var _bar: ProgressBar
var _status: Label
var _t: float = 0.0
var _shown: float = 0.0
var _frames: int = 0
var _threaded: bool = false


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false
	set_process(false)


func is_loading() -> bool:
	return phase != Phase.IDLE


## Loads the scene at path behind the loading card. False if a load is
## already running.
func go_to(path: String, title: String = "", subtitle: String = "", image: Texture2D = null) -> bool:
	if phase != Phase.IDLE or path.is_empty():
		return false
	target_path = path
	_title.text = title
	_subtitle.text = subtitle
	_subtitle.visible = not subtitle.is_empty()
	_image.texture = image
	_image.visible = image != null
	_tip.text = "Tip: " + TIPS[randi() % TIPS.size()]
	_bar.value = 0.0
	_status.text = "Loading..."
	_root.modulate.a = 0.0
	_root.visible = true
	_t = 0.0
	_shown = 0.0
	_frames = 0
	phase = Phase.FADE_IN
	set_process(true)
	return true


func _process(delta: float) -> void:
	_t += delta
	_shown += delta
	match phase:
		Phase.FADE_IN:
			_root.modulate.a = clampf(_t / fade_time, 0.0, 1.0)
			if _t >= fade_time:
				_root.modulate.a = 1.0
				# Free the old scene first: never both scenes in memory.
				get_tree().unload_current_scene()
				_frames = 0
				phase = Phase.UNLOAD
		Phase.UNLOAD:
			_frames += 1
			if _frames >= 2:
				_threaded = ResourceLoader.load_threaded_request(target_path, "PackedScene") == OK
				phase = Phase.LOADING
		Phase.LOADING:
			_poll_load()
		Phase.SETTLING:
			_frames += 1
			_bar.value = lerpf(_bar.value, 1.0, 0.25)
			if get_tree().current_scene != null and _frames >= settle_frames and _shown >= min_show_time:
				_bar.value = 1.0
				_t = 0.0
				phase = Phase.FADE_OUT
		Phase.FADE_OUT:
			_root.modulate.a = 1.0 - clampf(_t / fade_time, 0.0, 1.0)
			if _t >= fade_time:
				_root.visible = false
				phase = Phase.IDLE
				set_process(false)
				finished.emit(target_path)


func _poll_load() -> void:
	var packed: PackedScene
	if _threaded:
		var progress: Array = []
		var status: int = ResourceLoader.load_threaded_get_status(target_path, progress)
		if not progress.is_empty():
			_bar.value = maxf(_bar.value, 0.85 * float(progress[0]))
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			packed = ResourceLoader.load_threaded_get(target_path) as PackedScene
	if packed == null:
		# Threaded loading failed or is unavailable: load on this thread.
		push_warning("SceneLoader: threaded load failed for %s, loading directly." % target_path)
		packed = load(target_path) as PackedScene
	if packed == null:
		push_error("SceneLoader: cannot load %s" % target_path)
		_status.text = "Could not load the scene."
		return
	_bar.value = maxf(_bar.value, 0.85)
	_status.text = "Preparing..."
	get_tree().change_scene_to_packed(packed)
	_frames = 0
	phase = Phase.SETTLING


## Nothing reaches the game while the card is up.
func _input(event: InputEvent) -> void:
	if phase != Phase.IDLE:
		get_viewport().set_input_as_handled()


func _build() -> void:
	_root = Control.new()
	_root.name = "LoadingScreen"
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.07, 0.05)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_image = TextureRect.new()
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_image)
	_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Warm shade, darker toward the bottom where the text sits.
	var grad := Gradient.new()
	grad.set_color(0, Color(0.08, 0.05, 0.02, 0.15))
	grad.set_color(1, Color(0.06, 0.04, 0.02, 0.92))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.5, 0.2)
	tex.fill_to = Vector2(0.5, 1.0)
	var shade_rect := TextureRect.new()
	shade_rect.texture = tex
	shade_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade_rect.stretch_mode = TextureRect.STRETCH_SCALE
	shade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade_rect)
	shade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 6)
	_root.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_left = 48
	box.offset_right = -48
	box.offset_top = -210
	box.offset_bottom = -40
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_title = _label(box, 40, Color(1.0, 0.95, 0.85))
	_subtitle = _label(box, 20, Color(0.95, 0.8, 0.55))
	_tip = _label(box, 17, Color(1, 1, 1, 0.8))
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	box.add_child(spacer)
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 10)
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(1, 1, 1, 0.15)
	bar_bg.set_corner_radius_all(5)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(0.95, 0.72, 0.32)
	bar_fill.set_corner_radius_all(5)
	_bar.add_theme_stylebox_override("background", bar_bg)
	_bar.add_theme_stylebox_override("fill", bar_fill)
	box.add_child(_bar)
	_status = _label(box, 14, Color(1, 1, 1, 0.55))


func _label(parent: Control, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l
