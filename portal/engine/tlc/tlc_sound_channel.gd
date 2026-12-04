class_name TlcSoundChannel
extends Node

var player: AudioStreamPlayer
var _paused = false

func _init() -> void:
	player = AudioStreamPlayer.new()
	player.name = "Player"
	add_child(player)

func play_stream(stream: AudioStream) -> void:
	player.stream = stream
	player.play()
	player.stream_paused = _paused

func is_playing() -> bool:
	return player.playing

func pause() -> void:
	_paused = true
	player.stream_paused = true

func resume() -> void:
	_paused = false
	player.stream_paused = false

func is_paused() -> bool:
	return _paused

func stop() -> void:
	player.stop()
	player.stream = null
