class_name RrkSeasonsScrapbookScreen
extends RrkCampScreen

const Season = RrkSeasonsScrapbookRules.Season

const SEASON_SPOTS = ["summer", "autumn", "winter", "spring"]
const READER_SPOT = "reader"
const ITEM_SPOT = "item"
const PRINT_SPOT = "print"
const EXIT_SPOT = "exit"
const PRINT_KIND = "scrapbook"
const PATH_SCREEN = "entrance"
const NOT_IN_INTRO = -1

var path = 3
var rules: RrkSeasonsScrapbookRules = null
var board: RrkSeasonsScrapbookBoard = null
var highlights: RrkAnimationPlayer = null
var exit_sprite: RrkAnimationPlayer = null
var print_sprite: RrkAnimationPlayer = null
var face: RrkTextFace = null
var print_job: RrkPrintJob = null
var intro_step = NOT_IN_INTRO
var intro_handle = TlcSoundPool.NO_HANDLE
var season_handle = TlcSoundPool.NO_HANDLE
var reader_handle = TlcSoundPool.NO_HANDLE
var drop_handle = TlcSoundPool.NO_HANDLE
var idle_elapsed = 0
var leaving = false
var _pointer = Vector2i.ZERO
var _pressed_at = Vector2i.ZERO

func enter() -> void:
	pool = module.host.use_sound_pool()
	pool.finished.connect(_on_sound_finished)
	face = RrkTextFace.create(module.host.pack.font_file(RrkAssets.SIGN_IN_FONT), RrkAssets.PROGRESS_TEXT_FONT_SIZE)
	print_job = RrkPrintJob.new()
	rules = RrkSeasonsScrapbookRules.new()
	board = RrkSeasonsScrapbookBoard.new(self, rules)
	_build_buttons()
	board.show_season()
	_add_spots()
	if session().music_enabled():
		module.host.use_music_player().play(RrkAssets.SCRAPBOOK_MUSIC, true)
	var first_visit = not session().scene_e_intro_played(path)
	session().mark_scene_e_intro_played(path)
	if first_visit:
		_start_intro()
	else:
		_speak_season()

func exit() -> void:
	session().save()
	if print_job != null and print_job.is_open():
		print_job.close()
	if pool != null:
		if pool.finished.is_connected(_on_sound_finished):
			pool.finished.disconnect(_on_sound_finished)
		pool.stop_all()
	var music = module.host.music_player
	if music != null:
		music.stop()
	free_players()
	board = null
	highlights = null
	exit_sprite = null
	print_sprite = null

func handle_back() -> void:
	if board == null or leaving:
		return
	if print_job.is_open():
		print_job.close()
	elif board.held != null:
		board.put_back()
	else:
		_leave()

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		handle_back()

func advance_animation(milliseconds: int) -> void:
	super(milliseconds)
	if board == null or leaving:
		return
	if board.held != null or print_job.is_open():
		idle_elapsed = 0
		return
	idle_elapsed += milliseconds
	if idle_elapsed >= RrkAssets.SCRAPBOOK_IDLE_MILLISECONDS:
		idle_elapsed = 0
		board.play_idle()

func on_pointer(event: InputEventMouse) -> bool:
	if board == null or leaving:
		return false
	_pointer = Vector2i(event.position.floor())
	var button = event as InputEventMouseButton
	if button != null and button.button_index != MOUSE_BUTTON_LEFT and button.button_index != MOUSE_BUTTON_RIGHT:
		return false
	if button != null and button.pressed:
		idle_elapsed = 0
	if board.held == null:
		return false
	if button == null:
		board.move_held(_pointer)
		return false
	if button.pressed or _dragged_by_touch(button):
		_drop()
	return true

func on_hotspot(spot_name: String) -> void:
	if board == null or leaving or print_job.on_hotspot(spot_name):
		return
	idle_elapsed = 0
	if board.held != null:
		if spot_name == EXIT_SPOT:
			board.put_back()
		return
	match spot_name:
		EXIT_SPOT:
			_leave()
		PRINT_SPOT:
			begin_print()
		READER_SPOT:
			_say_month()
		ITEM_SPOT:
			_pressed_at = _pointer
			board.pick_up(_pointer)
		_:
			if SEASON_SPOTS.has(spot_name):
				_switch_season(SEASON_SPOTS.find(spot_name))

