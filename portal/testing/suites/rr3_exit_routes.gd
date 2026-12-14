extends "res://testing/suites/shell_exit_routes.gd"

const PlaceholderScreen = preload("res://game/rr3/screen/rr3_placeholder_screen.gd")
const ClueSynthetic = preload("res://testing/suites/rr3_clue_hounds_synthetic.gd")
const PeekSynthetic = preload("res://testing/suites/rr3_sneak_peek_synthetic.gd")

const EdSynthetic = preload("res://testing/suites/rr3_ed_words_synthetic.gd")
const PROFILE_NAME = "Stress"
const MARKER_ACTIVITY = "whats_the_scoop"
const MARKER_LEVEL = 2
const SETTLE_TICK_LIMIT = 100
const LOGO_TICK_LIMIT = 600
const MID_SEQUENCE_TICKS = 5
const FORCED_PREFIX = "forced_"
const PRESS = Rr3MainMenuRules.PRINTING_PRESS
const ALL_INSTRUCTIONS_SEEN = 0xFFFFF
const SCOOP_STATES = ["scoop_arrival", "scoop_waiting", "scoop_replay", "scoop_right", "scoop_points", "scoop_wrong", "scoop_dialog_voices", "scoop_dialog", "scoop_reveal", "scoop_intro_first", "scoop_intro_second", "scoop_demo", "scoop_award", "scoop_deadline"]
const CLUE_ACTIVITY = "clue_hounds"
const CLUE_STATES = ["clue_line", "clue_waiting", "clue_reading", "clue_points", "clue_feedback_voices", "clue_feedback", "clue_card", "clue_intro", "clue_award", "clue_reread", "clue_mystery", "clue_mystery_feedback", "clue_deadline", "clue_praise", "clue_options"]
const OPENING_STATES = ["logo", "logo_done", "second", "titles", "continue"]
const SHELL_STATES = ["sign_in", "main_menu", "press_animation", "dissolving"]
const LOCKED_STATES = ["sign_in_sound_lock", "sign_in_leaving", "main_menu_picking", "main_menu_leaving"]
const PEEK_ACTIVITY = "sneak_peek"
const PEEK_STATES = ["peek_line", "peek_waiting", "peek_reading", "peek_points", "peek_feedback_voices", "peek_feedback", "peek_card", "peek_options", "peek_intro", "peek_title", "peek_award", "peek_cartoon_screen", "peek_cartoon", "peek_deadline"]
const ED_ACTIVITY = "ed_words"
const ED_STATES = ["ed_part", "ed_phrase", "ed_typing", "ed_points", "ed_feedback_voices", "ed_feedback", "ed_page", "ed_options"]
const ACTIVITY_STATES = ["activity_whats_the_scoop", "activity_clue_hounds", "activity_sneak_peek", "activity_ed_words", "activity_printing_press"]
const OVERLAY_STATES = [
	"sign_in_message",
	"sign_in_remove_question",
	"press_not_ready",
	"options_sign_in",
	"options_main_menu",
	"options_activity",
	"options_press",
	"help_topics",
	"help_page",
	"level_grid",
	"level_picker",
	"level_instruction",
	"second_instruction",
]
const QUESTION_STATES = ["opening_quit_question", "sign_in_quit_question", "main_menu_quit_question"]
const ESCAPE_ROUTES = ["escape_logo", "escape_second", "escape_titles", "escape_continue", "escape_sign_in", "escape_main_menu"]
const COMMAND_ROUTES = [
	"save_exit_sign_in",
	"save_exit_main_menu",
	"save_exit_activity",
	"save_exit_press",
	"new_player_main_menu",
	"new_player_activity",
	"new_player_press",
	"return_to_menu_activity",
	"return_to_menu_press",
]

var module: Rr3Module

static func all_routes() -> Array:
	var states = OPENING_STATES + SHELL_STATES + LOCKED_STATES + ACTIVITY_STATES + SCOOP_STATES + CLUE_STATES + PEEK_STATES + ED_STATES + OVERLAY_STATES + QUESTION_STATES
	return states + states.map(func(state): return FORCED_PREFIX + state) + ESCAPE_ROUTES + COMMAND_ROUTES

