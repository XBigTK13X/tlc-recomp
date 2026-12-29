class_name RrfHourMovie
extends RrfScreen

var hour = 0
var done = Callable()
var movie_player: TlcMoviePlayer = null
var _ended = false

static func completion_sounds(rrf_session: RrfSession, activity: String) -> Array:
	return RrfAssets.ACTIVITY_SOUNDS.duplicate() if rrf_session.is_complete(activity) else []

func enter() -> void:
	freezes_screens_below = true
	module.cursors.hide_cursor()
	module.host.sound.stop()
	if module.host.sound_pool != null:
		module.host.sound_pool.stop_all()
	movie_player = module.host.use_movie_player()
	movie_player.release()
	movie_player.finished.connect(_on_movie_finished)
	var movies: Array = words().progress_clock()[RrfAssets.PROGRESS_CLOCK_FIELD_HOUR_MOVIES]
	movie_player.play(module.host.pack, RrfAssets.movie_entry(str(movies[hour - 1])), TlcMoviePlayer.Ending.HOLD)

func exit() -> void:
	movie_player.finished.disconnect(_on_movie_finished)
	movie_player.release()

func on_tick() -> void:
	pass

func on_key_event(event: InputEventKey) -> bool:
	if RrfMovieInput.skips_with_key(event):
		movie_player.skip()
	return true

func zone_at(_point: Vector2i) -> String:
	return ANYWHERE_ZONE

func on_pointer(event: InputEventMouse) -> bool:
	pointer_position = Vector2i(event.position)
	if RrfMovieInput.skips_with_pointer(event):
		movie_player.skip()
	return true

func handle_back() -> void:
	movie_player.skip()

func _on_movie_finished() -> void:
	if _ended:
		return
	_ended = true
	module.finish_hour_movie(hour, done)
