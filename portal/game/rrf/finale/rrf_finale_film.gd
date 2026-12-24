class_name RrfFinaleFilm
extends RefCounted

const FRAMES_PER_SECOND = 10

var player: TlcMoviePlayer = null
var movie_key = ""
var is_over = false
var seconds = Callable()
var _host: TlcGameHost = null
var _on_over = Callable()

static func create(host: TlcGameHost) -> RrfFinaleFilm:
	var film = RrfFinaleFilm.new()
	film._host = host
	return film

func start(key: String, ending: TlcMoviePlayer.Ending, stage: TlcStage, on_over: Callable = Callable()) -> void:
	release()
	player = _host.use_movie_player()
	player.release()
	_host.sound.stop()
	if _host.sound_pool != null:
		_host.sound_pool.stop_all()
	movie_key = key
	is_over = false
	_on_over = on_over
	if not seconds.is_valid():
		seconds = player.position_seconds
	player.finished.connect(_on_finished)
	player.play(_host.pack, RrfAssets.movie_entry(key), ending, stage)

func frame() -> int:
	return int(float(seconds.call()) * FRAMES_PER_SECOND)

func frame_count() -> int:
	return RrfAssets.FINALE_MOVIE_FRAMES.get(movie_key, 0)

func release() -> void:
	if player == null:
		return
	if player.finished.is_connected(_on_finished):
		player.finished.disconnect(_on_finished)
	player.release()
	player = null
	movie_key = ""

func _on_finished() -> void:
	if is_over:
		return
	is_over = true
	if _on_over.is_valid():
		_on_over.call()