static func route_for_cycle(cycle_index: int) -> String:
	var routes = all_routes()
	return routes[cycle_index % routes.size()]

func leave(portal_host: Node, route: String) -> bool:
	module = portal_host.module
	_begin(portal_host)
	if module.back_exits_game():
		return false
	_prepare_player()
	var left = false
	if route.begins_with(FORCED_PREFIX):
		left = _enter(route.trim_prefix(FORCED_PREFIX)) and _force()
	elif ESCAPE_ROUTES.has(route):
		left = _leave_by_escape(route.trim_prefix("escape_"))
	elif COMMAND_ROUTES.has(route):
		left = _leave_by_command(route)
	else:
		left = _enter(route) and _leave_by_back(route)
	return left and _saved_level() == MARKER_LEVEL

func _module() -> TlcShellModule:
	return module

func _prepare_player() -> void:
	var session = module.session
	if not session.profile_names().has(PROFILE_NAME):
		session.create_profile(PROFILE_NAME)
	module.sign_in(PROFILE_NAME)
	session.set_sound_enabled(true)
	session.set_voice_enabled(true)
	module.apply_sound_settings()
	for activity in Rr3Session.ACTIVITIES:
		session.set_finished(PROFILE_NAME, activity, false)
	session.set_level_instruction_mask(PROFILE_NAME, ALL_INSTRUCTIONS_SEEN)
	session.set_level(PROFILE_NAME, MARKER_ACTIVITY, MARKER_LEVEL - 1)
	session.save()
	session.set_level(PROFILE_NAME, MARKER_ACTIVITY, MARKER_LEVEL)

func _saved_level() -> int:
	return Rr3Session.load_from(host.game_host.save_directory).level(PROFILE_NAME, MARKER_ACTIVITY)

func _hold(count: int) -> void:
	clock.step_ticks(count)

func _hold_until(condition: Callable, limit: int = SETTLE_TICK_LIMIT) -> bool:
	for ii in limit:
		if condition.call():
			return true
		_hold(1)
	return condition.call()

func _settle() -> bool:
	return _hold_until(func(): return not module.has_pending_change() and not module.dissolve.is_running())

func _show(request: Callable) -> bool:
	request.call()
	return _settle()

func _screen() -> TlcScreen:
	return module.flow.base_screen()

func _overlaid() -> bool:
	return not module.flow.overlays().is_empty()

func _key(keycode: Key, control: bool = false) -> void:
	var event = EngineTestSupport.key_press(keycode)
	event.ctrl_pressed = control
	module.flow.handle_input(event)

func _press_spot(spot_name: String) -> void:
	var rect = module.flow.top_screen().hotspots.spot_rect(spot_name)
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(rect.get_center())))

func _answer(button_name: String) -> bool:
	var dialog = module.flow.top_screen() as TlcFormDialog
	if dialog == null:
		return false
	_press_spot(dialog.button_spot(button_name))
	return true

func _confirm_exit() -> bool:
	if not _answer(Rr3QuestionDialog.YES):
		return false
	_step_until(func(): return exited)
	return exited

func _back_and_confirm() -> bool:
	Portal.handle_back()
	return _confirm_exit()

func _back_to_menu() -> bool:
	Portal.handle_back()
	return not _overlaid() and _settle() and _screen() is Rr3MainMenuScreen

func _force() -> bool:
	if exited:
		return false
	module.exit_requested.emit()
	return exited

func _enter_opening(segment: Rr3Assets.OpeningSegment) -> bool:
	return _show(module.show_opening.bind(segment, false)) and _screen() is Rr3OpeningScreen and _screen().segment == segment

func _enter_sign_in() -> bool:
	return _show(module.show_sign_in) and _screen() is Rr3SignInScreen

func _enter_main_menu() -> bool:
	return _show(module.show_main_menu) and _screen() is Rr3MainMenuScreen

