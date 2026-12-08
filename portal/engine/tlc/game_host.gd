class_name TlcGameHost
extends Node

signal exit_requested
signal text_entry_requested(active: bool)

var game_id = ""
var pack: TlcPack
var stage: SubViewport
var clock: TlcClock
var sound: TlcSoundChannel
var save_directory = ""
var native_size = TlcGameModule.DEFAULT_NATIVE_SIZE
var text_entry_active = false

func _init(host_game_id: String, host_pack: TlcPack, host_stage: SubViewport, host_native_size: Vector2i) -> void:
	name = "TlcGameHost"
	game_id = host_game_id
	pack = host_pack
	stage = host_stage
	native_size = host_native_size
	save_directory = "user://games/" + game_id + "/"
	DirAccess.make_dir_recursive_absolute(save_directory)
	clock = TlcClock.new()
	clock.name = "Clock"
	add_child(clock)
	sound = TlcSoundChannel.new()
	sound.name = "Sound"
	sound.pack = pack
	add_child(sound)

func request_exit() -> void:
	exit_requested.emit()

func set_text_entry(active: bool) -> void:
	if active == text_entry_active:
		return
	text_entry_active = active
	text_entry_requested.emit(active)

func request_text_entry() -> void:
	if text_entry_active:
		text_entry_requested.emit(true)

func pause() -> void:
	clock.pause()
	sound.pause()

func resume() -> void:
	clock.resume()
	sound.resume()
	request_text_entry()

func stop() -> void:
	set_text_entry(false)
	clock.stop()
	sound.stop()
