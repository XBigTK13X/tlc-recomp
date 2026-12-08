extends "res://testing/suites/shell_exit_routes.gd"

const ROUTES = [
	"boot",
	"title_presents",
	"title_station",
	"sign_in",
	"main_menu",
	"activity_naming",
	"train_ride",
	"dance",
	"dance_intro",
	"dance_round_end",
	"word_mine",
	"word_mine_intro",
	"word_mine_lesson",
	"word_mine_help",
	"vowel_pond",
	"vowel_pond_announcement",
	"vowel_pond_title",
	"vowel_pond_lesson",
	"vowel_pond_help",
	"match",
	"match_intro",
	"match_cleared",
	"match_demo",
	"match_help",
	"control_panel",
	"panel_exit",
	"activity_panel_exit",
	"forced_title",
	"forced_message_dialog",
	"forced_main_menu",
	"forced_activity_naming",
	"forced_train_ride",
	"forced_dance",
	"forced_dance_intro",
	"forced_dance_round_end",
	"forced_word_mine",
	"forced_word_mine_intro",
	"forced_word_mine_lesson",
	"forced_vowel_pond",
	"forced_vowel_pond_title",
	"forced_vowel_pond_lesson",
	"forced_match",
	"forced_match_intro",
	"forced_match_demo",
	"forced_match_cleared",
	"forced_control_panel",
	"forced_quit_question",
	"forced_goodbye",
]
const TITLE_ROUTES = ["boot", "title_presents", "title_station", "forced_title"]
const MID_SEQUENCE_TICKS = 12
const PROFILE_NAME = "Stress"
const ACTIVITY = "dance"
const MATCH_ACTIVITY = "match"
const WORD_MINE_ACTIVITY = "word_mine"
const VOWEL_POND_ACTIVITY = "vowel_pond"
const MARKER_ACTIVITY = "dance"
const MARKER_LEVEL = 2

var module: Rr2Module

static func route_for_cycle(cycle_index: int) -> String:
	return ROUTES[cycle_index % ROUTES.size()]

func leave(portal_host: Node, route: String) -> bool:
	module = portal_host.module
	_begin(portal_host)
	if module.back_exits_game():
		return false
	if TITLE_ROUTES.has(route):
		return _leave_title(route)
	_prepare_player()
	var left = _leave_signed_in(route)
	var saved = Rr2Session.load_from(host.game_host.save_directory)
	return left and saved.level(PROFILE_NAME, MARKER_ACTIVITY) == MARKER_LEVEL

func _module() -> TlcShellModule:
	return module

func _prepare_player() -> void:
	if not module.session.profile_names().has(PROFILE_NAME):
		module.session.create_profile(PROFILE_NAME)
	module.sign_in(PROFILE_NAME)
	module.session.mark_control_panel_opened(PROFILE_NAME)
	module.session.set_level(PROFILE_NAME, MARKER_ACTIVITY, MARKER_LEVEL)
	module.menu_tour_heard = false

func _leave_title(route: String) -> bool:
	match route:
		"boot":
			_go(func(): module.flow.goto(module._screen(Rr2Module.BootScreen)))
		"title_presents", "forced_title":
			_go(module.show_title_presents)
			_hold(MID_SEQUENCE_TICKS)
		"title_station":
			_go(module.show_title_station)
	if route == "forced_title":
		return _force()
	Portal.handle_back()
	var asked = not module.flow.overlays().is_empty()
	_step()
	return exited and not asked