func _enter_activity(activity: String) -> bool:
	if not _show(module.restart_activity.bind(activity)):
		return false
	if activity == MARKER_ACTIVITY:
		return _screen() is Rr3ScoopScreen
	if activity == CLUE_ACTIVITY and _screen() is Rr3ClueHoundsScreen:
		return true
	if activity == PEEK_ACTIVITY and _screen() is Rr3SneakPeekScreen:
		return true
	if activity == ED_ACTIVITY and _screen() is Rr3EdWordsScreen:
		return true
	return _screen() is PlaceholderScreen and _screen().activity == activity

func _enter(state: String) -> bool:
	if ACTIVITY_STATES.has(state):
		return _enter_activity(state.trim_prefix("activity_"))
	if SCOOP_STATES.has(state):
		return _enter_scoop(state)
	if CLUE_STATES.has(state):
		return _enter_clue(state)
	if PEEK_STATES.has(state):
		return _enter_peek(state)
	if ED_STATES.has(state):
		return _enter_ed_words(state)
	var music = module.host.use_music_player()
	match state:
		"logo":
			return _enter_opening(Rr3Assets.OpeningSegment.LOGO) and not music.is_idle()
		"logo_done":
			return _enter_opening(Rr3Assets.OpeningSegment.LOGO) and _hold_until(func(): return _screen().animation_done, LOGO_TICK_LIMIT)
		"second":
			return _enter_opening(Rr3Assets.OpeningSegment.SECOND) and _hold_until(sound.is_playing)
		"titles":
			return _enter_opening(Rr3Assets.OpeningSegment.TITLES) and _hold_until(sound.is_playing)
		"continue":
			return _enter_opening(Rr3Assets.OpeningSegment.CONTINUE)
		"opening_quit_question":
			if not _enter("titles"):
				return false
			Portal.handle_back()
			return _overlaid()
		"sign_in":
			return _enter_sign_in() and sound.is_playing() and not music.is_idle()
		"main_menu":
			return _enter_main_menu() and sound.is_playing() and not music.is_idle()
		"press_animation":
			for activity in Rr3Session.ACTIVITIES:
				module.session.set_finished(PROFILE_NAME, activity, true)
			if not _enter_main_menu():
				return false
			return _hold_until(func(): return _screen().press_animation != null and _screen().press_animation.is_active())
		"dissolving":
			if not _enter_sign_in():
				return false
			module.show_main_menu()
			_hold(2)
			return _screen() is Rr3SignInScreen and module.dissolve.is_running()
		"sign_in_sound_lock":
			if not _enter_sign_in():
				return false
			_press_spot(Rr3SignInScreen.SOUND_SPOT)
			_hold(1)
			return true
		"sign_in_leaving":
			if not _enter_sign_in():
				return false
			_key(KEY_ENTER)
			return _screen().leaving
		"main_menu_picking":
			if not _enter_main_menu():
				return false
			_key(Rr3MainMenuRules.PICK_KEYS[0])
			return _screen().picked == 0 and not _screen().leaving
		"main_menu_leaving":
			return _enter("main_menu_picking") and _hold_until(func(): return _screen().leaving)
		"sign_in_quit_question":
			return _enter_sign_in() and _asked_by_back()
		"main_menu_quit_question":
			return _enter_main_menu() and _asked_by_back()
		"sign_in_message":
			if not _enter_sign_in():
				return false
			module.open_message(Rr3Assets.UI_SIGN_IN_FULL)
		"sign_in_remove_question":
			if not _enter_sign_in():
				return false
			_key(KEY_R, true)
		"press_not_ready":
			if not _enter_main_menu():
				return false
			module.open_press_not_ready()
			return _hold_until(sound.is_playing) and _overlaid()
		"options_sign_in":
			return _enter_sign_in() and _open_options()
		"options_main_menu":
			return _enter_main_menu() and _open_options()
		"options_activity":
			return _enter_activity(MARKER_ACTIVITY) and _open_options()
		"options_press":
			return _enter_activity(PRESS) and _open_options()
		"help_topics":
			if not _enter_main_menu():
				return false
			module.open_help_topics(Rr3OptionsRules.MAIN_MENU)
		"help_page":
			if not _enter_main_menu():
				return false
			module.open_help(Rr3OptionsRules.topics_for(Rr3OptionsRules.MAIN_MENU)[0])
		"level_grid":
			if not _enter_main_menu():
				return false
			module.open_level_grid()
		"level_picker":
			if not _enter_activity(MARKER_ACTIVITY):
				return false
			module.open_level_picker(MARKER_ACTIVITY)
		"level_instruction":
			if not _enter_activity(MARKER_ACTIVITY):
				return false
			module.session.set_level_instruction_mask(PROFILE_NAME, 0)
			if not module.show_level_instruction(MARKER_ACTIVITY):
				return false
			_hold(MID_SEQUENCE_TICKS)
		"second_instruction":
			if not _enter_activity(MARKER_ACTIVITY):
				return false
			module.session.set_second_instruction_mask(PROFILE_NAME, 0)
			if not module.show_second_instruction(Rr3DialogRules.SecondInstruction.values()[0]):
				return false
			_hold(MID_SEQUENCE_TICKS)
		_:
			return false
	return _overlaid()

