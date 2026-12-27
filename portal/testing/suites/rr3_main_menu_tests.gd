extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const PACK_PATH = "res://retail/rr3.tlczip"
const SAVE_DIRECTORY = "user://test_rr3_main_menu/"
const PROFILE_NAME = "Amy"
const MAIN_MENU_SCREEN = "res://game/rr3/screen/rr3_main_menu_screen.gd"
const CLUE_MOVIES_SCREEN = "res://game/rr3/clue_hounds/clue_hounds_movies.gd"
const PEEK_MOVIES_SCREEN = "res://game/rr3/sneak_peek/sneak_peek_movies.gd"
const ED_WORDS_MOVIES_SCREEN = "res://game/rr3/ed_words/ed_words_movies.gd"
const ALL_INSTRUCTIONS_SEEN = 0xFFFFF
const SCOOP_SCREEN = "res://game/rr3/whats_the_scoop/scoop_movies.gd"
const SETTLE_TICKS = 6
const PICK_TICKS = 8
const DISSOLVE_TICKS = 6
const ANIMATION_DELAY_TICKS = 58
const ANIMATION_WINDOW_TICKS = 30
const CLOSE_INPUTS = ["enter", "space", "escape", "message", "button"]

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: Rr3Module
	var finished_keys: Array = []

	func record(key: String) -> void:
		finished_keys.append(key)

	func menu() -> Rr3MainMenuScreen:
		return module.flow.base_screen() as Rr3MainMenuScreen

	func overlay() -> Rr3PressNotReadyScreen:
		return module.flow.top_screen() as Rr3PressNotReadyScreen

	func dialog() -> TlcFormDialog:
		return module.flow.top_screen() as TlcFormDialog

	func key(keycode: Key) -> void:
		module.flow.handle_input(EngineTestSupport.key_press(keycode))

	func click_rect(rect: Rect2i) -> void:
		click(Vector2(rect.get_center()))
		step()

	func answer(button_name: String) -> void:
		click(Vector2(dialog().hotspots.spot_rect(dialog().button_spot(button_name)).get_center()))
		step(2)

	func playing() -> String:
		return host.sound.current_key()

	func music() -> String:
		return host.use_music_player().current_key()

	func _module() -> TlcShellModule:
		return module

func run(runner: Node) -> void:
	_test_rules(runner)
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_entry(runner)
	_test_activities(runner)
	_test_finished_marks(runner)
	_test_press_not_ready(runner)
	_test_press_ready(runner)
	_test_sound_control(runner)
	_test_quit(runner)
	_test_options(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "RR3 main menu logs no errors " + str(errors))

func _test_rules(runner: Node) -> void:
	var none = [false, false, false, false]
	var some = [true, false, true, false]
	var all = [true, true, true, true]
	for ii in Rr3Session.ACTIVITIES.size():
		runner.assert_true(Rr3MainMenuRules.pick(ii, none) == Rr3Session.ACTIVITIES[ii], "place %d picks its activity" % ii)
	runner.assert_true(Rr3MainMenuRules.pick(4, some) == Rr3MainMenuRules.NOT_READY and Rr3MainMenuRules.pick(4, all) == Rr3MainMenuRules.PRINTING_PRESS, "the Press needs every story")
	var sounds = Rr3Assets.PRESS_NOT_READY_MISSING_SOUNDS
	runner.assert_true(Rr3MainMenuRules.missing_lines(some) == [Rr3Assets.PRESS_NOT_READY_INTRO_SOUND, sounds[1], sounds[3]] and Rr3MainMenuRules.missing_lines(all).is_empty(), "missing lines follow the unfinished activities in order")

