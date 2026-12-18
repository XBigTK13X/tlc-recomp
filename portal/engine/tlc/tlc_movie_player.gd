class_name TlcMoviePlayer
extends Control

signal finished

const DEFAULT_MOVIE_ENTRY = "movies/surf.ogv"

var player: VideoStreamPlayer
var _playing = false

func _init() -> void:
	name = "MoviePlayer"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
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

func play(pack: TlcPack, entry: String = DEFAULT_MOVIE_ENTRY) -> void:
	if _playing:
		skip()
	var movie_path = ""
	if pack != null:
		movie_path = pack.cache_entry(entry)
	if movie_path.is_empty():
		finished.emit()
		return
	var stream = VideoStreamTheora.new()
	stream.file = movie_path
	player.stream = stream
	_playing = true
	visible = true
	player.play()

func skip() -> void:
	if not _playing:
		return
	_end()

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
		_end()

func _end() -> void:
	_playing = false
	player.stop()
	visible = false
	finished.emit()