func _is_activity() -> bool:
	return _screen() is PlaceholderScreen or _screen() is Rr3ScoopScreen or _screen() is Rr3ScoopMovies or _screen() is Rr3ClueHoundsScreen or _screen() is Rr3SneakPeekScreen or _screen() is Rr3ClueHoundsMovies or _screen() is Rr3EdWordsScreen

func _scoop_phase(phase: Rr3ScoopScreen.Phase) -> bool:
	return _step_until(func(): return _screen().phase == phase)

func _enter_scoop_movie(state: String) -> bool:
	if state == "scoop_deadline":
		if not _show(module.show_scoop_deadline.bind(MARKER_LEVEL - 1)):
			return false
	elif not _show(module.show_activity.bind(MARKER_ACTIVITY)):
		return false
	var movies = _screen() as Rr3ScoopMovies
	if movies == null:
		return false
	if state == "scoop_intro_second":
		_key(KEY_ENTER)
		if not _hold_until(func(): return module.host.use_music_player().current_key() == Rr3Assets.SCOOP_MUSIC):
			return false
	_hold(MID_SEQUENCE_TICKS)
	return _screen() == movies

func _enter_scoop(state: String) -> bool:
	if state.begins_with("scoop_intro") or state == "scoop_deadline":
		return _enter_scoop_movie(state)
	if state == "scoop_demo":
		if not _show(module.show_scoop_board):
			return false
		_hold(MID_SEQUENCE_TICKS)
		return _screen() is Rr3ScoopScreen and _screen().demo != null
	if not _enter_activity(MARKER_ACTIVITY):
		return false
	var screen = _screen() as Rr3ScoopScreen
	if state == "scoop_arrival":
		return _hold_until(func(): return screen.rules.phrase != null) and screen.phase == Rr3ScoopScreen.Phase.BUSY
	if not _scoop_phase(Rr3ScoopScreen.Phase.WAITING):
		return false
	if state == "scoop_waiting":
		return true
	if state == "scoop_replay":
		_press_spot(Rr3ScoopScreen.PHRASE_SPOT)
		_hold(1)
		return screen.phase == Rr3ScoopScreen.Phase.BUSY
	var target = screen.rules.phrase.desk
	if state == "scoop_award":
		screen.rules.points = Rr3ScoopRules.ROUND_POINTS - 2
		_press_spot(Rr3ScoopScreen.DESK_SPOT_PREFIX + str(target))
		return _step_until(func(): return not screen.actors().filter(func(actor): return actor.sheet.key == Rr3Assets.ACTIVITY_AWARD_SHEETS[0]).is_empty())
	if state == "scoop_right" or state == "scoop_points":
		_press_spot(Rr3ScoopScreen.DESK_SPOT_PREFIX + str(target))
		if state == "scoop_right":
			_hold(MID_SEQUENCE_TICKS)
			return screen.phase == Rr3ScoopScreen.Phase.BUSY
		return _step_until(func(): return not screen.frame.meter_pieces.is_empty()) and screen.phase == Rr3ScoopScreen.Phase.BUSY
	var wrong = (target + 1) % Rr3ScoopRules.DESK_COUNT
	for attempt in Rr3ScoopRules.TRY_LIMIT if state == "scoop_reveal" else 1:
		_press_spot(Rr3ScoopScreen.DESK_SPOT_PREFIX + str(wrong))
		if state == "scoop_wrong":
			_hold(MID_SEQUENCE_TICKS)
			return screen.phase == Rr3ScoopScreen.Phase.BUSY
		if state == "scoop_dialog_voices":
			return _step_until(func(): return screen.dialog.text_block != null) and screen.phase == Rr3ScoopScreen.Phase.BUSY
		if not _scoop_phase(Rr3ScoopScreen.Phase.DIALOG):
			return false
		if state == "scoop_dialog":
			return true
		_key(KEY_ENTER)
		if attempt < Rr3ScoopRules.TRY_LIMIT - 1 and not _scoop_phase(Rr3ScoopScreen.Phase.WAITING):
			return false
	_hold(MID_SEQUENCE_TICKS)
	return screen.phase == Rr3ScoopScreen.Phase.BUSY

