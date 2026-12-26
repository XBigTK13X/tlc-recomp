class_name TlcMusicPlayer
extends Node

signal finished(handle: int, key: String)

const NO_HANDLE = 0

var pack: TlcPack = null
var player: AudioStreamPlayer
var seamless_loops = false
var _handle = NO_HANDLE
var _key = ""
var _last_handle = NO_HANDLE
var _muted = false
var _paused = false
var _held = false
var _waiting = false
var _looping = false
var _registered_streams: Dictionary = {}

func _init() -> void:
	player = AudioStreamPlayer.new()
	player.name = "Track"
	add_child(player)
	player.finished.connect(_on_track_ended)

func register_stream(key: String, stream: AudioStreamWAV) -> void:
	_registered_streams[key] = stream

func play(key: String, loop: bool = false) -> int:
	var stream: AudioStreamWAV = _registered_streams.get(key)
	if stream == null and pack != null:
		stream = pack.sound(key)
	if stream == null:
		push_error("TlcMusicPlayer: track " + key + " is not in the pack")
		return NO_HANDLE
	return play_stream(key, stream, loop)

func play_stream(key: String, stream: AudioStreamWAV, loop: bool = false) -> int:
	var replaced_handle = _handle
	var replaced_key = _key
	_release()
	_last_handle += 1
	var handle = _last_handle
	var is_silent = _muted or stream.data.is_empty()
	if not is_silent:
		_handle = handle
		_key = key
		_looping = loop
		player.stream = TlcSoundPool.looped_copy(stream) if loop and seamless_loops else _without_loop(stream)
		_waiting = _held
		if not _waiting:
			player.play()
		_apply_pause()
	if replaced_handle != NO_HANDLE:
		finished.emit(replaced_handle, replaced_key)
	if is_silent:
		finished.emit(handle, key)
	return handle

func stop() -> void:
	_complete_track()

func is_active(handle: int) -> bool:
	return handle != NO_HANDLE and handle == _handle

func is_idle() -> bool:
	return _handle == NO_HANDLE

func current_key() -> String:
	return _key

func position_seconds() -> float:
	return player.get_playback_position()

func set_muted(muted: bool) -> void:
	_muted = muted
	player.volume_linear = 0.0 if muted else 1.0

func is_muted() -> bool:
	return _muted

func pause() -> void:
	_paused = true
	_apply_pause()

func resume() -> void:
	_paused = false
	_apply_pause()

func is_paused() -> bool:
	return _paused

func set_held(on: bool) -> void:
	_held = on
	_apply_pause()

func is_held() -> bool:
	return _held

func _apply_pause() -> void:
	if not _waiting:
		player.stream_paused = _paused or _held
	elif not _paused and not _held:
		_waiting = false
		player.play()

static func _without_loop(stream: AudioStreamWAV) -> AudioStreamWAV:
	if stream.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		return stream
	var single_pass: AudioStreamWAV = stream.duplicate()
	single_pass.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return single_pass

func _release() -> void:
	_handle = NO_HANDLE
	_key = ""
	_looping = false
	_waiting = false
	player.stop()
	player.stream = null

func is_looping() -> bool:
	return _looping

func _on_track_ended() -> void:
	if _looping:
		player.play()
		_apply_pause()
	else:
		_complete_track()

func _complete_track() -> void:
	if _handle == NO_HANDLE:
		return
	var handle = _handle
	var key = _key
	_release()
	finished.emit(handle, key)
