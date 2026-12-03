extends Node

signal queue_finished

var _player: AudioStreamPlayer = null
var _queue: Array = []
var _is_playing: bool = false

func _ready():
	_player = AudioStreamPlayer.new()
	_player.name = "SpeechAudioPlayer"
	add_child(_player)
	_player.finished.connect(_on_player_finished)

func enqueue(clip_identifier):
	_queue.append(clip_identifier)
	if not _is_playing:
		_play_next()

func play_sequence(clip_identifiers: Array):
	clear()
	for clip_identifier in clip_identifiers:
		_queue.append(clip_identifier)
	if not _queue.is_empty():
		_play_next()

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
			return
	_is_playing = false
	queue_finished.emit()

func _on_player_finished():
	_play_next()
