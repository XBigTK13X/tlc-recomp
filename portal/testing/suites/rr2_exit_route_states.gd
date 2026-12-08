extends "res://testing/suites/rr2_exit_route_steps.gd"

const FORCED_PREFIX = "forced_"
const FULL_ITEMS = 9
const FULL_GEMS = 2
const ROUND_CATCHES = 3
const FISH_ATTEMPTS = 20
const STATE_ROUTES = [
	"word_mine_answer",
	"word_mine_praise",
	"word_mine_level_finished",
	"vowel_pond_catch",
	"vowel_pond_praise",
	"vowel_pond_level_finished",
	"word_mine_panel",
	"vowel_pond_panel",
	"match_panel",
	"dance_panel",
	"panel_levels",
	"panel_score",
	"panel_education",
	"panel_message",
	"forced_word_mine_answer",
	"forced_word_mine_praise",
	"forced_word_mine_level_finished",
	"forced_word_mine_help",
	"forced_vowel_pond_praise",
	"forced_vowel_pond_level_finished",
	"forced_vowel_pond_help",
	"forced_vowel_pond_announcement",
	"forced_match_help",
	"forced_dance_help",
	"forced_word_mine_panel",
	"forced_vowel_pond_panel",
	"forced_match_panel",
	"forced_dance_panel",
	"forced_panel_levels",
	"forced_panel_score",
	"forced_panel_education",
	"forced_panel_message",
	"forced_activity_quit_question",
	"panel_main_menu",
	"panel_sign_in",
	"panel_help",
]

func _leave_state(route: String) -> bool:
	match route:
		"panel_main_menu":
			if not _enter_activity_panel(Rr2Assets.Activity.DANCE):
				return false
			_press_panel_button(Rr2Assets.PANEL_MAIN_MENU_BUTTON)
			return _step_until(func(): return _base_is(Rr2Module.MainMenuScreen)) and _back_and_confirm()
		"panel_sign_in":
			if not _enter_control_panel():
				return false
			_press_panel_button(Rr2Assets.PANEL_SIGN_IN_BUTTON)
			return _step_until(func(): return _base_is(Rr2Module.SignInScreen)) and _back_and_confirm()
		"panel_help":
			if not _enter_activity_panel(Rr2Assets.Activity.DANCE):
				return false
			_press_panel_button(Rr2Assets.PANEL_HELP_BUTTON)
			if not _step_until(func(): return module.flow.overlays().is_empty()):
				return false
			_hold(MID_SEQUENCE_TICKS)
			return _back_to_menu() and _back_and_confirm()
	var forced = route.begins_with(FORCED_PREFIX)
	if not _enter_state(route.trim_prefix(FORCED_PREFIX)):
		return false
	if forced:
		return _force()
	if _top_is(Rr2Module.MessageDialog):
		module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(Rr2Assets.DIALOG_OK_HOTSPOT.get_center())))
		if not _step_until(func(): return _top_is(Rr2Module.ControlPanel) and module.flow.top_screen().is_idle()):
			return false
	if not module.flow.overlays().is_empty() and not _close_overlays():
		return false
	return _step_until(_is_accepting_back) and _back_to_menu() and _back_and_confirm()

func _is_accepting_back() -> bool:
	if _base_is(Rr2Module.WordMineScreen):
		return [Rr2WordMineScreen.Phase.IDLE, Rr2WordMineScreen.Phase.TITLE, Rr2WordMineScreen.Phase.LESSON].has(module.flow.base_screen().phase)
	if _base_is(Rr2Module.VowelPondScreen):
		return [Rr2VowelPondScreen.Phase.IDLE, Rr2VowelPondScreen.Phase.ANNOUNCING, Rr2VowelPondScreen.Phase.TITLE, Rr2VowelPondScreen.Phase.TEACHING].has(module.flow.base_screen().phase)
	return true

func _step_until_heard(keys: Array) -> bool:
	for tick_number in ROUTE_TICK_LIMIT:
		if keys.has(sound.current_key()):
			return true
		clock.step_ticks(1)
		if keys.has(sound.current_key()):
			return true
		sound.notify_playback_finished()
	return false

