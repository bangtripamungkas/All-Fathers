class_name FishThumbnails
extends SubViewport
## Small side-on pictures of fish species for lists (the TOP 3 panel).
## Each species is rendered once, from its real model, into a cached
## texture (shared by every list, for the whole session). The viewport only
## draws while a picture is being made, so it costs nothing afterwards.

signal thumbnail_ready(species_id: String, texture: Texture2D)

## Picture size in pixels (wide: fish are long).
@export var picture_size: Vector2i = Vector2i(176, 72)

static var _cache: Dictionary = {}  # species id -> Texture2D

var _queue: Array[FishData] = []
var _busy: bool = false
var _camera: Camera3D
var _holder: Node3D


func _init() -> void:
	own_world_3d = true
	transparent_bg = true
	handle_input_locally = false
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED


func _ready() -> void:
	size = picture_size
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.88, 0.92)
	e.ambient_light_energy = 0.75
	env.environment = e
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(-0.7, 0.5, 0.0)
	key.light_energy = 1.3
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation = Vector3(-0.3, -2.4, 0.0)
	fill.light_energy = 0.45
	fill.light_color = Color(0.7, 0.8, 1.0)
	add_child(fill)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.current = true
	add_child(_camera)
	_holder = Node3D.new()
	add_child(_holder)


## The cached picture of this species, or null if it is not made yet (it is
## then queued; thumbnail_ready fires when it is done).
func get_thumbnail(fish: FishData) -> Texture2D:
	if fish == null:
		return null
	var key := String(fish.id)
	if _cache.has(key):
		return _cache[key]
	if not _queue.has(fish):
		_queue.append(fish)
		if not _busy:
			_render_next.call_deferred()
	return null


static func has_thumbnail(species_id: String) -> bool:
	return _cache.has(species_id)


func _render_next() -> void:
	if _queue.is_empty() or not is_inside_tree():
		_busy = false
		return
	_busy = true
	var fish: FishData = _queue.pop_front()
	var key := String(fish.id)
	if _cache.has(key) or fish.model_scene == null:
		_render_next()
		return
	var model := fish.model_scene.instantiate() as Node3D
	_holder.add_child(model)
	# A typical adult, head to the left, flank to the camera.
	var size_cm: float = lerpf(fish.min_size_cm, fish.max_size_cm, 0.6)
	model.scale = fish.get_body_scale(size_cm)
	if model is FishModel:
		(model as FishModel).set_size_morph(fish.get_size_morph(size_cm))
	model.rotation.y = -PI * 0.5
	var box: AABB = model.transform * CatchStage._model_box(model)
	if box.size == Vector3.ZERO:
		box = AABB(Vector3(-0.5, -0.15, -0.1), Vector3(1.0, 0.3, 0.2))
	# Fins grow beyond the mesh box a little: leave a margin.
	var center: Vector3 = box.get_center()
	var aspect: float = float(picture_size.x) / float(picture_size.y)
	_camera.size = maxf(box.size.y * 1.35, box.size.x * 1.12 / aspect)
	_camera.near = 0.01
	_camera.far = 50.0
	_camera.global_transform = Transform3D(Basis.IDENTITY, center + Vector3(0.0, 0.0, 10.0))
	render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		_busy = false
		return
	var image := get_texture().get_image()
	if image != null and not image.is_empty():
		var tex := ImageTexture.create_from_image(image)
		_cache[key] = tex
		thumbnail_ready.emit(key, tex)
	model.queue_free()
	_render_next()
