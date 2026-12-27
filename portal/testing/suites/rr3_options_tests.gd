extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const PACK_PATH = "res://retail/rr3.tlczip"
const SAVE_DIRECTORY = "user://test_rr3_options/"
const PROFILE_NAME = "Amy"
const ED_WORDS_SCREEN = "res://game/rr3/ed_words/ed_words_screen.gd"
const CLUE_SCREEN = "res://game/rr3/clue_hounds/clue_hounds_screen.gd"
const SCOOP_SCREEN = "res://game/rr3/whats_the_scoop/scoop_screen.gd"
const PEEK_SCREEN = "res://game/rr3/sneak_peek/sneak_peek_screen.gd"
const SETTLE_TICKS = 14
const FROZEN_TICKS = 10
const SEED_ROUNDS = 3
const ALL_INSTRUCTIONS_SEEN = 0xFFFFF

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: Rr3Module

	func top() -> TlcScreen:
		return module.flow.top_screen()

	func base() -> TlcScreen:
		return module.flow.base_screen()

	func overlay_count() -> int:
		return module.flow.overlays().size()

	func key(keycode: Key) -> void:
		module.flow.handle_input(EngineTestSupport.key_press(keycode))
		step(2)

	func press_spot(spot_name: String) -> void:
		click(Vector2(top().hotspots.spot_rect(spot_name).get_center()))
		step(2)

	func answer(button_name: String) -> void:
		press_spot((top() as TlcFormDialog).button_spot(button_name))

	func open_options() -> Rr3OptionsScreen:
		click(Vector2((base() as Rr3Screen).options_button_rect().get_center()))
		step(2)
		return top() as Rr3OptionsScreen

	func command(command_name: String) -> void:
		open_options()
		press_spot(command_name)

	func playing() -> String:
		return host.sound.current_key()

	func _module() -> TlcShellModule:
		return module

func run(runner: Node) -> void:
	_test_rules(runner)
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_commands(runner)
	_test_toggles(runner)
	_test_level_grid(runner)
	_test_level_picker(runner)
	_test_help(runner)
	_test_questions(runner)
	_test_instructions(runner)
	_test_frozen(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "RR3 options log no errors " + str(errors))

func _screen_names() -> Array:
	return [Rr3OptionsRules.SIGN_IN, Rr3OptionsRules.MAIN_MENU] + Rr3Session.ACTIVITIES + [Rr3MainMenuRules.PRINTING_PRESS]

func _test_rules(runner: Node) -> void:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var session = Rr3Session.load_from(SAVE_DIRECTORY)
	session.create_profile(PROFILE_NAME)
	for activity in Rr3Session.ACTIVITIES:
		session.set_round_count(PROFILE_NAME, activity, SEED_ROUNDS)
	var first = Rr3Session.ACTIVITIES[0]
	var second = Rr3Session.ACTIVITIES[1]
	var changed = Rr3OptionsRules.apply_levels(session, PROFILE_NAME, {first: Rr3Session.MAX_LEVEL, second: Rr3Session.MIN_LEVEL})
	runner.assert_true(changed == [first] and session.round_count(PROFILE_NAME, first) == 0 and session.round_count(PROFILE_NAME, second) == SEED_ROUNDS, "only changed levels zero their counters")
	runner.assert_true(Rr3OptionsRules.restart_needed(first, changed) and not Rr3OptionsRules.restart_needed(second, changed), "only the changed current activity restarts")
	var mask = 0
	var due_once = true
	for activity in Rr3Session.ACTIVITIES.size():
		for level in Rr3Assets.ACTIVITY_LEVEL_COUNT:
			var was_due = Rr3DialogRules.level_instruction_due(mask, activity, level)
			mask = Rr3DialogRules.mark_level_instruction(mask, activity, level)
			due_once = due_once and was_due and not Rr3DialogRules.level_instruction_due(mask, activity, level)
	runner.assert_true(due_once, "every level instruction is due once")

