extends Node2D

signal track_finished(track_index: int)
signal event_stepped(event_index: int, event_data: Dictionary)

@export var default_fps: float = 12.0

var cel_textures: Array[Texture2D] = []
var sheet_manifest: Dictionary = {}
var current_source: String = ""
var current_res_id: int = 0

var _cel_sprite: Sprite2D = null
var _tick_timer: Timer = null
var _tracks: Array = []
var _active_track_index: int = 0
var _active_event_index: int = 0
var _is_looping: bool = false
var _is_playing: bool = false
var _current_event: Dictionary = {}

func _ready():
	_cel_sprite = get_node_or_null("CelSprite")
	if _cel_sprite == null:
		_cel_sprite = Sprite2D.new()
		_cel_sprite.name = "CelSprite"
		_cel_sprite.centered = false
		add_child(_cel_sprite)
	_tick_timer = Timer.new()
	_tick_timer.name = "TickTimer"
	_tick_timer.one_shot = false
	_tick_timer.wait_time = 1.0 / maxf(default_fps, 1.0)
	add_child(_tick_timer)
	_tick_timer.timeout.connect(_on_tick_timeout)

func load_sheet(source_name: String, res_id: int) -> bool:
	stop()
	current_source = source_name
	current_res_id = res_id
	sheet_manifest = GameData.get_sprite_manifest(source_name, res_id)
	cel_textures = GameData.get_sprite_cel_textures(source_name, res_id)
	_tracks = sheet_manifest.get("tracks", [])
	_active_track_index = 0
	_active_event_index = 0
	_current_event = {}
	if not cel_textures.is_empty() and _cel_sprite != null:
		_cel_sprite.texture = cel_textures[0]
		_cel_sprite.position = Vector2.ZERO
	elif _cel_sprite != null:
		_cel_sprite.texture = null
	return not sheet_manifest.is_empty()

func get_track_count() -> int:
	return _tracks.size()

func get_cel_count() -> int:
	return cel_textures.size()

func get_current_event() -> Dictionary:
	return _current_event

func get_active_event_index() -> int:
	return _active_event_index

func show_cel(cel_index: int):
	if _cel_sprite == null:
		return
	if cel_index >= 0 and cel_index < cel_textures.size():
		_cel_sprite.texture = cel_textures[cel_index]

func set_fps(fps_value: float):
	default_fps = maxf(fps_value, 1.0)
	if _tick_timer != null:
		_tick_timer.wait_time = 1.0 / default_fps

func play_track(track_index: int, loop: bool = false, fps_override: float = -1.0):
	if track_index < 0 or track_index >= _tracks.size():
		return
	_active_track_index = track_index
	_active_event_index = 0
	_is_looping = loop
	_is_playing = true
	if fps_override > 0.0:
		set_fps(fps_override)
	else:
		set_fps(default_fps)
	var events = _get_track_events(_active_track_index)
	if events.is_empty():
		_is_playing = false
		if _tick_timer != null:
			_tick_timer.stop()
		track_finished.emit(_active_track_index)
		return
	_apply_event(events[0])
	if _tick_timer != null:
		_tick_timer.start()

func stop():
	_is_playing = false
	if _tick_timer != null:
		_tick_timer.stop()

func _get_track_events(track_index: int) -> Array:
	if track_index < 0 or track_index >= _tracks.size():
		return []
	var track_entry = _tracks[track_index]
	if track_entry is Dictionary:
		return track_entry.get("events", [])
	if track_entry is Array:
		return track_entry
	return []

func _apply_event(event_data: Dictionary):
	_current_event = event_data
	var offset_x = float(event_data.get("x", 0))
	var offset_y = float(event_data.get("y", 0))
	if _cel_sprite != null:
		_cel_sprite.position = Vector2(offset_x, offset_y)
		var cel_or_cmd = int(event_data.get("cel_or_cmd", -1))
		if cel_or_cmd >= 0 and cel_or_cmd < cel_textures.size():
			_cel_sprite.texture = cel_textures[cel_or_cmd]
	event_stepped.emit(_active_event_index, event_data)

func _on_tick_timeout():
	if not _is_playing:
		return
	var events = _get_track_events(_active_track_index)
	if events.is_empty():
		stop()
		track_finished.emit(_active_track_index)
		return
	_active_event_index += 1
	if _active_event_index >= events.size():
		if _is_looping:
			_active_event_index = 0
		else:
			stop()
			track_finished.emit(_active_track_index)
			return
	_apply_event(events[_active_event_index])
