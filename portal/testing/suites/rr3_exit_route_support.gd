extends "res://testing/suites/shell_exit_routes.gd"

const PlaceholderScreen = preload("res://game/rr3/screen/rr3_placeholder_screen.gd")
const PROFILE_NAME = "Stress"
const MARKER_ACTIVITY = "whats_the_scoop"
const MARKER_LEVEL = 2
const SETTLE_TICK_LIMIT = 100
const LOGO_TICK_LIMIT = 600
const MID_SEQUENCE_TICKS = 5
const FORCED_PREFIX = "forced_"
const PRESS = Rr3MainMenuRules.PRINTING_PRESS
const TYPED_TEXT = "Ab"
const HELP_PREFIX = "help_over_"
const HELP_BASES = ["activity_whats_the_scoop", "clue_waiting", "peek_waiting", "ed_typing", "press_board"]
const ALL_INSTRUCTIONS_SEEN = 0xFFFFF
const SCOOP_STATES = ["scoop_arrival", "scoop_waiting", "scoop_replay", "scoop_right", "scoop_points", "scoop_wrong", "scoop_dialog_voices", "scoop_dialog", "scoop_reveal", "scoop_intro_first", "scoop_intro_second", "scoop_demo", "scoop_award", "scoop_deadline"]
const CLUE_ACTIVITY = "clue_hounds"
const CLUE_STATES = ["clue_line", "clue_waiting", "clue_reading", "clue_points", "clue_feedback_voices", "clue_feedback", "clue_card", "clue_intro", "clue_award", "clue_reread", "clue_mystery", "clue_mystery_feedback", "clue_deadline", "clue_praise", "clue_options"]
const OPENING_STATES = ["logo", "logo_done", "second", "titles", "continue"]
const SHELL_STATES = ["sign_in", "sign_in_typing", "main_menu", "press_animation", "dissolving"]
const LOCKED_STATES = ["sign_in_sound_lock", "sign_in_leaving", "main_menu_picking", "main_menu_leaving"]
const PEEK_ACTIVITY = "sneak_peek"
const PEEK_STATES = ["peek_line", "peek_waiting", "peek_reading", "peek_points", "peek_feedback_voices", "peek_feedback", "peek_card", "peek_options", "peek_intro", "peek_title", "peek_award", "peek_cartoon_screen", "peek_cartoon", "peek_deadline"]
const ED_ACTIVITY = "ed_words"
const ED_STATES = ["ed_part", "ed_phrase", "ed_typing", "ed_points", "ed_feedback_voices", "ed_feedback", "ed_page", "ed_options", "ed_intro", "ed_line", "ed_award", "ed_praise", "ed_deadline"]
const ACTIVITY_STATES = ["activity_whats_the_scoop", "activity_clue_hounds", "activity_sneak_peek", "activity_ed_words"]
const PRESS_STATES = ["press_board", "press_question", "press_movie", "press_printing", "press_exported"]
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

func _type_text(text: String) -> void:
	for character in text:
		var event = EngineTestSupport.key_press(OS.find_keycode_from_string(character.to_upper()))
		event.unicode = character.unicode_at(0)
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
	if activity == PRESS:
		return _show(module.show_press_board) and _screen() is Rr3PressScreen
	return _screen() is PlaceholderScreen and _screen().activity == activity

func _is_activity() -> bool:
	return _screen() is PlaceholderScreen or _screen() is Rr3ScoopScreen or _screen() is Rr3ScoopMovies or _screen() is Rr3ClueHoundsScreen or _screen() is Rr3SneakPeekScreen or _screen() is Rr3ClueHoundsMovies or _screen() is Rr3EdWordsScreen or _screen() is Rr3EdWordsMovies

func _open_options() -> bool:
	module.open_options()
	return module.flow.top_screen() is Rr3OptionsScreen

func _asked_by_back() -> bool:
	Portal.handle_back()
	return module.flow.top_screen() is TlcFormDialog
