class_name RrsMovieScreen
extends RrsScreen

const SONG_DESTINATION = "tower_room"
const CLOSING_DESTINATION = "closing_room"
const OPTIONS_OVERLAY = "options"
const QUIT_OVERLAY = "quit_question"
const CUT_BUTTONS = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
const CUT_KEYS = [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]

var closes = false
var song_number = 0
var movie_player: TlcMoviePlayer = null
var done = false

static func movie_key(movies: Dictionary, world_view: int, number: int) -> String:
	if world_view > int(movies[RrsAssets.MOVIES_FIELD_CLOSING_VIEW]):
		return RrsAssets.CLOSING_MOVIE
	return str(movies[RrsAssets.MOVIES_FIELD_SONGS][number - 1].movie)

func enter() -> void:
	var key = movie_key(words().movies(), int(session().record().world_view), song_number)
	session().song_started()
	silence_sounds()
	module.host.use_music_player().stop()
	movie_player = module.host.use_movie_player()
	movie_player.release()
	movie_player.finished.connect(finish)
	movie_player.play(module.host.pack, RrsAssets.movie_entry(key), TlcMoviePlayer.Ending.BLACK)

func exit() -> void:
	done = true
	movie_player.finished.disconnect(finish)
	movie_player.release()
	if module.cursors != null:
		module.cursors.show_cursor()

func finish(overlay_name: String = "") -> void:
	if done:
		return
	done = true
	movie_player.release()
	if closes:
		module.replace_screen_with_overlay(CLOSING_DESTINATION, 0, QUIT_OVERLAY)
	else:
		module.replace_screen_with_overlay(SONG_DESTINATION, 0, overlay_name)

func handle_back() -> void:
	finish(QUIT_OVERLAY)

func can_toggle_options() -> bool:
	return not done and not closes

func on_key_event(event: InputEventKey) -> bool:
	if module.cursors != null:
		module.cursors.hide_cursor()
	if done or event.echo:
		return true
	if event.keycode == KEY_ESCAPE:
		finish(QUIT_OVERLAY)
	elif event.keycode in CUT_KEYS:
		finish()
	elif event.keycode == KEY_P and event.ctrl_pressed:
		finish(OPTIONS_OVERLAY)
	elif event.keycode == KEY_M and event.ctrl_pressed:
		module.toggle_music()
	return true

func zone_at(_point: Vector2i) -> String:
	return ANYWHERE_ZONE

func on_pointer(event: InputEventMouse) -> bool:
	if event is InputEventMouseMotion and module.cursors != null:
		module.cursors.show_cursor()
	var button = event as InputEventMouseButton
	if button != null and button.pressed and button.button_index in CUT_BUTTONS:
		finish()
	return true