func _leave_signed_in(route: String) -> bool:
	match route:
		"sign_in":
			_go(module.show_sign_in)
			Portal.handle_back()
		"main_menu":
			_enter_main_menu()
			Portal.handle_back()
		"activity_naming":
			_enter_naming()
			return _back_to_menu() and _back_and_confirm()
		"train_ride":
			_enter_train_ride()
			return _back_to_menu() and _back_and_confirm()
		"dance":
			return _enter_dance() and _back_to_menu() and _back_and_confirm()
		"dance_intro":
			_enter_dance_intro()
			return _base_is(Rr2Module.DanceIntroScreen) and _back_to_menu() and _back_and_confirm()
		"dance_round_end":
			return _enter_dance_round_end() and _back_to_menu() and _back_and_confirm()
		"word_mine":
			_enter_word_mine()
			return _base_is(Rr2Module.WordMineScreen) and _back_to_menu() and _back_and_confirm()
		"word_mine_intro":
			_enter_word_mine_intro()
			return _word_mine_is(Rr2WordMineScreen.Phase.TITLE) and _back_to_menu() and _back_and_confirm()
		"word_mine_lesson":
			_enter_word_mine_lesson()
			return _word_mine_is(Rr2WordMineScreen.Phase.LESSON) and _back_to_menu() and _back_and_confirm()
		"word_mine_help":
			_enter_word_mine()
			module.flow.base_screen().play_help()
			_hold(MID_SEQUENCE_TICKS)
			return _word_mine_is(Rr2WordMineScreen.Phase.LESSON) and _back_to_menu() and _back_and_confirm()
		"vowel_pond":
			return _enter_vowel_pond() and _back_to_menu() and _back_and_confirm()
		"vowel_pond_announcement":
			_enter_vowel_pond_announcement()
			return _vowel_pond_is(Rr2VowelPondScreen.Phase.ANNOUNCING) and _back_to_menu() and _back_and_confirm()
		"vowel_pond_title":
			_enter_vowel_pond_title()
			return _vowel_pond_is(Rr2VowelPondScreen.Phase.TITLE) and _back_to_menu() and _back_and_confirm()
		"vowel_pond_lesson":
			_enter_vowel_pond_lesson()
			return _vowel_pond_is(Rr2VowelPondScreen.Phase.TEACHING) and _back_to_menu() and _back_and_confirm()
		"vowel_pond_help":
			if not _enter_vowel_pond():
				return false
			module.flow.base_screen().play_help()
			_hold(MID_SEQUENCE_TICKS)
			return _vowel_pond_is(Rr2VowelPondScreen.Phase.TEACHING) and _back_to_menu() and _back_and_confirm()
		"match":
			return _enter_match() and _back_to_menu() and _back_and_confirm()
		"match_intro":
			_enter_match_intro()
			return _base_is(Rr2Module.MatchIntroScreen) and _back_to_menu() and _back_and_confirm()
		"match_cleared":
			return _enter_match_cleared() and _back_to_menu() and _back_and_confirm()
		"match_demo":
			return _enter_match_demo() and _back_to_menu() and _back_and_confirm()
		"match_help":
			if not _enter_match():
				return false
			module.flow.base_screen().play_help()
			_hold(MID_SEQUENCE_TICKS)
			return module.flow.base_screen().rabbit.is_helping() and _back_to_menu() and _back_and_confirm()
		"control_panel":
			if not _enter_control_panel():
				return false
			Portal.handle_back()
			if not _step_until(func(): return module.flow.overlays().is_empty()):
				return false
			return _back_and_confirm()
		"panel_exit":
			if not _enter_control_panel():
				return false
			_press_panel_exit()
		"activity_panel_exit":
			if not _enter_dance():
				return false
			module.open_control_panel(ACTIVITY)
			if not _wait_for_panel():
				return false
			_press_panel_exit()
		"forced_message_dialog":
			_go(module.show_sign_in)
			module.open_message_dialog(Rr2Assets.DIALOG_DELETE_NAME_MESSAGE, true, func(_accepted): pass)
			_hold(1)
			Portal.handle_back()
			_hold(1)
			return _top_is(Rr2Module.MessageDialog) and _force()
		"forced_main_menu":
			_enter_main_menu()
			return host.game_host.sound.is_playing() and _force()
		"forced_activity_naming":
			_enter_naming()
			return host.game_host.sound.is_playing() and not module.flow.base_screen().riding and _force()
		"forced_train_ride":
			_enter_train_ride()
			return module.flow.base_screen().riding and _force()
		"forced_dance":
			if not _enter_dance():
				return false
			module.flow.handle_input(EngineTestSupport.key_press(KEY_RIGHT))
			_hold(MID_SEQUENCE_TICKS)
			return _force()
		"forced_dance_intro":
			_enter_dance_intro()
			return _base_is(Rr2Module.DanceIntroScreen) and _force()
		"forced_dance_round_end":
			return _enter_dance_round_end() and _force()
		"forced_word_mine":
			_enter_word_mine()
			module.flow.handle_input(EngineTestSupport.key_press(KEY_RIGHT))
			module.flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))
			_hold(MID_SEQUENCE_TICKS)
			return _word_mine_is(Rr2WordMineScreen.Phase.RESOLVING) and _force()
		"forced_word_mine_intro":
			_enter_word_mine_intro()
			return _word_mine_is(Rr2WordMineScreen.Phase.TITLE) and _force()
		"forced_word_mine_lesson":
			_enter_word_mine_lesson()
			return _word_mine_is(Rr2WordMineScreen.Phase.LESSON) and _force()
		"forced_vowel_pond":
			if not _enter_vowel_pond():
				return false
			module.flow.handle_input(EngineTestSupport.key_press(KEY_LEFT))
			_hold(MID_SEQUENCE_TICKS)
			return _vowel_pond_is(Rr2VowelPondScreen.Phase.RESOLVING) and _force()
		"forced_vowel_pond_title":
			_enter_vowel_pond_title()
			return _vowel_pond_is(Rr2VowelPondScreen.Phase.TITLE) and _force()
		"forced_vowel_pond_lesson":
			_enter_vowel_pond_lesson()
			return _vowel_pond_is(Rr2VowelPondScreen.Phase.TEACHING) and _force()
		"forced_match":
			if not _enter_match():
				return false
			module.flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))
			_hold(MID_SEQUENCE_TICKS)
			return _force()
		"forced_match_intro":
			_enter_match_intro()
			return _base_is(Rr2Module.MatchIntroScreen) and _force()
		"forced_match_demo":
			return _enter_match_demo() and _force()
		"forced_match_cleared":
			return _enter_match_cleared() and _force()
		"forced_control_panel":
			return _enter_control_panel() and _force()
		"forced_quit_question":
			_enter_main_menu()
			Portal.handle_back()
			_hold(1)
			return _top_is(Rr2Module.QuitDialog) and sound.current_key() == Rr2Assets.QUIT_QUESTION_SPEECH and _force()
		"forced_goodbye":
			_enter_main_menu()
			Portal.handle_back()
			module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(Rr2Assets.QUIT_YES_HOTSPOT.get_center())))
			_hold(1)
			return sound.current_key() == Rr2Assets.QUIT_GOODBYE_SPEECH and not exited and _force()
	return _confirm_quit(Rr2Module.QuitDialog, Rr2Assets.QUIT_YES_HOTSPOT)

