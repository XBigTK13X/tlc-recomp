class_name TlcGameHost
extends Node

signal exit_requested
signal text_entry_requested(active: bool)

var game_id = ""
var pack: TlcPack
var stage: SubViewport
var clock: TlcClock
var sound: TlcSoundChannel
var sound_pool: TlcSoundPool = null
var music_player: TlcMusicPlayer = null
var movie_player: TlcMoviePlayer = null
var cursors: TlcCursors = null
var window_scale = 1.0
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
	if pack != null:
		pack.cache_directory = save_directory.path_join("cache")
	clock = TlcClock.new()
	clock.name = "Clock"
	add_child(clock)
	sound = TlcSoundChannel.new()
	sound.name = "Sound"
	sound.pack = pack
	add_child(sound)

func use_sound_pool() -> TlcSoundPool:
	if sound_pool == null:
		sound_pool = TlcSoundPool.new()
		sound_pool.name = "SoundPool"
		sound_pool.pack = pack
		add_child(sound_pool)
		if sound.is_paused():
			sound_pool.pause()
	return sound_pool

func use_music_player() -> TlcMusicPlayer:
	if music_player == null:
		music_player = TlcMusicPlayer.new()
		music_player.name = "MusicPlayer"
		music_player.pack = pack
		add_child(music_player)
		if sound.is_paused():
			music_player.pause()
	return music_player

func use_movie_player() -> TlcMoviePlayer:
	if movie_player == null:
		movie_player = TlcMoviePlayer.new()
		movie_player.name = "MoviePlayer"
		if stage != null:
			stage.add_child(movie_player)
		else:
			add_child(movie_player)
		if sound.is_paused():
			movie_player.pause()
	return movie_player

func use_cursors() -> TlcCursors:
	if cursors == null:
		cursors = TlcCursors.new()
		cursors.set_window_scale(window_scale)
	return cursors

func set_window_scale(scale_factor: float) -> void:
	window_scale = scale_factor
	if cursors != null:
		cursors.set_window_scale(scale_factor)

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
	if sound_pool != null:
		sound_pool.pause()
	if music_player != null:
		music_player.pause()
	if movie_player != null:
		movie_player.pause()

func resume() -> void:
	clock.resume()
	sound.resume()
	if sound_pool != null:
		sound_pool.resume()
	if music_player != null:
		music_player.resume()
	if movie_player != null:
		movie_player.resume()
	request_text_entry()

func stop() -> void:
	set_text_entry(false)
	clock.stop()
	sound.stop()
	if sound_pool != null:
		sound_pool.stop_all()
	if music_player != null:
		music_player.stop()
	if movie_player != null:
		movie_player.release()
	if cursors != null:
		cursors.restore()
