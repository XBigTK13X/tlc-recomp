class_name RrfOpeningScreen
extends RrfScreen

enum Step { FIRST_WAIT, COMPANY_LOGO, LOGO, COPYRIGHT, OPENER, DONE }

const SIGN_IN_SCREEN = "sign_in"
const FIRST_PRINTABLE = 0x21
const LAST_PRINTABLE = 0x7e
const SKIP_BUTTONS = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]

var step = Step.FIRST_WAIT
var copyright_line: RrfCopyrightLine = null
var movie_player: TlcMoviePlayer = null
var _ticks_left = 0
var _sign_in_requested = false
var _skipping = false

func enter() -> void:
	module.cursors.hide_cursor()
	movie_player = module.host.use_movie_player()
	movie_player.release()
	movie_player.finished.connect(_on_movie_finished)
	_ticks_left = _ticks(RrfAssets.OPENING_FIRST_WAIT_MILLISECONDS)

func exit() -> void:
	step = Step.DONE
	_remove_copyright_line()
	movie_player.finished.disconnect(_on_movie_finished)
	movie_player.release()

func on_tick() -> void:
	if step != Step.FIRST_WAIT and step != Step.COPYRIGHT:
		return
	_ticks_left -= 1
	if _ticks_left > 0:
		return
	if step == Step.COPYRIGHT:
		_end_copyright_line()
	elif _sign_in_requested:
		_hand_off()
	else:
		_play(Step.COMPANY_LOGO)

func on_key_event(event: InputEventKey) -> bool:
	if event.echo:
		return true
	if step == Step.COPYRIGHT:
		_end_copyright_line()
	elif event.keycode == KEY_ESCAPE or event.keycode == KEY_SPACE:
		_go_to_sign_in()
	elif _is_printable(event):
		_skip_movie()
	return true

func zone_at(_point: Vector2i) -> String:
	return ANYWHERE_ZONE

func on_pointer(event: InputEventMouse) -> bool:
	pointer_position = Vector2i(event.position)
	var button = event as InputEventMouseButton
	if button == null or not button.pressed or not SKIP_BUTTONS.has(button.button_index):
		return true
	if step == Step.COPYRIGHT:
		_end_copyright_line()
	else:
		_skip_movie()
	return true

func handle_back() -> void:
	_go_to_sign_in()

func _is_printable(event: InputEventKey) -> bool:
	var code: int = event.unicode if event.unicode != 0 else event.keycode
	return code >= FIRST_PRINTABLE and code <= LAST_PRINTABLE

func _go_to_sign_in() -> void:
	if step == Step.FIRST_WAIT:
		_sign_in_requested = true
	elif step != Step.DONE:
		_hand_off()

func _skip_movie() -> void:
	if step == Step.FIRST_WAIT or step == Step.DONE:
		return
	_skipping = true
	movie_player.skip()
	_skipping = false

func _play(next_step: Step) -> void:
	step = next_step
	var fields = {
		Step.COMPANY_LOGO: RrfAssets.OPENING_FIELD_COMPANY_LOGO,
		Step.LOGO: RrfAssets.OPENING_FIELD_LOGO,
		Step.OPENER: RrfAssets.OPENING_FIELD_OPENER,
	}
	var movie_key = str(words().table(RrfAssets.TABLE_OPENING).get(fields[next_step], ""))
	var ending = TlcMoviePlayer.Ending.HOLD if next_step == Step.LOGO else TlcMoviePlayer.Ending.BLACK
	movie_player.play(module.host.pack, RrfAssets.movie_entry(movie_key), ending)

func _on_movie_finished() -> void:
	var skipped = _skipping
	_skipping = false
	match step:
		Step.COMPANY_LOGO:
			_play(Step.LOGO)
		Step.LOGO:
			if skipped:
				_play(Step.OPENER)
			else:
				_show_copyright_line()
		Step.OPENER:
			_hand_off()

func _show_copyright_line() -> void:
	step = Step.COPYRIGHT
	_ticks_left = _ticks(RrfAssets.OPENING_COPYRIGHT_MILLISECONDS)
	var font = module.host.pack.font(RrfAssets.OPENING_COPYRIGHT_FONT)
	copyright_line = RrfCopyrightLine.create(font, words().ui_string(RrfAssets.UI_COPYRIGHT))
	movie_player.add_child(copyright_line)

func _end_copyright_line() -> void:
	_remove_copyright_line()
	movie_player.release()
	_play(Step.OPENER)

func _remove_copyright_line() -> void:
	if copyright_line == null:
		return
	movie_player.remove_child(copyright_line)
	copyright_line.free()
	copyright_line = null

func _hand_off() -> void:
	step = Step.DONE
	_remove_copyright_line()
	movie_player.release()
	module.replace_screen(SIGN_IN_SCREEN)

func _ticks(milliseconds: int) -> int:
	return milliseconds / TICK_MILLISECONDS