func _enter_state(state: String) -> bool:
	match state:
		"word_mine_answer":
			return _enter_word_mine_round(0, 0) and _answer_word_mine()
		"word_mine_praise":
			return _enter_word_mine_round(0, 0) and _answer_word_mine_round() and _step_until_heard(Rr2Assets.WORD_MINE_FIRST_PRAISE_SPEECH + Rr2Assets.WORD_MINE_PRAISE_SPEECH)
		"word_mine_level_finished":
			return _enter_word_mine_round(FULL_ITEMS, FULL_GEMS) and _answer_word_mine_round() and _step_until_heard(Rr2Assets.WORD_MINE_LEVEL_FINISHED_SPEECH[0])
		"word_mine_help":
			_enter_word_mine()
			module.flow.base_screen().play_help()
			_hold(MID_SEQUENCE_TICKS)
			return _word_mine_is(Rr2WordMineScreen.Phase.LESSON)
		"vowel_pond_catch":
			return _enter_vowel_pond_round(0, 0) and _catch_fish()
		"vowel_pond_praise":
			return _enter_vowel_pond_round(0, 0) and _catch_vowel_pond_round() and _step_until(func(): return module.flow.base_screen().raccoon.is_running())
		"vowel_pond_level_finished":
			return _enter_vowel_pond_round(FULL_ITEMS, FULL_GEMS) and _catch_vowel_pond_round() and _step_until_heard(Rr2Assets.VOWEL_POND_LEVEL_FINISHED_SPEECH[0])
		"vowel_pond_help":
			if not _enter_vowel_pond():
				return false
			module.flow.base_screen().play_help()
			_hold(MID_SEQUENCE_TICKS)
			return _vowel_pond_is(Rr2VowelPondScreen.Phase.TEACHING)
		"vowel_pond_announcement":
			_enter_vowel_pond_announcement()
			return _vowel_pond_is(Rr2VowelPondScreen.Phase.ANNOUNCING)
		"match_help":
			if not _enter_match():
				return false
			module.flow.base_screen().play_help()
			_hold(MID_SEQUENCE_TICKS)
			return module.flow.base_screen().rabbit.is_helping()
		"dance_help":
			if not _enter_dance():
				return false
			module.flow.base_screen().play_help()
			_hold(MID_SEQUENCE_TICKS)
			return _base_is(Rr2Module.DanceScreen)
		"word_mine_panel":
			return _enter_activity_panel(Rr2Assets.Activity.WORD_MINE)
		"vowel_pond_panel":
			return _enter_activity_panel(Rr2Assets.Activity.VOWEL_POND)
		"match_panel":
			return _enter_activity_panel(Rr2Assets.Activity.MATCH)
		"dance_panel":
			return _enter_activity_panel(Rr2Assets.Activity.DANCE)
		"panel_levels":
			return _enter_panel_page(Rr2Assets.PANEL_LEVELS_BUTTON)
		"panel_score":
			return _enter_panel_page(Rr2Assets.PANEL_SCORE_BUTTON)
		"panel_education":
			return _enter_panel_page(Rr2Assets.PANEL_EDUCATION_BUTTON)
		"panel_message":
			return _enter_panel_message()
		"activity_quit_question":
			if not _enter_activity_panel(Rr2Assets.Activity.DANCE):
				return false
			_press_panel_button(Rr2Assets.PANEL_EXIT_BUTTON)
			return _step_until(func(): return _top_is(Rr2Module.QuitDialog)) and _base_is(Rr2Module.DanceScreen)
	return false

func _close_overlays() -> bool:
	Portal.handle_back()
	return _step_until(func(): return module.flow.overlays().is_empty())

func _enter_word_mine_round(items: int, gems: int) -> bool:
	_set_progress(WORD_MINE_ACTIVITY, items, gems)
	_enter_word_mine()
	return _step_until(_is_word_mine_ready)

func _is_word_mine_ready() -> bool:
	return _word_mine_is(Rr2WordMineScreen.Phase.IDLE) and not sound.is_playing()

func _answer_word_mine() -> bool:
	var tiles = module.flow.base_screen().rules.current.tiles
	for tile_index in tiles.size():
		if tiles[tile_index].present and tiles[tile_index].correct:
			module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(Rr2Assets.WORD_MINE_TILE_RECTS[tile_index].get_center())))
			return _word_mine_is(Rr2WordMineScreen.Phase.RESOLVING)
	return false

func _answer_word_mine_round() -> bool:
	for answer_number in ROUND_CATCHES:
		if not _step_until(_is_word_mine_ready) or not _answer_word_mine():
			return false
	return true

func _enter_vowel_pond_round(items: int, gems: int) -> bool:
	_set_progress(VOWEL_POND_ACTIVITY, items, gems)
	return _enter_vowel_pond()

func _catch_fish() -> bool:
	for attempt in FISH_ATTEMPTS:
		if not _step_until(func(): return _vowel_pond_is(Rr2VowelPondScreen.Phase.IDLE) and module.flow.base_screen().swimmers.is_waiting()):
			return false
		var screen = module.flow.base_screen()
		var side = screen.swimmers.fish.side
		if side > 0:
			module.flow.handle_input(EngineTestSupport.key_press(KEY_LEFT if side == 1 else KEY_RIGHT))
			return screen.phase == Rr2VowelPondScreen.Phase.RESOLVING
		screen.swimmers.let_go()
	return false

func _catch_vowel_pond_round() -> bool:
	for catch_number in ROUND_CATCHES:
		if not _catch_fish():
			return false
	return true

func _set_progress(activity: String, items: int, gems: int) -> void:
	module.session.set_level(PROFILE_NAME, activity, 0)
	module.session.set_item_count(PROFILE_NAME, activity, 0, items)
	module.session.set_gem_count(PROFILE_NAME, activity, 0, gems)

func _enter_activity_panel(activity: Rr2Assets.Activity) -> bool:
	match activity:
		Rr2Assets.Activity.WORD_MINE:
			_enter_word_mine()
		Rr2Assets.Activity.VOWEL_POND:
			if not _enter_vowel_pond():
				return false
		Rr2Assets.Activity.MATCH:
			if not _enter_match():
				return false
		Rr2Assets.Activity.DANCE:
			if not _enter_dance():
				return false
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(Rr2Assets.PANEL_ACTIVITY_OPEN_SPOTS[activity].get_center())))
	return _wait_for_panel()

func _enter_panel_page(button_sheet: String) -> bool:
	if not _enter_activity_panel(Rr2Assets.Activity.DANCE):
		return false
	var panel = module.flow.top_screen()
	var main_page = panel.current_page()
	_press_panel_button(button_sheet)
	return _step_until(func(): return panel.current_page() != main_page and panel.is_idle())

func _enter_panel_message() -> bool:
	if not _enter_activity_panel(Rr2Assets.Activity.DANCE):
		return false
	module.session.set_speech_enabled(PROFILE_NAME, false)
	_press_panel_button(Rr2Assets.PANEL_HELP_BUTTON)
	var shown = _step_until(func(): return _top_is(Rr2Module.MessageDialog))
	module.session.set_speech_enabled(PROFILE_NAME, true)
	return shown
