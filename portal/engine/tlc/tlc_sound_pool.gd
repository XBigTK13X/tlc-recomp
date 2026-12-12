class_name TlcSoundPool
extends Node

signal finished(handle: int, key: String)

const VOICE_COUNT = 6
const NO_HANDLE = 0

class Request:
	extends RefCounted

	var handle = 0
	var key = ""
	var stream: AudioStreamWAV = null
	var category = TlcSoundChannel.Category.EFFECT

var pack: TlcPack = null
var players: Array[AudioStreamPlayer] = []
var _voices: Array[Request] = []
var _queue: Array[Request] = []
var _paused = false
var _last_handle = NO_HANDLE
var _muted_categories: Dictionary = {}
var _registered_streams: Dictionary = {}

func _init() -> void:
	_voices.resize(VOICE_COUNT)
	for voice_index in VOICE_COUNT:
		var player = AudioStreamPlayer.new()
		player.name = "Voice" + str(voice_index)
		add_child(player)
		player.finished.connect(_complete_voice.bind(voice_index))
		players.append(player)

func register_stream(key: String, stream: AudioStreamWAV) -> void:
	_registered_streams[key] = stream

func play(key: String, category: TlcSoundChannel.Category = TlcSoundChannel.Category.EFFECT) -> int:
	var stream: AudioStreamWAV = _registered_streams.get(key)
	if stream == null and pack != null:
		stream = pack.sound(key)
	if stream == null:
		push_error("TlcSoundPool: sound " + key + " is not in the pack")
		return NO_HANDLE
	return play_stream(key, stream, category)

func play_stream(key: String, stream: AudioStreamWAV, category: TlcSoundChannel.Category = TlcSoundChannel.Category.EFFECT) -> int:
	var request = Request.new()
	_last_handle += 1
	request.handle = _last_handle
	request.key = key
	request.stream = stream
	request.category = category
	if is_category_muted(category) or stream.data.is_empty():
		finished.emit(request.handle, key)
		return request.handle
	var voice_index = _voices.find(null)
	if voice_index < 0:
		_queue.append(request)
	else:
		_start(voice_index, request)
	return request.handle

func stop(handle: int) -> void:
	for queue_index in _queue.size():
		if _queue[queue_index].handle == handle:
			var queued: Request = _queue.pop_at(queue_index)
			finished.emit(queued.handle, queued.key)
			return
	var voice_index = _voice_of(handle)
	if voice_index >= 0:
		_complete_voice(voice_index)

func stop_all() -> void:
	var stopped: Array[Request] = []
	for voice_index in VOICE_COUNT:
		if _voices[voice_index] != null:
			stopped.append(_voices[voice_index])
			_release(voice_index)
	stopped.sort_custom(func(first, second): return first.handle < second.handle)
	stopped.append_array(_queue)
	_queue.clear()
	for request in stopped:
		finished.emit(request.handle, request.key)

func is_active(handle: int) -> bool:
	return _voice_of(handle) >= 0 or queued_handles().has(handle)

func is_idle() -> bool:
	return playing_handles().is_empty()

func playing_handles() -> Array[int]:
	var handles: Array[int] = []
	for request in _voices:
		if request != null:
			handles.append(request.handle)
	handles.sort()
	return handles

func queued_handles() -> Array[int]:
	var handles: Array[int] = []
	for request in _queue:
		handles.append(request.handle)
	return handles

func set_category_muted(category: TlcSoundChannel.Category, muted: bool) -> void:
	_muted_categories[category] = muted
	if not muted:
		return
	var dropped: Array[Request] = []
	var kept: Array[Request] = []
	for request in _queue:
		if request.category == category:
			dropped.append(request)
		else:
			kept.append(request)
	_queue = kept
	for request in dropped:
		finished.emit(request.handle, request.key)

func is_category_muted(category: TlcSoundChannel.Category) -> bool:
	return bool(_muted_categories.get(category, false))

func pause() -> void:
	_paused = true
	for player in players:
		player.stream_paused = true

func resume() -> void:
	_paused = false
	for player in players:
		player.stream_paused = false

func is_paused() -> bool:
	return _paused

func _voice_of(handle: int) -> int:
	for voice_index in VOICE_COUNT:
		if _voices[voice_index] != null and _voices[voice_index].handle == handle:
			return voice_index
	return -1

func _start(voice_index: int, request: Request) -> void:
	_voices[voice_index] = request
	var player = players[voice_index]
	player.stream = request.stream
	player.play()
	player.stream_paused = _paused

func _release(voice_index: int) -> void:
	_voices[voice_index] = null
	players[voice_index].stop()
	players[voice_index].stream = null

func _complete_voice(voice_index: int) -> void:
	var request = _voices[voice_index]
	if request == null:
		return
	_release(voice_index)
	if not _queue.is_empty():
		_start(voice_index, _queue.pop_front())
	finished.emit(request.handle, request.key)