func _menu(runner: Node, finished: Array = [], voice: bool = true) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var session = Rr3Session.load_from(SAVE_DIRECTORY)
	session.create_profile(PROFILE_NAME)
	session.set_active_profile(PROFILE_NAME)
	for activity in finished:
		session.set_finished(PROFILE_NAME, activity, true)
	session.set_voice_enabled(voice)
	session.set_level_instruction_mask(PROFILE_NAME, ALL_INSTRUCTIONS_SEEN)
	session.save()
	var harness = Harness.new()
	harness.attach(runner, "rr3", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = Rr3Module.new()
	harness.start_module()
	harness.finishes_sounds = false
	harness.host.sound.finished.connect(harness.record)
	harness.module.show_main_menu()
	harness.step(SETTLE_TICKS)
	return harness

func _test_entry(runner: Node) -> void:
	var harness = _menu(runner)
	var stage = harness.module.stage
	runner.assert_true(harness.menu() != null and stage.background_key == Rr3Assets.MAIN_MENU_BACKGROUND and stage.palette_key == Rr3Assets.MAIN_MENU_PALETTE, "the menu shows its scene")
	runner.assert_true(harness.music() == Rr3Assets.MAIN_MENU_MUSIC and harness.playing() == Rr3Assets.MAIN_MENU_PROMPT_SOUND, "the song and the instruction start")
	runner.assert_true(harness.menu().finished_marks.is_empty() and harness.menu().press_animation == null, "a new player has no marks and no Press animation")
	harness.key(KEY_ENTER)
	harness.key(KEY_SPACE)
	harness.click(Vector2(5, 5))
	harness.step(PICK_TICKS)
	runner.assert_true(harness.menu() != null and harness.menu().picked < 0 and harness.playing() != Rr3Assets.MAIN_MENU_PROMPT_SOUND, "other input only cuts the instruction")
	harness.stop()
	harness = _menu(runner, [], false)
	runner.assert_true(harness.playing() != Rr3Assets.MAIN_MENU_PROMPT_SOUND, "voice off skips the instruction")
	harness.stop()

func _test_activities(runner: Node) -> void:
	for ii in Rr3Session.ACTIVITIES.size():
		for by_key in [true, false]:
			var harness = _menu(runner)
			var pick_effect = harness.module.bank_sound(Rr3Assets.MAIN_MENU_BANK, Rr3Assets.MAIN_MENU_PICK_BANK_INDEX)
			if by_key:
				harness.key(Rr3MainMenuRules.PICK_KEYS[ii])
			else:
				harness.click(Vector2(Rr3Assets.MAIN_MENU_ACTIVITY_RECTS[ii].get_center()))
			var cel_sprite = harness.menu().pick_cels[ii]
			var label = "activity %d by %s" % [ii, "key" if by_key else "click"]
			runner.assert_true(cel_sprite.visible and cel_sprite.cel == Rr3Assets.MAIN_MENU_PICKED_CEL + ii and harness.finished_keys.has(pick_effect), label + " shows the picked cel with its effect")
			harness.key(KEY_ESCAPE)
			runner.assert_true(harness.dialog() == null, label + " ignores input while picked")
			harness.step(5)
			runner.assert_true(cel_sprite.cel == Rr3Assets.MAIN_MENU_REST_CEL + ii and harness.base_script() == MAIN_MENU_SCREEN, label + " restores the cel before leaving")
			harness.step(3 + DISSOLVE_TICKS)
			runner.assert_true(harness.base_script() == [SCOOP_SCREEN, CLUE_MOVIES_SCREEN, PEEK_MOVIES_SCREEN, ED_WORDS_MOVIES_SCREEN][ii] and harness.music() != Rr3Assets.MAIN_MENU_MUSIC, label + " enters its activity and stops the song")
			harness.key(KEY_ESCAPE)
			harness.step(SETTLE_TICKS)
			runner.assert_true(harness.menu() != null and harness.playing() == Rr3Assets.MAIN_MENU_PROMPT_SOUND, label + " returns to the menu with the same instruction")
			harness.stop()

func _test_finished_marks(runner: Node) -> void:
	var harness = _menu(runner, [Rr3Session.ACTIVITIES[1], Rr3Session.ACTIVITIES[3]])
	var marks = harness.menu().finished_marks
	runner.assert_true(marks.keys() == [1, 3] and marks[1].cel == Rr3Assets.MAIN_MENU_FINISHED_CEL + 1 and marks[3].position == Vector2(Rr3Assets.MAIN_MENU_FINISHED_POSITIONS[3]), "finished marks match the record")
	harness.key(KEY_2)
	harness.step(PICK_TICKS + DISSOLVE_TICKS)
	runner.assert_true(harness.base_script() == CLUE_MOVIES_SCREEN, "a finished activity can still be played")
	harness.stop()

func _test_press_not_ready(runner: Node) -> void:
	for close_input in CLOSE_INPUTS:
		var harness = _menu(runner, [Rr3Session.ACTIVITIES[0]])
		var menu = harness.menu()
		harness.key(KEY_5)
		harness.step(PICK_TICKS)
		var overlay = harness.overlay()
		runner.assert_true(overlay != null and harness.playing() == Rr3Assets.PRESS_NOT_READY_INTRO_SOUND, "the Press with stories missing opens the overlay")
		if overlay == null:
			harness.stop()
			continue
		var lines = overlay.message().split("\n")
		runner.assert_true(lines.size() >= 4 and lines[-1] == harness.module.ui_text(Rr3Assets.UI_PRESS_NOT_READY_ACTIVITIES[3]) and not overlay.message().contains(harness.module.ui_text(Rr3Assets.UI_PRESS_NOT_READY_ACTIVITIES[0])), "the overlay names the unfinished activities")
		runner.assert_true(Rr3Assets.PRESS_NOT_READY_MESSAGE_RECT.encloses(overlay.message_block.line_rect(0)), "the message stays in its box")
		for ii in [1, 2, 3]:
			harness.host.sound.notify_playback_finished()
			harness.step()
			runner.assert_true(harness.playing() == Rr3Assets.PRESS_NOT_READY_MISSING_SOUNDS[ii], "missing line %d follows" % ii)
		match close_input:
			"enter": harness.key(KEY_ENTER)
			"space": harness.key(KEY_SPACE)
			"escape": harness.key(KEY_ESCAPE)
			"message": harness.click_rect(Rr3Assets.PRESS_NOT_READY_MESSAGE_RECT)
			"button": harness.click_rect(Rr3Assets.PRESS_NOT_READY_BUTTON_RECT)
		harness.step(2)
		runner.assert_true(harness.module.flow.overlays().is_empty() and harness.menu() == menu and menu.picked < 0, close_input + " closes the overlay without a question")
		runner.assert_true(harness.playing() != Rr3Assets.MAIN_MENU_PROMPT_SOUND and harness.music() == Rr3Assets.MAIN_MENU_MUSIC, close_input + " does not replay the instruction and keeps the song")
		harness.stop()
	var harness = _menu(runner)
	harness.key(KEY_5)
	harness.step(PICK_TICKS)
	harness.click_rect(Rr3Assets.MAIN_MENU_SOUND_TOGGLE_RECT)
	runner.assert_true(harness.overlay() != null and not harness.module.session.sound_enabled(), "sound toggles without closing the overlay")
	harness.key(KEY_ENTER)
	harness.step(2)
	runner.assert_true(harness.menu() != null and harness.menu().sound_control.cel == Rr3Assets.MAIN_MENU_SOUND_OFF_CEL, "the menu shows the changed sound setting")
	harness.stop()

func _test_press_ready(runner: Node) -> void:
	var harness = _menu(runner, Rr3Session.ACTIVITIES)
	var animation = harness.menu().press_animation
	runner.assert_true(animation != null and animation.state == TlcActor.ActorState.STOPPED and harness.module.stage.actor_step_milliseconds == Rr3Assets.MAIN_MENU_PRESS_STEP_MILLISECONDS, "all stories finished arm the Press animation")
	harness.finishes_sounds = true
	harness.step(ANIMATION_DELAY_TICKS)
	harness.finished_keys.clear()
	var shown_counts = {}
	for ii in ANIMATION_WINDOW_TICKS:
		harness.step()
		shown_counts[animation.drawn_cels.size()] = true
	var effect = harness.module.bank_sound(Rr3Assets.MAIN_MENU_BANK, 0)
	runner.assert_true(shown_counts.has(0) and shown_counts.has(1) and harness.finished_keys.count(effect) > 1 and harness.finished_keys.count(harness.module.bank_sound(Rr3Assets.MAIN_MENU_BANK, 1)) > 1, "the Press animation blinks with its two effects " + str(harness.finished_keys))
	harness.key(KEY_5)
	harness.step(PICK_TICKS + DISSOLVE_TICKS)
	runner.assert_true(harness.module.flow.base_screen() is Rr3PressMovie, "the Press opens with every story finished")
	runner.assert_true(harness.module.stage.actor_step_milliseconds == TlcSequence.MILLISECONDS_PER_TICK, "leaving restores the actor step")
	harness.stop()

func _test_sound_control(runner: Node) -> void:
	var harness = _menu(runner)
	harness.click_rect(Rr3Assets.MAIN_MENU_SOUND_TOGGLE_RECT)
	runner.assert_true(harness.dialog() == null and not harness.module.session.sound_enabled() and harness.menu().sound_control.cel == Rr3Assets.MAIN_MENU_SOUND_OFF_CEL and harness.host.use_music_player().player.volume_linear == 0.0, "the sound control mutes with no question")
	runner.assert_true(harness.music() == Rr3Assets.MAIN_MENU_MUSIC and harness.host.use_music_player().is_looping(), "the looped song keeps running in silence")
	harness.click_rect(Rr3Assets.MAIN_MENU_SOUND_TOGGLE_RECT)
	runner.assert_true(Rr3Session.load_from(SAVE_DIRECTORY).sound_enabled() and harness.menu().sound_control.cel == Rr3Assets.MAIN_MENU_SOUND_ON_CEL, "the sound control restores and saves")
	harness.stop()

func _test_quit(runner: Node) -> void:
	for route in ["escape", "back", "click"]:
		var harness = _menu(runner)
		match route:
			"escape": harness.key(KEY_ESCAPE)
			"back": runner.assert_true(harness.module.handle_back(), "back is taken by the menu")
			"click": harness.click_rect(Rr3Assets.MAIN_MENU_EXIT_RECT)
		var menu = harness.menu()
		runner.assert_true(harness.dialog() != null and menu.exit_control.cel == Rr3Assets.MAIN_MENU_EXIT_PRESSED_CEL, route + " asks to Save and Exit")
		harness.answer(Rr3QuestionDialog.NO)
		runner.assert_true(harness.dialog() == null and menu.exit_control.cel == Rr3Assets.MAIN_MENU_EXIT_CEL and harness.exit_count == 0, route + " No returns to the menu")
		harness.key(KEY_ESCAPE)
		harness.answer(Rr3QuestionDialog.YES)
		runner.assert_true(harness.exit_count == 1, route + " Yes leaves the game")
		harness.stop()

func _test_options(runner: Node) -> void:
	var harness = _menu(runner)
	var menu = harness.menu()
	harness.click_rect(Rr3Assets.OPTIONS_BUTTON_RECT)
	runner.assert_true(harness.module.flow.top_screen() is Rr3OptionsScreen, "the Options button opens its overlay")
	harness.key(KEY_ESCAPE)
	harness.step(2)
	runner.assert_true(harness.module.flow.overlays().is_empty() and harness.menu() == menu, "closing Options returns to the menu")
	harness.stop()