func _enter_clue(state: String) -> bool:
	ClueSynthetic.install(module.words())
	module.session.set_level(PROFILE_NAME, CLUE_ACTIVITY, 0)
	module.session.set_round_count(PROFILE_NAME, CLUE_ACTIVITY, 0)
	module.session.set_second_instruction_mask(PROFILE_NAME, ALL_INSTRUCTIONS_SEEN)
	if state == "clue_intro":
		return _show(module.show_activity.bind(CLUE_ACTIVITY)) and _screen() is Rr3ClueHoundsMovies and _step_until(func(): return _screen().actor != null)
	if state == "clue_deadline":
		return _show(module.show_clue_deadline.bind(0)) and _screen() is Rr3ClueHoundsMovies
	if not _enter_activity(CLUE_ACTIVITY):
		return false
	var screen = _screen() as Rr3ClueHoundsScreen
	if screen == null:
		return false
	if state == "clue_line":
		return _clue_phase(Rr3ClueHoundsScreen.Phase.LINE)
	if not _clue_phase(Rr3ClueHoundsScreen.Phase.WAITING):
		return false
	match state:
		"clue_waiting":
			return true
		"clue_options":
			_press_spot(Rr3ClueHoundsScreen.OPTIONS_SPOT)
			return module.flow.top_screen() is Rr3OptionsScreen
		"clue_reading":
			_press_spot(Rr3ClueHoundsScreen.SPEAKER_SPOT)
			return screen.reading_clip != ""
		"clue_points":
			_press_spot(Rr3ClueHoundsScreen.WORD_SPOT_PREFIX + str(screen.rules.sentence.group_words(screen.rules.target_group)[0]))
			_press_spot(Rr3ClueHoundsScreen.DONE_SPOT)
			return _step_until(func(): return not screen.frame.meter_pieces.is_empty()) and screen.phase == Rr3ClueHoundsScreen.Phase.BUSY
		"clue_feedback_voices":
			_press_spot(Rr3ClueHoundsScreen.DONE_SPOT)
			return _step_until(func(): return screen.board.feedback_sprite != null)
		"clue_feedback":
			_press_spot(Rr3ClueHoundsScreen.DONE_SPOT)
			return _clue_phase(Rr3ClueHoundsScreen.Phase.FEEDBACK)
	if state != "clue_card":
		return _enter_clue_mystery(screen, state)
	for ii in Rr3ClueHoundsRules.SENTENCE_COUNT * Rr3ClueHoundsRules.TRY_LIMIT:
		if not _clue_phase(Rr3ClueHoundsScreen.Phase.WAITING):
			return false
		_press_spot(Rr3ClueHoundsScreen.DONE_SPOT)
		if not _clue_phase(Rr3ClueHoundsScreen.Phase.FEEDBACK):
			return false
		_key(KEY_ENTER)
	return _step_until(func(): return screen.board.card != null)

