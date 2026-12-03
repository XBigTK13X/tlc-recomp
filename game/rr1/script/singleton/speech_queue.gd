extends Node

signal queue_finished
signal clip_started(clip_identifier)

var _player: AudioStreamPlayer = null
var _sfx_player: AudioStreamPlayer = null
var _queue: Array = []
var _is_playing: bool = false
var speech_enabled: bool = true
var sound_enabled: bool = true

func _ready():
	_player = AudioStreamPlayer.new()
	_player.name = "SpeechAudioPlayer"
	add_child(_player)
	_player.finished.connect(_on_player_finished)
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "SfxAudioPlayer"
	add_child(_sfx_player)

func enqueue(clip_identifier):
	if not speech_enabled:
		return
	_queue.append(clip_identifier)
	if not _is_playing:
		_play_next()

func play_sequence(clip_identifiers: Array):
	clear()
	if not speech_enabled:
		return
	for clip_identifier in clip_identifiers:
		_queue.append(clip_identifier)
	if not _queue.is_empty():
		_play_next()

func play_if_idle(clip_identifiers: Array):
	if _is_playing or not speech_enabled:
		return
	play_sequence(clip_identifiers)

func play_sfx(clip_identifier):
	if not sound_enabled:
		return
	var stream = GameData.get_audio_stream(clip_identifier)
	if stream != null and _sfx_player != null:
		_sfx_player.stream = stream
		_sfx_player.play()

func clear():
	_queue.clear()
	_is_playing = false
	if _player != null and _player.playing:
		_player.stop()

func is_playing() -> bool:
	return _is_playing

func _play_next():
	while not _queue.is_empty():
		var next_clip = _queue.pop_front()
		var stream = GameData.get_audio_stream(next_clip)
		if stream != null:
			_is_playing = true
			_player.stream = stream
			_player.play()
			clip_started.emit(next_clip)
			return
	_is_playing = false
	queue_finished.emit()

func _on_player_finished():
	_play_next()
