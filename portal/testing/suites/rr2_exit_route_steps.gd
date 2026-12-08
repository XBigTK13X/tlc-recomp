extends "res://testing/suites/shell_exit_routes.gd"

const MID_SEQUENCE_TICKS = 12
const PROFILE_NAME = "Stress"
const ACTIVITY = "dance"
const MATCH_ACTIVITY = "match"
const WORD_MINE_ACTIVITY = "word_mine"
const VOWEL_POND_ACTIVITY = "vowel_pond"
const MARKER_ACTIVITY = "dance"
const MARKER_LEVEL = 2

var module: Rr2Module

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
	_set_dance_flags(Rr2DanceScreen.DEMO_SEEN_FLAG)
	_enter_dance_intro()
	module.flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))
	return _step_until(func(): return _base_is(Rr2Module.DanceScreen))

func _set_dance_flags(flags: int) -> void:
	module.session.set_activity_flags(PROFILE_NAME, ACTIVITY, module.level(ACTIVITY), flags)

func _enter_dance_demo() -> bool:
	_set_dance_flags(0)
	_enter_dance_intro()
	module.flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))
	var entered = _step_until(func(): return _base_is(Rr2Module.DanceScreen))
	_hold(MID_SEQUENCE_TICKS)
	return entered and module.flow.base_screen().phase == Rr2DanceScreen.Phase.DEMO

func _enter_dance_celebration() -> bool:
	if not _enter_dance_round_end():
		return false
	return _step_until(func(): return module.flow.base_screen().phase == Rr2DanceScreen.Phase.CELEBRATING)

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

func _press_panel_button(button_sheet: String) -> void:
	var panel = module.flow.top_screen()
	var button = panel.current_page().button_with_sheet(button_sheet)
	var spot_name = panel.BUTTON_SPOT_PREFIX + str(panel.current_page().buttons.find(button))
	module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(panel.hotspots.spot_rect(spot_name).get_center())))

func _back_to_menu() -> bool:
	Portal.handle_back()
	var asked = not module.flow.overlays().is_empty()
	return not asked and _step_until(func(): return _base_is(Rr2Module.MainMenuScreen))

func _back_and_confirm() -> bool:
	Portal.handle_back()
	return _confirm_quit(Rr2Module.QuitDialog, Rr2Assets.QUIT_YES_HOTSPOT)