func _start(runner: Node, screen_name: String = Rr3OptionsRules.MAIN_MENU, voice: bool = true) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var session = Rr3Session.load_from(SAVE_DIRECTORY)
	session.create_profile(PROFILE_NAME)
	session.set_active_profile(PROFILE_NAME)
	session.set_voice_enabled(voice)
	session.save()
	var harness = Harness.new()
	harness.attach(runner, "rr3", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = Rr3Module.new()
	harness.start_module()
	harness.finishes_sounds = false
	_go(harness, screen_name)
	return harness

func _go(harness: Harness, screen_name: String) -> void:
	if screen_name == Rr3OptionsRules.SIGN_IN:
		harness.module.show_sign_in()
	elif screen_name == Rr3OptionsRules.MAIN_MENU:
		harness.module.show_main_menu()
	elif screen_name == Rr3MainMenuRules.PRINTING_PRESS:
		harness.module.show_press_board()
	else:
		harness.module.restart_activity(screen_name)
	var session = harness.module.session
	var mask = session.level_instruction_mask(PROFILE_NAME)
	session.set_level_instruction_mask(PROFILE_NAME, ALL_INSTRUCTIONS_SEEN)
	harness.step(SETTLE_TICKS)
	if harness.base() is Rr3ClueHoundsScreen or harness.base() is Rr3SneakPeekScreen:
		harness.step(SETTLE_TICKS)
		harness.key(KEY_SPACE)
		harness.step(SETTLE_TICKS)
	session.set_level_instruction_mask(PROFILE_NAME, mask)

func _test_commands(runner: Node) -> void:
	var harness = _start(runner)
	harness.module.show_opening(Rr3Assets.OpeningSegment.LOGO)
	harness.step(SETTLE_TICKS)
	harness.module.open_options()
	runner.assert_true(harness.overlay_count() == 0 and harness.base().hotspots.spot_rect(Rr3Screen.OPTIONS_SPOT) == Rect2i(), "the opening has no options")
	for screen_name in _screen_names():
		_go(harness, screen_name)
		var options = harness.open_options()
		if options == null:
			runner.assert_true(false, screen_name + " opens options")
			continue
		var commands = Rr3OptionsRules.commands_for(screen_name)
		var missing = commands.filter(func(command): return options.label(command) == "" or (not Rr3OptionsScreen.TOGGLES.has(command) and options.hotspots.spot_rect(command) == Rect2i()))
		runner.assert_true(options.commands() == commands and missing.is_empty() and options.panel_rect.position.y >= 0, screen_name + " lists its commands " + str(missing))
		runner.assert_true(not harness.module.handle_back(), screen_name + " leaves back to the overlay")
		harness.key(KEY_ESCAPE)
		runner.assert_true(harness.overlay_count() == 0, screen_name + " closes options with Escape")
		harness.open_options()
		harness.press_spot(Rr3OptionsScreen.DONE_SPOT)
		runner.assert_true(harness.overlay_count() == 0, screen_name + " closes options with Done")
	harness.stop()

func _test_toggles(runner: Node) -> void:
	for screen_name in [Rr3OptionsRules.SIGN_IN, Rr3Session.ACTIVITIES[0]]:
		var harness = _start(runner, screen_name)
		harness.open_options()
		for command in Rr3OptionsScreen.TOGGLES:
			harness.press_spot(command + Rr3OptionsScreen.OFF_SUFFIX)
			var stored = Rr3Session.load_from(SAVE_DIRECTORY)
			var off = not stored.sound_enabled() if command == Rr3OptionsRules.SOUND else not stored.voice_enabled()
			runner.assert_true(off and harness.top() is Rr3OptionsScreen, screen_name + " turns off and saves " + command)
		runner.assert_true((harness.host.use_music_player().player.volume_linear == 0.0), screen_name + " sound off mutes the music")
		for command in Rr3OptionsScreen.TOGGLES:
			harness.press_spot(command + Rr3OptionsScreen.ON_SUFFIX)
		var restored = Rr3Session.load_from(SAVE_DIRECTORY)
		runner.assert_true(restored.sound_enabled() and restored.voice_enabled() and not (harness.host.use_music_player().player.volume_linear == 0.0), screen_name + " turns both back on")
		harness.stop()

func _test_level_grid(runner: Node) -> void:
	for close_input in ["done", "enter", "cancel", "escape"]:
		var harness = _start(runner)
		for activity in Rr3Session.ACTIVITIES:
			harness.module.session.set_round_count(PROFILE_NAME, activity, SEED_ROUNDS)
		harness.command(Rr3OptionsRules.CHALLENGE_LEVELS)
		var dialog = harness.top() as TlcFormDialog
		if dialog == null:
			runner.assert_true(false, "the level grid opens")
			harness.stop()
			continue
		var last = Rr3Session.ACTIVITIES.back()
		harness.press_spot("radio:%s:%d" % [last, Rr3Session.MAX_LEVEL])
		match close_input:
			"done": harness.answer(Rr3LevelDialogs.DONE)
			"enter": harness.key(KEY_ENTER)
			"cancel": harness.answer(Rr3LevelDialogs.CANCEL)
			"escape": harness.key(KEY_ESCAPE)
		var applied = close_input == "done" or close_input == "enter"
		var session = Rr3Session.load_from(SAVE_DIRECTORY)
		var expected_level = Rr3Session.MAX_LEVEL if applied else Rr3Session.MIN_LEVEL
		runner.assert_true(harness.overlay_count() == 0 and session.level(PROFILE_NAME, last) == expected_level and session.level(PROFILE_NAME, Rr3Session.ACTIVITIES[0]) == Rr3Session.MIN_LEVEL, close_input + " handles the level grid")
		var live = harness.module.session
		runner.assert_true(live.round_count(PROFILE_NAME, last) == (0 if applied else SEED_ROUNDS) and live.round_count(PROFILE_NAME, Rr3Session.ACTIVITIES[0]) == SEED_ROUNDS, close_input + " zeroes only changed counters")
		harness.stop()

func _test_level_picker(runner: Node) -> void:
	for activity in Rr3Session.ACTIVITIES:
		var harness = _start(runner, activity)
		var before = harness.base()
		for close_input in ["escape", "cancel", "done"]:
			harness.command(Rr3OptionsRules.CHALLENGE_LEVEL)
			if close_input != "done":
				harness.press_spot("radio:%s:%d" % [Rr3LevelDialogs.LEVEL_GROUP, Rr3Session.MAX_LEVEL])
			match close_input:
				"escape": harness.key(KEY_ESCAPE)
				"cancel": harness.answer(Rr3LevelDialogs.CANCEL)
				"done": harness.answer(Rr3LevelDialogs.DONE)
			harness.step(SETTLE_TICKS)
			runner.assert_true(harness.base() == before and harness.module.level(activity) == Rr3Session.MIN_LEVEL and harness.overlay_count() == 0, "%s %s resumes unchanged" % [activity, close_input])
		harness.command(Rr3OptionsRules.CHALLENGE_LEVEL)
		harness.press_spot("radio:%s:%d" % [Rr3LevelDialogs.LEVEL_GROUP, Rr3Session.MAX_LEVEL])
		harness.key(KEY_ENTER)
		harness.step(SETTLE_TICKS)
		runner.assert_true(Rr3Session.load_from(SAVE_DIRECTORY).level(PROFILE_NAME, activity) == Rr3Session.MAX_LEVEL, activity + " saves its maximum level")
		runner.assert_true(harness.base() != before and harness.base_script() in [SCOOP_SCREEN, CLUE_SCREEN, PEEK_SCREEN, ED_WORDS_SCREEN] and harness.base().options_screen_name() == activity, activity + " restarts after a level change")
		harness.stop()

func _test_help(runner: Node) -> void:
	var harness = _start(runner)
	for screen_name in _screen_names():
		_go(harness, screen_name)
		var topics = Rr3OptionsRules.topics_for(screen_name)
		var overflowing: Array = []
		var paging_problems: Array = []
		for ii in topics.size():
			harness.command(Rr3OptionsRules.HELP)
			harness.press_spot(Rr3HelpTopicsScreen.TOPIC_PREFIX + str(ii))
			var help = harness.top() as Rr3HelpScreen
			if help == null or help.topic != topics[ii]:
				paging_problems.append(topics[ii])
				continue
			for page in help.page_count():
				var has_previous = help.hotspots.spot_rect(Rr3HelpScreen.PREVIOUS_SPOT) != Rect2i()
				var has_next = help.hotspots.spot_rect(Rr3HelpScreen.NEXT_SPOT) != Rect2i()
				if help.page_index != page or has_previous != (page > 0) or has_next != (page < help.page_count() - 1):
					paging_problems.append(topics[ii])
				if help.page_block.text_size().y > help.text_rect.size.y or help.title_block.line_count() > 1:
					overflowing.append([topics[ii], page])
				harness.key(KEY_ENTER)
			if help.page_count() > 1:
				harness.press_spot(Rr3HelpScreen.PREVIOUS_SPOT)
				if help.page_index != help.page_count() - 2:
					paging_problems.append(topics[ii])
			if ii % 2 == 0:
				harness.key(KEY_ESCAPE)
			else:
				harness.press_spot(Rr3HelpScreen.DONE_SPOT)
			if harness.overlay_count() != 0:
				paging_problems.append(topics[ii])
		runner.assert_true(not topics.is_empty() and paging_problems.is_empty(), screen_name + " pages every topic " + str(paging_problems))
		runner.assert_true(overflowing.is_empty(), screen_name + " help fits its window " + str(overflowing))
		harness.command(Rr3OptionsRules.HELP)
		harness.key(KEY_ESCAPE)
		runner.assert_true(harness.overlay_count() == 0, screen_name + " closes the topic list")
	harness.stop()

func _test_questions(runner: Node) -> void:
	var targets = {
		Rr3OptionsRules.RETURN_TO_MENU: "res://game/rr3/screen/rr3_main_menu_screen.gd",
		Rr3OptionsRules.NEW_PLAYER: "res://game/rr3/screen/rr3_sign_in_screen.gd",
		Rr3OptionsRules.SAVE_EXIT: "",
	}
	for screen_name in _screen_names():
		for command in Rr3OptionsRules.commands_for(screen_name).filter(func(command): return targets.has(command)):
			var harness = _start(runner, screen_name)
			var before = harness.base()
			var label = screen_name + " " + command
			for close_input in ["no", "cancel", "escape"]:
				harness.command(command)
				var dialog = harness.top() as TlcFormDialog
				if dialog == null:
					runner.assert_true(false, label + " asks")
					continue
				runner.assert_true(dialog.default_button == Rr3QuestionDialog.YES and dialog.cancel_button == Rr3QuestionDialog.CANCEL, label + " has its buttons")
				match close_input:
					"no": harness.answer(Rr3QuestionDialog.NO)
					"cancel": harness.answer(Rr3QuestionDialog.CANCEL)
					"escape": harness.key(KEY_ESCAPE)
				harness.step(SETTLE_TICKS)
				runner.assert_true(harness.base() == before and harness.overlay_count() == 0 and harness.exit_count == 0, label + " stays on " + close_input)
			harness.command(command)
			harness.key(KEY_ENTER)
			harness.step(SETTLE_TICKS)
			if command == Rr3OptionsRules.SAVE_EXIT:
				runner.assert_true(harness.exit_count == 1, label + " leaves the game")
			else:
				runner.assert_true(harness.base_script() == targets[command] and harness.overlay_count() == 0, label + " changes screen")
			harness.stop()

func _test_instructions(runner: Node) -> void:
	for voice in [true, false]:
		var harness = _start(runner, Rr3Session.ACTIVITIES[0], voice)
		for ii in Rr3Session.ACTIVITIES.size():
			var activity = Rr3Session.ACTIVITIES[ii]
			for level in (Rr3Assets.ACTIVITY_LEVEL_COUNT if voice else 1):
				harness.module.session.set_level(PROFILE_NAME, activity, level)
				var label = "%s level %d voice %s" % [activity, level, voice]
				var shown = harness.module.show_level_instruction(activity)
				var dialog = harness.top() as Rr3InstructionDialog
				if not shown or dialog == null:
					runner.assert_true(false, label + " shows its instruction")
					continue
				harness.step()
				var expected = Rr3Assets.level_instruction_sounds(ii, level)[0] if voice else ""
				runner.assert_true(harness.playing() == expected and dialog.message_block.text_size().y > 0 and dialog.panel_rect.position.y >= 0, label + " speaks only with voice on")
				match level % 3:
					0: harness.answer(Rr3InstructionDialog.GO_ON)
					1: harness.key(KEY_ENTER)
					2: harness.key(KEY_ESCAPE)
				runner.assert_true(harness.overlay_count() == 0 and harness.playing() == "", label + " closes and stops its voice")
				runner.assert_true(not harness.module.show_level_instruction(activity), label + " shows once")
		for kind in Rr3DialogRules.SecondInstruction.values():
			var shown = harness.module.show_second_instruction(kind)
			harness.step()
			var expected = Rr3Assets.SECOND_INSTRUCTION_SOUNDS[kind] if voice else ""
			runner.assert_true(shown and harness.playing() == expected, "second instruction %d shows" % kind)
			harness.key(KEY_ENTER)
			runner.assert_true(not harness.module.show_second_instruction(kind), "second instruction %d shows once" % kind)
		var stored = Rr3Session.load_from(SAVE_DIRECTORY)
		runner.assert_true(stored.level_instruction_mask(PROFILE_NAME) == (0xFFFF if voice else 0x1111) and stored.second_instruction_mask(PROFILE_NAME) == 0xE, "seen instructions are saved")
		harness.stop()

func _test_frozen(runner: Node) -> void:
	var harness = _start(runner)
	for activity in Rr3Session.ACTIVITIES:
		harness.module.session.set_finished(PROFILE_NAME, activity, true)
	_go(harness, Rr3OptionsRules.MAIN_MENU)
	var menu = harness.base() as Rr3MainMenuScreen
	harness.open_options()
	var waiting = menu._animation_ticks
	harness.step(FROZEN_TICKS)
	harness.click(Vector2(Rr3Assets.MAIN_MENU_ACTIVITY_RECTS[0].get_center()))
	runner.assert_true(waiting > 0 and menu._animation_ticks == waiting and menu.picked < 0, "the screen below is frozen and takes no input")
	harness.key(KEY_ESCAPE)
	harness.step(FROZEN_TICKS)
	runner.assert_true(harness.base() == menu and menu._animation_ticks < waiting, "the screen below resumes")
	harness.stop()
