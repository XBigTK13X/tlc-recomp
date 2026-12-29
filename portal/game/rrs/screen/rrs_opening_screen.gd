class_name RrsOpeningScreen
extends RrsScreen

const SIGN_IN_SCREEN = "sign_in"
const CUT_BUTTONS = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
const CUT_KEYS = [KEY_ENTER, KEY_KP_ENTER]

var movie_player: TlcMoviePlayer = null
var movie_keys: Array = []
var movie_index = -1
var done = false
var cut_locked = false

func enter() -> void:
	for row in words().movies().get(RrsAssets.MOVIES_FIELD_OPENERS, []):
		movie_keys.append(str(row.movie))
	movie_player = module.host.use_movie_player()
	movie_player.release()
	movie_player.finished.connect(advance)
	advance()

func exit() -> void:
	done = true
	movie_player.finished.disconnect(advance)
	movie_player.release()
	if module.cursors != null:
		module.cursors.show_cursor()

func on_tick() -> void:
	cut_locked = false

func advance() -> void:
	if done:
		return
	movie_index += 1
	if movie_index >= movie_keys.size():
		skip_all()
		return
	movie_player.play(module.host.pack, RrsAssets.movie_entry(movie_keys[movie_index]), TlcMoviePlayer.Ending.BLACK)

func skip_all() -> void:
	if done:
		return
	done = true
	movie_player.release()
	module.replace_screen(SIGN_IN_SCREEN)

func cut_movie() -> void:
	if done or cut_locked:
		return
	cut_locked = true
	movie_player.skip()

func handle_back() -> void:
	if done:
		return
	done = true
	movie_player.release()
	module.leave_game()

func on_key_event(event: InputEventKey) -> bool:
	if module.cursors != null:
		module.cursors.hide_cursor()
	if event.echo:
		return true
	if event.keycode == KEY_ESCAPE:
		handle_back()
	elif done:
		return true
	elif event.keycode == KEY_SPACE:
		skip_all()
	elif event.keycode in CUT_KEYS:
		cut_movie()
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
		cut_movie()
	return true
