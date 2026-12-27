class_name RrkPlayfulPaintingScreen
extends RrkCampScreen

const COLOR_SPOT_PREFIX = "color_"
const PICTURE_SPOT = "picture"
const ERASER_SPOT = "eraser"
const EXIT_SPOT = "exit"
const PRINT_SPOT = "print"
const LEFT_SPOT = "left"
const RIGHT_SPOT = "right"
const PRINT_KIND = "painting"
const PATH_SCREEN = "entrance"
const NOT_IN_INTRO = -1
const ARROWS_STEP = 1
const COLORS_STEP = 2
const ERASER_STEP = 3
const EXIT_STEP = 4

var path = 4
var rules: RrkPlayfulPaintingRules = null
var board: RrkPlayfulPaintingBoard = null
var face: RrkTextFace = null
var print_job: RrkPrintJob = null
var intro_step = NOT_IN_INTRO
var intro_handle = TlcSoundPool.NO_HANDLE
var effect_handle = TlcSoundPool.NO_HANDLE
var leaving = false
var _pointer = Vector2i.ZERO

func enter() -> void:
	pool = module.host.use_sound_pool()
	pool.finished.connect(_on_sound_finished)
	face = RrkTextFace.create(module.host.pack.font_file(RrkAssets.SIGN_IN_FONT), RrkAssets.PROGRESS_TEXT_FONT_SIZE)
	print_job = RrkPrintJob.new()
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	rules = RrkPlayfulPaintingRules.create(session().painting(), rng)
	board = RrkPlayfulPaintingBoard.new(self, rules)
	board.print_button.visible = session().printing_enabled()
	_add_spots()
	if session().music_enabled():
		module.host.use_music_player().play(RrkAssets.PAINT_MUSIC, true)
	var first_visit = not session().scene_e_intro_played(path)
	session().mark_scene_e_intro_played(path)
	if first_visit:
		_start_intro()

func exit() -> void:
	if rules != null:
		session().set_painting(rules.saved())
	if print_job != null and print_job.is_open():
		print_job.close()
	if pool != null:
		if pool.finished.is_connected(_on_sound_finished):
			pool.finished.disconnect(_on_sound_finished)
		pool.stop_all()
	var music = module.host.music_player
	if music != null:
		music.stop()
	if board != null:
		board.free_canvases()
	free_players()
	board = null

func handle_back() -> void:
	if board == null or leaving:
		return
	if print_job.is_open():
		print_job.close()
	else:
		_leave()

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		handle_back()

func on_pointer(event: InputEventMouse) -> bool:
	_pointer = Vector2i(event.position.floor())
	return false

func on_hotspot(spot_name: String) -> void:
	if board == null or leaving or print_job.on_hotspot(spot_name):
		return
	match spot_name:
		PICTURE_SPOT:
			_paint()
		LEFT_SPOT:
			_turn(-1)
		RIGHT_SPOT:
			_turn(1)
		ERASER_SPOT:
			board.erase()
		EXIT_SPOT:
			_leave()
		PRINT_SPOT:
			begin_print()
		_:
			if spot_name.begins_with(COLOR_SPOT_PREFIX):
				_select_color(int(spot_name.trim_prefix(COLOR_SPOT_PREFIX)))

func begin_print() -> void:
	if print_job.is_open() or not session().printing_enabled():
		return
	var picture_name = words().ui_string(RrkAssets.PAINT_PICTURE_KEYS[rules.picture])
	var title = words().ui_string(RrkAssets.UI_PAINT_PRINT_TITLE) % [picture_name]
	var subtitle = words().ui_string(RrkAssets.PRINT_SUBTITLE_STRING)
	var page = RrkPrintPage.compose(module.host.pack, face, RrkAssets.PAINT_PALETTE, RrkAssets.PAINT_BACKGROUND, RrkAssets.PAINT_PRINT_RECT, [board.canvas()], title, subtitle)
	print_job.open(self, face, PRINT_KIND, page)

func _add_spots() -> void:
	hotspots.add_rect(PICTURE_SPOT, board.picture_rect())
	spot_cursors[PICTURE_SPOT] = RrkAssets.CURSOR_ARROW
	for ii in board.colors.size():
		hotspots.add_rect(COLOR_SPOT_PREFIX + str(ii + 1), RrkPlayfulPaintingBoard.button_rect(board.colors[ii]))
	hotspots.add_rect(ERASER_SPOT, RrkPlayfulPaintingBoard.button_rect(board.eraser))
	hotspots.add_rect(EXIT_SPOT, RrkPlayfulPaintingBoard.button_rect(board.exit_sign))
	hotspots.add_rect(LEFT_SPOT, RrkPlayfulPaintingBoard.button_rect(board.left_arrow))
	hotspots.add_rect(RIGHT_SPOT, RrkPlayfulPaintingBoard.button_rect(board.right_arrow))
	if session().printing_enabled():
		hotspots.add_rect(PRINT_SPOT, RrkPlayfulPaintingBoard.button_rect(board.print_button))

func _select_color(number: int) -> void:
	var previous = rules.select_color(number)
	if previous != RrkPlayfulPaintingRules.NO_COLOR:
		board.highlight(board.colors[previous - 1], false)
	board.highlight(board.colors[number - 1], true)

func _paint() -> void:
	if rules.color == RrkPlayfulPaintingRules.NO_COLOR:
		return
	board.fill(_pointer)
	pool.stop(effect_handle)
	var sound = RrkAssets.paint_key(RrkAssets.PAINT_EFFECT_SOUND_BASE + rules.next_effect())
	played_clips.append(sound)
	effect_handle = pool.play(sound)

func _turn(step: int) -> void:
	rules.step_picture(step)
	board.show_picture()

func _start_intro() -> void:
	hotspots.input_locked = true
	intro_step = 0
	_play_intro_step()

func _play_intro_step() -> void:
	_show_intro_highlights()
	intro_handle = play_clip(RrkAssets.paint_key(RrkAssets.PAINT_INTRO_SOUND_NUMBERS[intro_step]))
	if not pool.is_active(intro_handle):
		_advance_intro()

func _advance_intro() -> void:
	intro_step += 1
	if intro_step < RrkAssets.PAINT_INTRO_SOUND_NUMBERS.size():
		_play_intro_step()
		return
	intro_step = NOT_IN_INTRO
	intro_handle = TlcSoundPool.NO_HANDLE
	_show_intro_highlights()
	hotspots.input_locked = false

func _show_intro_highlights() -> void:
	board.highlight(board.left_arrow, intro_step == ARROWS_STEP)
	board.highlight(board.right_arrow, intro_step == ARROWS_STEP)
	for button in board.colors:
		board.highlight(button, intro_step == COLORS_STEP)
	board.highlight(board.eraser, intro_step == ERASER_STEP)
	board.highlight(board.exit_sign, intro_step == EXIT_STEP)

func _leave() -> void:
	leaving = true
	hotspots.input_locked = true
	pool.stop_all()
	if not module.return_from_learn():
		module.replace_screen(PATH_SCREEN, path)

func _on_sound_finished(finished_handle: int, _key: String) -> void:
	if leaving or board == null or intro_step == NOT_IN_INTRO or finished_handle != intro_handle:
		return
	_advance_intro()
