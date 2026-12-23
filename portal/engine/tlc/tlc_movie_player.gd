class_name TlcMoviePlayer
extends Control

signal finished

enum Ending { HIDE, BLACK, HOLD }

const DEFAULT_MOVIE_ENTRY = "movies/surf.ogv"

var player: VideoStreamPlayer
var _playing = false
var _ending = Ending.HIDE
var _has_picture = false
var _black: ColorRect
var _held: TextureRect
var _stage: TlcStage = null
var _surface: TextureRect = null

func _init() -> void:
	name = "MoviePlayer"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_black = ColorRect.new()
	_black.name = "Black"
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.visible = false
	add_child(_black)
	_held = TextureRect.new()
	_held.name = "HeldFrame"
	_held.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_held.set_anchors_preset(Control.PRESET_FULL_RECT)
	_held.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_held)
	player = VideoStreamPlayer.new()
	player.name = "Video"
	player.expand = true
	player.set_anchors_preset(Control.PRESET_FULL_RECT)
	player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player.bus = &"Master"
	add_child(player)
	player.finished.connect(_on_video_finished)

func is_playing() -> bool:
	return _playing

func position_seconds() -> float:
	return player.stream_position

func has_picture() -> bool:
	return _has_picture

func shows_black() -> bool:
	return _black.visible

func held_frame() -> Texture2D:
	return _held.texture

func stage_surface() -> TextureRect:
	return _surface

func play(pack: TlcPack, entry: String = DEFAULT_MOVIE_ENTRY, ending: Ending = Ending.HIDE, stage: TlcStage = null) -> void:
	if _playing:
		skip()
		_cover(null)
	var movie_path = ""
	if pack != null:
		movie_path = pack.cache_entry(entry)
	_ending = ending
	_use_stage(stage)
	if movie_path.is_empty():
		_finish()
		return
	var stream = VideoStreamTheora.new()
	stream.file = movie_path
	player.stream = stream
	_playing = true
	_has_picture = false
	player.self_modulate.a = 0.0
	visible = true
	_refresh_surface()
	player.get_video_texture().changed.connect(_on_first_picture, CONNECT_ONE_SHOT)
	player.play()

func skip() -> void:
	if not _playing:
		return
	_end(null)

func release() -> void:
	_playing = false
	_has_picture = false
	player.stop()
	_black.visible = false
	_held.texture = null
	visible = false
	_use_stage(null)

func pause() -> void:
	player.paused = true

func resume() -> void:
	player.paused = false

func video_size() -> Vector2:
	var texture = player.get_video_texture()
	if texture == null:
		return Vector2.ZERO
	return texture.get_size()

func _on_video_finished() -> void:
	if _playing:
		_end(player.get_video_texture() if _has_picture else null)

func _on_first_picture() -> void:
	if not _playing:
		return
	_has_picture = true
	player.self_modulate.a = 1.0
	_black.visible = false
	_held.texture = null
	_refresh_surface()

func _cover(frame: Texture2D) -> void:
	_held.texture = frame
	_black.visible = frame == null
	visible = true
	_refresh_surface()

func _end(last_frame: Texture2D) -> void:
	_playing = false
	_has_picture = false
	player.stop()
	player.self_modulate.a = 0.0
	_cover(last_frame if _ending != Ending.BLACK else null)
	_finish()

func _use_stage(stage: TlcStage) -> void:
	if is_instance_valid(_stage) and _stage == stage and is_instance_valid(_surface):
		return
	if is_instance_valid(_stage) and _stage.tree_exiting.is_connected(release):
		_stage.tree_exiting.disconnect(release)
	if is_instance_valid(_surface):
		_surface.visible = false
		_surface.queue_free()
	_stage = stage
	_surface = null
	_held.visible = stage == null
	player.modulate.a = 1.0 if stage == null else 0.0
	if stage == null:
		return
	_surface = TextureRect.new()
	_surface.name = "MovieSurface"
	_surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_surface.size = Vector2(stage.native_size)
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.visible = false
	stage.add_child(_surface)
	stage.move_child(_surface, stage.stamp_layer.get_index())
	stage.tree_exiting.connect(release)

func _refresh_surface() -> void:
	if not is_instance_valid(_surface):
		return
	_surface.texture = player.get_video_texture() if _has_picture else _held.texture
	_surface.visible = _surface.texture != null

func _finish() -> void:
	finished.emit()
	if not _playing and _ending == Ending.HIDE:
		release()