func _enter_clue_mystery(screen: Rr3ClueHoundsScreen, state: String) -> bool:
	for ii in Rr3ClueHoundsRules.SENTENCE_COUNT:
		if not _clue_phase(Rr3ClueHoundsScreen.Phase.WAITING):
			return false
		var target = screen.rules.sentence.group_words(screen.rules.target_group)
		_press_spot(Rr3ClueHoundsScreen.WORD_SPOT_PREFIX + str(target[0]))
		_press_spot(Rr3ClueHoundsScreen.DONE_SPOT)
	if state == "clue_award":
		return _step_until(func(): return screen.frame.tokens.size() > 0 and not screen.mystery.is_open())
	if not _step_until(func(): return screen.mystery.view == Rr3ClueHoundsMystery.View.REREAD and screen.phase == Rr3ClueHoundsScreen.Phase.WAITING):
		return false
	if state == "clue_reread":
		return true
	_press_spot(Rr3ClueHoundsScreen.DONE_SPOT)
	if not _step_until(func(): return screen.mystery.view == Rr3ClueHoundsMystery.View.PICTURES and screen.phase == Rr3ClueHoundsScreen.Phase.WAITING):
		return false
	if state == "clue_mystery":
		return true
	if state == "clue_praise":
		_press_spot(Rr3ClueHoundsMystery.PICTURE_SPOT_PREFIX + str(screen.rules.picture_order.find(0)))
	else:
		_key(KEY_LEFT)
	_press_spot(Rr3ClueHoundsScreen.DONE_SPOT)
	return _clue_phase(Rr3ClueHoundsScreen.Phase.FEEDBACK)

func _clue_phase(phase: Rr3ClueHoundsScreen.Phase) -> bool:
	return _step_until(func(): return _screen().phase == phase)

func _enter_peek(state: String) -> bool:
	PeekSynthetic.install(module.words())
	module.session.set_level(PROFILE_NAME, PEEK_ACTIVITY, 0)
	module.session.set_round_count(PROFILE_NAME, PEEK_ACTIVITY, 0)
	module.session.set_second_instruction_mask(PROFILE_NAME, ALL_INSTRUCTIONS_SEEN)
	if state == "peek_deadline":
		return _show(module.show_peek_deadline.bind(0)) and _screen() is Rr3SneakPeekMovies
	if state == "peek_intro" or state == "peek_title":
		return _enter_peek_movies(state)
	if not _enter_activity(PEEK_ACTIVITY):
		return false
	var screen = _screen() as Rr3SneakPeekScreen
	if screen == null:
		return false
	if state == "peek_line":
		return _peek_phase(Rr3SneakPeekScreen.Phase.LINE)
	if not _peek_phase(Rr3SneakPeekScreen.Phase.WAITING):
		return false
	if ["peek_award", "peek_cartoon_screen", "peek_cartoon"].has(state):
		return _enter_peek_reward(screen, state)
	match state:
		"peek_waiting":
			return true
		"peek_options":
			_press_spot(Rr3SneakPeekScreen.OPTIONS_SPOT)
			return module.flow.top_screen() is Rr3OptionsScreen
		"peek_reading":
			_press_spot(Rr3SneakPeekScreen.PLATE_SPOT)
			return _peek_phase(Rr3SneakPeekScreen.Phase.READING)
		"peek_points":
			_press_spot(Rr3SneakPeekScreen.CHOICE_SPOT_PREFIX + str(screen.rules.correct_position))
			return _step_until(func(): return not screen.frame.meter_pieces.is_empty())
	var wrong = Rr3SneakPeekScreen.CHOICE_SPOT_PREFIX + str((screen.rules.correct_position + 1) % Rr3SneakPeekRules.CHOICE_COUNT)
	_press_spot(wrong)
	if state == "peek_feedback_voices":
		return _step_until(func(): return screen.board.bubble.visible)
	if not _peek_phase(Rr3SneakPeekScreen.Phase.FEEDBACK):
		return false
	if state == "peek_feedback":
		return true
	_key(KEY_ENTER)
	for ii in Rr3SneakPeekRules.QUESTION_COUNT * Rr3SneakPeekRules.TRY_LIMIT - 1:
		if not _peek_phase(Rr3SneakPeekScreen.Phase.WAITING):
			return false
		_press_spot(Rr3SneakPeekScreen.CHOICE_SPOT_PREFIX + str((screen.rules.correct_position + 1) % Rr3SneakPeekRules.CHOICE_COUNT))
		if not _peek_phase(Rr3SneakPeekScreen.Phase.FEEDBACK):
			return false
		_key(KEY_ENTER)
	return _step_until(func(): return screen.board.card != null)

