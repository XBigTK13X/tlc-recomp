extends Node

signal queue_finished
signal clip_started(clip_identifier)

var _player: AudioStreamPlayer = null
var _queue: Array = []
var _is_playing: bool = false
var _active_priority: int = 0
var speech_enabled: bool = true
var sound_enabled: bool = true

func _ready():
	_player = AudioStreamPlayer.new()
	_player.name = "MainAudioPlayer"
	add_child(_player)
	_player.finished.connect(_on_player_finished)

func _play_single(clip_identifier, priority: int) -> bool:
	if _is_playing and priority <= _active_priority:
		return false
	var stream = GameData.get_audio_stream(clip_identifier)
	if stream == null or _player == null:
		return false
	_queue.clear()
	_player.stop()
	_active_priority = priority
	_is_playing = true
	_player.stream = stream
	_player.play()
	clip_started.emit(clip_identifier)
	return true

func play_speech(clip_identifier, priority: int = 1) -> bool:
	if not speech_enabled:
		return false
	return _play_single(clip_identifier, priority)

func play_sfx(clip_identifier, priority: int = 1) -> bool:
	if not sound_enabled:
		return false
	return _play_single(clip_identifier, priority)

func enqueue(clip_identifier):
	if not speech_enabled:
		return
	if _is_playing:
		_queue.append(clip_identifier)
	else:
		play_sequence([clip_identifier], 1)

func play_sequence(clip_identifiers: Array, priority: int = 2):
	if not speech_enabled:
		return
	if _is_playing and priority <= _active_priority:
		return
	_queue.clear()
	if _player != null and _player.playing:
		_player.stop()
	_active_priority = priority
	for clip_identifier in clip_identifiers:
		_queue.append(clip_identifier)
	if not _queue.is_empty():
		_play_next()
	else:
		_is_playing = false
		_active_priority = 0

func play_if_idle(clip_identifiers: Array):
	if is_playing() or not speech_enabled:
		return
	play_sequence(clip_identifiers, 1)

func stop_audio():
	_queue.clear()
	_is_playing = false
	_active_priority = 0
	if _player != null and _player.playing:
		_player.stop()

func clear():
	stop_audio()

func is_playing() -> bool:
	return _is_playing

func _play_next():
	while not _queue.is_empty():
		var next_clip = _queue.pop_front()
		var stream = GameData.get_audio_stream(next_clip)
		if stream != null and _player != null:
			_is_playing = true
			_player.stream = stream
			_player.play()
			clip_started.emit(next_clip)
			return
	_is_playing = false
	_active_priority = 0
	queue_finished.emit()

func _on_player_finished():
	_play_next()