func _hold(count: int) -> void:
	clock.step_ticks(count)

func _force() -> bool:
	if exited:
		return false
	module.exit_requested.emit()
	return exited

func _enter_main_menu() -> void:
	module.show_main_menu()
	_hold(2)

func _enter_naming() -> void:
	module.show_train_ride(ACTIVITY)
	_hold(2)

func _enter_train_ride() -> void:
	_go(func(): module.show_train_ride(ACTIVITY))
	_step_until(func(): return _base_is(Rr2Module.TrainRideScreen) and module.flow.base_screen().riding)

func _enter_dance_intro() -> void:
	_go(func(): module.show_activity(ACTIVITY))
	_hold(1)

func _enter_dance() -> bool:
	_enter_dance_intro()
	module.flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))
	return _step_until(func(): return _base_is(Rr2Module.DanceScreen))

func _enter_dance_round_end() -> bool:
	if not _enter_dance():
		return false
	var screen = module.flow.base_screen()
	for rank in Rr2DanceRules.DANCER_COUNT:
		var dancer = screen.rules.dancers[screen.rules.dancer_with_rank(rank)]
		screen.on_hotspot(Rr2DanceBoard.BALE_SPOT_PREFIX + str(dancer.column))
		screen.on_hotspot(Rr2DanceBoard.FLOOR_SPOT_PREFIX + str(rank))
	return screen.phase == Rr2DanceScreen.Phase.PRAISING

func _enter_word_mine_intro() -> void:
	_go(func(): module.show_activity(WORD_MINE_ACTIVITY))

func _enter_word_mine_lesson() -> void:
	_set_word_mine_flags(0)
	_enter_word_mine_intro()
	module.flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))
	_hold(MID_SEQUENCE_TICKS)

func _enter_word_mine() -> void:
	_set_word_mine_flags(Rr2WordMineScreen.LESSON_HEARD_FLAG)
	_enter_word_mine_intro()
	module.flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))
	_hold(1)