func _enter_peek_movies(state: String) -> bool:
	if not _show(module.show_activity.bind(PEEK_ACTIVITY)) or not _screen() is Rr3SneakPeekMovies:
		return false
	if not _step_until(func(): return _screen().part == Rr3SneakPeekMovies.Part.MOVIE):
		return false
	if state == "peek_intro":
		return true
	var scene: Dictionary = _screen().scene
	_key(KEY_ENTER)
	if not _step_until(func(): return _screen().scene != scene):
		return false
	_key(KEY_ENTER)
	return _step_until(func(): return _screen().part == Rr3SneakPeekMovies.Part.TITLE)

func _enter_peek_reward(screen: Rr3SneakPeekScreen, state: String) -> bool:
	for ii in Rr3SneakPeekRules.QUESTION_COUNT:
		if not _peek_phase(Rr3SneakPeekScreen.Phase.WAITING):
			return false
		_press_spot(Rr3SneakPeekScreen.CHOICE_SPOT_PREFIX + str(screen.rules.correct_position))
	if state == "peek_award":
		return _step_until(func(): return not screen.actors().is_empty())
	if not _peek_phase(Rr3SneakPeekScreen.Phase.MENU):
		return false
	if state == "peek_cartoon_screen":
		return true
	_press_spot(Rr3SneakPeekCartoon.SPOT_PREFIX + str(Rr3SneakPeekCartoon.CartoonButton.CARTOON))
	return _step_until(func(): return screen.cartoon.actor != null)

func _peek_phase(phase: Rr3SneakPeekScreen.Phase) -> bool:
	return _step_until(func(): return _screen().phase == phase)

func _enter_ed_words(state: String) -> bool:
	EdSynthetic.install(module.words())
	module.session.set_level(PROFILE_NAME, ED_ACTIVITY, 0)
	if not _enter_activity(ED_ACTIVITY):
		return false
	var screen = _screen() as Rr3EdWordsScreen
	if screen == null or not _ed_phase(Rr3EdWordsScreen.Phase.PART):
		return false
	var right = Rr3EdWordsScreen.PART_SPOT_PREFIX + str(screen.rules.correct_position)
	var wrong = Rr3EdWordsScreen.PART_SPOT_PREFIX + str((screen.rules.correct_position + 1) % Rr3EdWordsRules.CHOICE_COUNT)
	match state:
		"ed_part":
			return true
		"ed_options":
			_press_spot(Rr3EdWordsScreen.OPTIONS_SPOT)
			return module.flow.top_screen() is Rr3OptionsScreen
		"ed_feedback_voices":
			_press_spot(wrong)
			return _step_until(func(): return screen.board.bubble.visible)
		"ed_feedback":
			_press_spot(wrong)
			return _ed_phase(Rr3EdWordsScreen.Phase.FEEDBACK)
	_press_spot(right)
	if not _ed_phase(Rr3EdWordsScreen.Phase.PHRASE):
		return false
	match state:
		"ed_phrase":
			return true
		"ed_typing":
			_press_spot(Rr3EdWordsScreen.ROW_SPOT_PREFIX + str(Rr3EdWordsRules.TYPED_ROW))
			return _ed_phase(Rr3EdWordsScreen.Phase.TYPING)
	_press_spot(Rr3EdWordsScreen.ROW_SPOT_PREFIX + "0")
	if state == "ed_points":
		return _step_until(func(): return not screen.frame.meter_pieces.is_empty())
	for ii in Rr3EdWordsRules.SENTENCE_COUNT - 1:
		if not _ed_phase(Rr3EdWordsScreen.Phase.PART):
			return false
		_press_spot(Rr3EdWordsScreen.PART_SPOT_PREFIX + str(screen.rules.correct_position))
		if not _ed_phase(Rr3EdWordsScreen.Phase.PHRASE):
			return false
		_press_spot(Rr3EdWordsScreen.ROW_SPOT_PREFIX + "0")
	return _ed_phase(Rr3EdWordsScreen.Phase.PAGE)

