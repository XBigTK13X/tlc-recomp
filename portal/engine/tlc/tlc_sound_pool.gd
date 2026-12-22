class_name TlcSoundPool
extends Node

signal finished(handle: int, key: String)

const VOICE_COUNT = 6
const NO_HANDLE = 0
const SILENT_DB = -80.0

class Request:
	extends RefCounted

	var handle = 0
	var key = ""
	var stream: AudioStreamWAV = null
	var category = TlcSoundChannel.Category.EFFECT
	var volume_db = 0.0

var voice_count: int:
	get:
		return _voices.size()
	set(value):
		set_voice_count(value)

var pack: TlcPack = null
var players: Array[AudioStreamPlayer] = []
var _voices: Array[Request] = []
var _queue: Array[Request] = []
var _paused = false
var _last_handle = NO_HANDLE
var _muted_categories: Dictionary = {}
var _registered_streams: Dictionary = {}

func _init() -> void:
	_build_voices(VOICE_COUNT)

func set_voice_count(count: int) -> void:
	if count == voice_count:
		return
	if count < 1 or not _voices.all(func(request): return request == null):
		push_error("TlcSoundPool: voice count needs a positive value and an idle pool")
		return
	for player in players:
		remove_child(player)
		player.free()
	players.clear()
	_build_voices(count)

func _build_voices(count: int) -> void:
	_voices.clear()
	_voices.resize(count)
	for voice_index in count:
		var player = AudioStreamPlayer.new()
		player.name = "Voice" + str(voice_index)
		add_child(player)
		player.finished.connect(_complete_voice.bind(voice_index))
		players.append(player)

static func descriptor_volume_db(hundredths: int) -> float:
	return clampf(hundredths / 100.0, SILENT_DB, 0.0)

static func _looped_copy(stream: AudioStreamWAV) -> AudioStreamWAV:
	var copy: AudioStreamWAV = stream.duplicate()
	var bytes_per_sample = 1
	match stream.format:
		AudioStreamWAV.FORMAT_16_BITS:
			bytes_per_sample = 2
		AudioStreamWAV.FORMAT_IMA_ADPCM:
			bytes_per_sample = 1
	if stream.stereo:
		bytes_per_sample *= 2
	copy.loop_mode = AudioStreamWAV.LOOP_FORWARD
	copy.loop_begin = 0
	copy.loop_end = stream.data.size() / bytes_per_sample
	return copy

func register_stream(key: String, stream: AudioStreamWAV) -> void:
	_registered_streams[key] = stream

func play(key: String, category: TlcSoundChannel.Category = TlcSoundChannel.Category.EFFECT, volume_db: float = 0.0, loop: bool = false) -> int:
	var stream: AudioStreamWAV = _registered_streams.get(key)
	if stream == null and pack != null:
		stream = pack.sound(key)
	if stream == null:
		push_error("TlcSoundPool: sound " + key + " is not in the pack")
		return NO_HANDLE
	return play_stream(key, stream, category, volume_db, loop)

func play_stream(key: String, stream: AudioStreamWAV, category: TlcSoundChannel.Category = TlcSoundChannel.Category.EFFECT, volume_db: float = 0.0, loop: bool = false) -> int:
	var request = Request.new()
	_last_handle += 1
	request.handle = _last_handle
	request.key = key
	request.stream = _looped_copy(stream) if loop and not stream.data.is_empty() else stream
	request.category = category
	request.volume_db = volume_db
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
	for voice_index in voice_count:
		if _voices[voice_index] != null:
			stopped.append(_voices[voice_index])
			_release(voice_index)
	stopped.sort_custom(func(first, second): return first.handle < second.handle)
	stopped.append_array(_queue)
	_queue.clear()
	for request in stopped:
		finished.emit(request.handle, request.key)

func set_volume_db(handle: int, volume_db: float) -> void:
	var voice_index = _voice_of(handle)
	if voice_index >= 0:
		players[voice_index].volume_db = volume_db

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
	for voice_index in voice_count:
		if _voices[voice_index] != null and _voices[voice_index].handle == handle:
			return voice_index
	return -1

func _start(voice_index: int, request: Request) -> void:
	_voices[voice_index] = request
	var player = players[voice_index]
	player.stream = request.stream
	player.volume_db = request.volume_db
	player.play()
	player.stream_paused = _paused

func _release(voice_index: int) -> void:
	_voices[voice_index] = null
	players[voice_index].stop()
	players[voice_index].stream = null
	players[voice_index].volume_db = 0.0

func _complete_voice(voice_index: int) -> void:
	var request = _voices[voice_index]
	if request == null:
		return
	_release(voice_index)
	if not _queue.is_empty():
		_start(voice_index, _queue.pop_front())
	finished.emit(request.handle, request.key)
