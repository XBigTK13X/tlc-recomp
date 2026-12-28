class_name TlcSoundChannel
extends Node

signal finished(key: String)

enum Category { SPEECH, EFFECT }

const OUTPUT_MIX_RATE = 22050
const SHORT_CLIP_FRAMES = 2048

var pack: TlcPack = null
var player: AudioStreamPlayer
var output_mix_rate = OUTPUT_MIX_RATE
var short_clip_frames = SHORT_CLIP_FRAMES
var _paused = false
var _current_key = ""
var _current_priority = 0
var _muted_categories: Dictionary = {}
var _output_streams: Dictionary = {}
var _registered_streams: Dictionary = {}

func _init() -> void:
	player = AudioStreamPlayer.new()
	player.name = "Player"
	add_child(player)
	player.finished.connect(notify_playback_finished)

func register_stream(key: String, stream: AudioStream) -> void:
	_registered_streams[key] = stream

func play(key: String, priority: int, category: Category = Category.EFFECT) -> bool:
	var stream: AudioStream = _registered_streams.get(key)
	if stream == null and pack != null:
		stream = pack.sound(key)
	if stream == null:
		push_error("TlcSoundChannel: sound " + key + " is not in the pack")
		return false
	return play_stream(key, stream, priority, category)

func play_stream(key: String, stream: AudioStream, priority: int, category: Category = Category.EFFECT) -> bool:
	if is_category_muted(category):
		finished.emit(key)
		return true
	if is_playing() and priority <= _current_priority:
		return false
	var interrupted_key = _current_key
	player.stop()
	_current_priority = priority
	var frame_count = TlcSoundStream.frame_count(stream)
	var completes_now = frame_count == 0 or frame_count < short_clip_frames
	if completes_now:
		_current_key = ""
		player.stream = null
	else:
		_current_key = key
		player.stream = _output_stream(key, stream)
		player.play()
		player.stream_paused = _paused
	if interrupted_key != "":
		finished.emit(interrupted_key)
	if completes_now:
		finished.emit(key)
	return true

func notify_playback_finished() -> void:
	if _current_key == "":
		return
	var key = _current_key
	_current_key = ""
	player.stop()
	player.stream = null
	finished.emit(key)

func is_playing() -> bool:
	return _current_key != ""

func is_playing_key(key: String) -> bool:
	return _current_key != "" and _current_key == key

func current_key() -> String:
	return _current_key

func current_priority() -> int:
	return _current_priority

func set_category_muted(category: Category, muted: bool) -> void:
	_muted_categories[category] = muted

func is_category_muted(category: Category) -> bool:
	return bool(_muted_categories.get(category, false))

func pause() -> void:
	_paused = true
	player.stream_paused = true

func resume() -> void:
	_paused = false
	player.stream_paused = false

func is_paused() -> bool:
	return _paused

func stop() -> void:
	_interrupt_current()

func _interrupt_current() -> void:
	player.stop()
	player.stream = null
	if _current_key == "":
		return
	var key = _current_key
	_current_key = ""
	finished.emit(key)

func _output_stream(key: String, stream: AudioStream) -> AudioStream:
	if not stream is AudioStreamWAV or output_mix_rate == 0 or stream.mix_rate == output_mix_rate:
		return stream
	if not _output_streams.has(key):
		var resampled: AudioStreamWAV = stream.duplicate()
		resampled.mix_rate = output_mix_rate
		_output_streams[key] = resampled
	return _output_streams[key]