func _ed_phase(phase: Rr3EdWordsScreen.Phase) -> bool:
	return _step_until(func(): return _screen().phase == phase)

func _asked_by_back() -> bool:
	Portal.handle_back()
	return module.flow.top_screen() is TlcFormDialog

func _open_options() -> bool:
	module.open_options()
	return module.flow.top_screen() is Rr3OptionsScreen

func _leave_by_back(state: String) -> bool:
	if OPENING_STATES.has(state):
		if state == "logo_done":
			Portal.handle_back()
			if not _settle() or _overlaid() or _screen().segment != Rr3Assets.OpeningSegment.SECOND:
				return false
		return _back_and_confirm()
	if state == "clue_options" or state == "peek_options" or state == "ed_options":
		return _close_overlay_and_leave()
	if ACTIVITY_STATES.has(state) or SCOOP_STATES.has(state) or CLUE_STATES.has(state) or PEEK_STATES.has(state) or ED_STATES.has(state):
		return _back_to_menu() and _back_and_confirm()
	if LOCKED_STATES.has(state):
		Portal.handle_back()
		if _overlaid() or exited:
			return false
		return _leave_after_lock(state)
	if OVERLAY_STATES.has(state):
		return _close_overlay_and_leave()
	if QUESTION_STATES.has(state):
		Portal.handle_back()
		if not _settle() or _overlaid() or not _asked_by_back() or not _answer(Rr3QuestionDialog.NO):
			return false
		_hold(2)
		return not exited and not _overlaid() and _back_and_confirm()
	return _back_and_confirm()

func _leave_after_lock(state: String) -> bool:
	match state:
		"sign_in_sound_lock":
			_hold(Rr3Assets.SIGN_IN_SOUND_LOCK_MILLISECONDS / TlcSequence.MILLISECONDS_PER_TICK)
		"sign_in_leaving":
			if not _hold_until(func(): return _screen() is Rr3MainMenuScreen) or not _settle():
				return false
		_:
			if not _hold_until(_is_activity) or not _settle() or not _back_to_menu():
				return false
	return _back_and_confirm()

func _close_overlay_and_leave() -> bool:
	Portal.handle_back()
	_hold(2)
	if exited or _overlaid():
		return false
	if _is_activity() and not _back_to_menu():
		return false
	return _back_and_confirm()

func _leave_by_escape(state: String) -> bool:
	if not _enter(state):
		return false
	_key(KEY_ESCAPE)
	if state == "second" or state == "sign_in" or state == "main_menu":
		if not _overlaid():
			return false
		_key(KEY_ENTER)
	elif _overlaid():
		return false
	_step_until(func(): return exited)
	return exited

func _leave_by_command(route: String) -> bool:
	for command in [Rr3OptionsRules.SAVE_EXIT, Rr3OptionsRules.NEW_PLAYER, Rr3OptionsRules.RETURN_TO_MENU]:
		if not route.begins_with(command):
			continue
		var target = route.trim_prefix(command + "_")
		if not _enter("options_" + target):
			return false
		_press_spot(command)
		if not _hold_until(func(): return module.flow.top_screen() is TlcFormDialog):
			return false
		if command == Rr3OptionsRules.SAVE_EXIT:
			return _confirm_exit()
		var destination = Rr3SignInScreen if command == Rr3OptionsRules.NEW_PLAYER else Rr3MainMenuScreen
		if not _answer(Rr3QuestionDialog.YES) or not _settle() or not is_instance_of(_screen(), destination):
			return false
		return _saved_level() == MARKER_LEVEL and _back_and_confirm()
	return false