func _set_word_mine_flags(flags: int) -> void:
	module.session.set_activity_flags(PROFILE_NAME, WORD_MINE_ACTIVITY, module.level(WORD_MINE_ACTIVITY), flags)

func _word_mine_is(phase: Rr2WordMineScreen.Phase) -> bool:
	return _base_is(Rr2Module.WordMineScreen) and module.flow.base_screen().phase == phase

func _enter_vowel_pond_title() -> void:
	_go(func(): module.show_activity(VOWEL_POND_ACTIVITY))
	_hold(1)

func _enter_vowel_pond_lesson() -> void:
	_set_vowel_pond_flags(0)
	_enter_vowel_pond_title()
	module.flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))
	_hold(MID_SEQUENCE_TICKS)

func _enter_vowel_pond_announcement() -> void:
	_set_vowel_pond_flags(Rr2VowelPondScreen.LESSON_HEARD_FLAG)
	_enter_vowel_pond_title()
	module.flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))
	_hold(MID_SEQUENCE_TICKS)

func _set_vowel_pond_flags(flags: int) -> void:
	module.session.set_activity_flags(PROFILE_NAME, VOWEL_POND_ACTIVITY, module.level(VOWEL_POND_ACTIVITY), flags)

func _enter_vowel_pond() -> bool:
	_enter_vowel_pond_announcement()
	module.flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))
	return _step_until(func(): return _vowel_pond_is(Rr2VowelPondScreen.Phase.IDLE) and module.flow.base_screen().swimmers.is_waiting())

func _vowel_pond_is(phase: Rr2VowelPondScreen.Phase) -> bool:
	return _base_is(Rr2Module.VowelPondScreen) and module.flow.base_screen().phase == phase

func _enter_match_intro(demo_heard: bool = true) -> void:
	var flags = Rr2MatchScreen.DEMO_HEARD_FLAG if demo_heard else 0
	module.session.set_activity_flags(PROFILE_NAME, MATCH_ACTIVITY, module.level(MATCH_ACTIVITY), flags)
	_go(func(): module.show_activity(MATCH_ACTIVITY))
	_hold(1)

func _enter_match(demo_heard: bool = true) -> bool:
	_enter_match_intro(demo_heard)
	module.flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))
	return _step_until(func(): return _base_is(Rr2Module.MatchScreen))

func _enter_match_demo() -> bool:
	if not _enter_match(false):
		return false
	_hold(MID_SEQUENCE_TICKS)
	return module.flow.base_screen().phase == Rr2MatchScreen.Phase.DEMO

func _enter_match_cleared() -> bool:
	if not _enter_match():
		return false
	var screen = module.flow.base_screen()
	var cards = screen.rules.cards
	for pair_number in Rr2MatchRules.PAIR_COUNT:
		for card_index in cards.size():
			if cards[card_index].pair == pair_number:
				screen.on_hotspot(Rr2MatchBoard.CARD_SPOT_PREFIX + str(card_index))
	screen.on_key(KEY_ENTER)
	return screen.phase == Rr2MatchScreen.Phase.CLEARED

func _enter_control_panel() -> bool:
	module.menu_tour_heard = true
	_go(module.show_main_menu)
	module.open_control_panel()
	return _wait_for_panel()

func _wait_for_panel() -> bool:
	if not _step_until(func(): return _top_is(Rr2Module.ControlPanel) and module.flow.top_screen().is_idle()):
		return false
	_step()
	return true

func _press_panel_exit() -> void:
	var panel = module.flow.top_screen()
	var button = panel.current_page().button_with_sheet(Rr2Assets.PANEL_EXIT_BUTTON)
	var spot_name = panel.BUTTON_SPOT_PREFIX + str(panel.current_page().buttons.find(button))
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(panel.hotspots.spot_rect(spot_name).get_center())))

func _back_to_menu() -> bool:
	Portal.handle_back()
	var asked = not module.flow.overlays().is_empty()
	return not asked and _step_until(func(): return _base_is(Rr2Module.MainMenuScreen))

func _back_and_confirm() -> bool:
	Portal.handle_back()
	return _confirm_quit(Rr2Module.QuitDialog, Rr2Assets.QUIT_YES_HOTSPOT)
