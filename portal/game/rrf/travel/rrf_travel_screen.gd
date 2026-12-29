class_name RrfTravelScreen
extends RrfScreen

var trip: RrfTrip = null
var movie_player: TlcMoviePlayer = null
var painting: TlcIndexedCanvas = null
var music_handle = TlcSoundPool.NO_HANDLE
var _pool: TlcSoundPool = null
var _arrived = false
var _skipped = false

func enter() -> void:
	module.cursors.hide_cursor()
	stage.set_background_texture(null)
	_start_music()
	movie_player = module.host.use_movie_player()
	movie_player.release()
	movie_player.finished.connect(_on_movie_finished)
	_show_painting()
	movie_player.play(module.host.pack, RrfAssets.movie_entry(trip.movie), TlcMoviePlayer.Ending.HOLD, stage)

func exit() -> void:
	movie_player.finished.disconnect(_on_movie_finished)
	movie_player.release()
	if not _arrived:
		_pool.stop(music_handle)

func on_tick() -> void:
	pass

func on_key_event(event: InputEventKey) -> bool:
	if RrfMovieInput.skips_with_key(event):
		skip()
	return true

func zone_at(_point: Vector2i) -> String:
	return ANYWHERE_ZONE

func on_pointer(event: InputEventMouse) -> bool:
	pointer_position = Vector2i(event.position)
	if RrfMovieInput.skips_with_pointer(event):
		skip()
	return true

func handle_back() -> void:
	skip()

func skip() -> void:
	if _arrived:
		return
	_skipped = true
	movie_player.skip()

func _start_music() -> void:
	_pool = module.host.use_sound_pool()
	music_handle = module.take_carried_music()
	if music_handle != TlcSoundPool.NO_HANDLE:
		return
	module.host.sound.stop()
	_pool.stop_all()
	music_handle = _pool.play(trip.music, TlcSoundChannel.Category.EFFECT, 0.0, false, RrfAssets.TRAVEL_MUSIC_PRIORITY)

func _show_painting() -> void:
	var pixels = session().painting(trip.drawing_slot)
	if pixels.is_empty():
		return
	var canvas = TlcIndexedCanvas.new()
	if not canvas.restore(pixels):
		canvas.free()
		return
	stage.set_palette(RrfAssets.TRAVEL_PAINTING_PALETTE)
	canvas.position = Vector2(trip.drawing_position)
	painting = add_widget(canvas) as TlcIndexedCanvas

func _on_movie_finished() -> void:
	if _arrived:
		return
	_arrived = true
	if _skipped and painting != null:
		painting.hide()
	if trip.kind != RrfTrip.Kind.HOMEWARD:
		_pool.stop(music_handle)
		music_handle = TlcSoundPool.NO_HANDLE
	module.finish_trip(music_handle)