func begin_print() -> void:
	if print_job.is_open() or not session().printing_enabled():
		return
	var title = words().ui_string(RrkAssets.UI_SCRAPBOOK_PRINT_TITLE) % session().active_profile
	var subtitle = words().ui_string(RrkAssets.PRINT_SUBTITLE_STRING)
	var backdrop: String = RrkAssets.SCRAPBOOK_BACKGROUNDS[rules.season]
	var page = RrkPrintPage.compose(module.host.pack, face, backdrop, backdrop, RrkAssets.SCRAPBOOK_PRINT_RECT, board.print_sprites(), title, subtitle)
	print_job.open(self, face, PRINT_KIND, page)

func _build_buttons() -> void:
	exit_sprite = load_sheet(RrkAssets.SCRAPBOOK_EXIT, RrkAssets.SCRAPBOOK_BUTTON_LAYER)
	exit_sprite.set_placed_position(RrkAssets.SCRAPBOOK_EXIT_POSITION)
	print_sprite = load_sheet(RrkAssets.SCRAPBOOK_PRINT, RrkAssets.SCRAPBOOK_BUTTON_LAYER)
	print_sprite.set_placed_position(RrkAssets.SCRAPBOOK_PRINT_POSITION)
	print_sprite.visible = session().printing_enabled()
	highlights = load_sheet(RrkAssets.SCRAPBOOK_HIGHLIGHTS, RrkAssets.SCRAPBOOK_HIGHLIGHT_LAYER)
	highlights.visible = false

func _add_spots() -> void:
	for ii in SEASON_SPOTS.size():
		hotspots.add_rect(SEASON_SPOTS[ii], RrkAssets.SCRAPBOOK_SEASON_RECTS[ii])
	hotspots.add_rect(READER_SPOT, board.reader_rect())
	spot_cursors[READER_SPOT] = RrkAssets.CURSOR_ARROW
	hotspots.add_predicate(ITEM_SPOT, Rect2i(Vector2i.ZERO, RrkAssets.NATIVE_SIZE), func(point): return board != null and board.item_at(point) != null)
	if session().printing_enabled():
		hotspots.add_rect(PRINT_SPOT, Rect2i(print_sprite.cel_origin, print_sprite.cel_regions[0].size))
	hotspots.add_rect(EXIT_SPOT, Rect2i(exit_sprite.cel_origin, exit_sprite.cel_regions[0].size))

func _start_intro() -> void:
	for spot_name in SEASON_SPOTS:
		hotspots.set_enabled(spot_name, false)
	intro_step = 0
	_play_intro_step()

func _play_intro_step() -> void:
	highlights.visible = true
	highlights.play_sequence(RrkAssets.SCRAPBOOK_INTRO_SEQUENCES[intro_step])
	intro_handle = play_clip(RrkAssets.SCRAPBOOK_INTRO_SOUNDS[intro_step])
	if not pool.is_active(intro_handle):
		_advance_intro()

func _advance_intro() -> void:
	intro_step += 1
	if intro_step < RrkAssets.SCRAPBOOK_INTRO_SOUNDS.size():
		_play_intro_step()
		return
	intro_step = NOT_IN_INTRO
	intro_handle = TlcSoundPool.NO_HANDLE
	highlights.play_sequence(RrkAssets.SCRAPBOOK_HIGHLIGHT_REST_SEQUENCE)
	highlights.visible = false
	for spot_name in SEASON_SPOTS:
		hotspots.set_enabled(spot_name, true)

func _switch_season(next: Season) -> void:
	if not rules.select_season(next):
		return
	pool.stop(season_handle)
	pool.stop(reader_handle)
	board.show_season()
	hotspots.set_rect(READER_SPOT, board.reader_rect())
	_speak_season()

func _speak_season() -> void:
	season_handle = play_clip(RrkAssets.SCRAPBOOK_SEASON_SOUNDS[rules.season])

func _say_month() -> void:
	pool.stop(reader_handle)
	var number = RrkAssets.SCRAPBOOK_MONTH_SOUND_BASE + rules.next_month_clip()
	reader_handle = play_clip(RrkAssets.key(RrkAssets.SCRAPBOOK_LIBRARY, number))

func _drop() -> void:
	var cel = board.drop_held(_pointer)
	idle_elapsed = 0
	pool.stop(drop_handle)
	var sound = RrkAssets.key(RrkAssets.SCRAPBOOK_LIBRARY, RrkAssets.SCRAPBOOK_DROP_SOUND_BASE + RrkSeasonsScrapbookRules.drop_sound_number(cel))
	played_clips.append(sound)
	drop_handle = pool.play(sound)

func _dragged_by_touch(button: InputEventMouseButton) -> bool:
	if button.pressed or button.device != InputEvent.DEVICE_ID_EMULATION:
		return false
	return Vector2(_pointer - _pressed_at).length() > RrkAssets.SCRAPBOOK_DRAG_DISTANCE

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
