extends "res://testing/suites/rr2_match_test_support.gd"

const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const SequenceTests = preload("res://testing/suites/rr2_match_sequence_tests.gd")
const MAIN_MENU_SCREEN = "res://game/rr2/screen/rr2_main_menu_screen.gd"
const INTRO_SCREEN = "res://game/rr2/match/match_intro_screen.gd"
const PLAY_SCREEN = "res://game/rr2/match/match_screen.gd"
const PANEL_SCRIPT = "res://game/rr2/overlay/rr2_control_panel.gd"

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_keys(runner)
	_test_intro(runner)
	_test_layout(runner)
	_test_pick_and_show(runner)
	_test_miss(runner)
	_test_pair(runner)
	_test_third_pick(runner)
	_test_inputs(runner)
	_test_cleared(runner)
	_test_last_pair_pick(runner)
	_test_rewards_and_level_up(runner)
	_test_saved_progress(runner)
	_test_completed_level_click(runner)
	_test_panel(runner)
	_test_muted(runner)
	SequenceTests.new().run_cases(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "Match logs no errors " + str(errors))
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_keys(runner: Node) -> void:
	var pack = TlcPack.open_path(PACK_PATH)
	var words = Rr2Words.from_pack(pack)
	var sounds = pack.keys(TlcPack.KIND_SOUNDS)
	var wanted: Array = [Rr2Assets.MATCH_INTRO_SOUND, Rr2Assets.MATCH_MISS_EFFECT, Rr2Assets.MATCH_AFTER_DEMO_SPEECH, Rr2Assets.MATCH_SNAILS_EFFECT, Rr2Assets.MATCH_CRAWL_EFFECT, Rr2Assets.MATCH_CRAWL_LOOP_EFFECT]
	for list in [Rr2Assets.MATCH_PICK_EFFECTS, Rr2Assets.MATCH_PAIR_EFFECTS, Rr2Assets.MATCH_SIGN_SPEECH, Rr2Assets.MATCH_AFTER_DEMO_PRAISE_SPEECH, Rr2Assets.MATCH_PRAISE_SPEECH, Rr2Assets.MATCH_TEN_SNAILS_SPEECH, Rr2Assets.MATCH_GEM_EFFECTS]:
		wanted.append_array(list)
	for list in Rr2Assets.MATCH_LEVEL_FINISHED_SPEECH:
		wanted.append_array(list)
	var scripted: Array = []
	for list in Rr2Assets.MATCH_RABBIT_HELP_SCRIPTS + Rr2Assets.MATCH_PANEL_HELP_SCRIPTS:
		scripted.append_array(list)
	for step in Rr2Assets.MATCH_DEMO_STEPS:
		scripted.append_array(step.lines)
	wanted.append_array(scripted.filter(func(sound_id): return sound_id > 0).map(func(sound_id): return Rr2Assets.match_speech(sound_id)))
	for level in Rr2Assets.ACTIVITY_LEVEL_COUNT:
		for step_index in words.match_step_count(level):
			for start in words.match_window_starts(level, step_index):
				for word_index in range(start, start + words.match_stride(level)):
					if not words.match_word(word_index).is_empty():
						wanted.append(Rr2Assets.match_speech(words.match_sound_id(level, word_index)))
	var missing = wanted.filter(func(key): return not sounds.has(key))
	runner.assert_true(missing.is_empty(), "every Match sound key resolves in the pack " + str(missing.slice(0, 8)))
	pack.close()

func _test_intro(runner: Node) -> void:
	_prepare(0)
	var harness = _launch(runner)
	var screen = harness.module.flow.base_screen()
	var stage = harness.module.stage
	var shown = harness.base_script() == INTRO_SCREEN and stage.background_key == Rr2Assets.MATCH_INTRO_BACKGROUND and stage.palette_key == Rr2Assets.MATCH_INTRO_PALETTE
	runner.assert_true(shown and _placed(screen.rabbit, Rr2Assets.MATCH_INTRO_RABBIT, Vector2i(350, 204), 10), "the intro shows its background and rabbit")
	runner.assert_true(_playing(harness, Rr2Assets.MATCH_INTRO_SOUND) and stage.actor_step_milliseconds == 125, "the intro requests its sound and steps at 125 ms")
	harness.finishes_sounds = false
	harness.step(100)
	runner.assert_true(harness.base_script() == INTRO_SCREEN, "the intro waits for its sound")
	harness.finishes_sounds = true
	runner.assert_true(_wait(harness, func(): return harness.base_script() == PLAY_SCREEN) and stage.actor_step_milliseconds == 100, "a held rabbit with no sound opens the play screen at 100 ms")
	harness.stop()
	for route in ["click", "enter", "escape"]:
		_prepare(0)
		harness = _launch(runner)
		if route == "click":
			harness.click(Vector2(5, 5))
		else:
			harness.press(KEY_ENTER if route == "enter" else KEY_ESCAPE)
		harness.host.clock.step_ticks(1)
		var wanted = MAIN_MENU_SCREEN if route == "escape" else PLAY_SCREEN
		runner.assert_true(harness.base_script() == wanted, "%s leaves the intro for the right screen" % route)
		harness.stop()

func _test_layout(runner: Node) -> void:
	for level in Rr2Assets.ACTIVITY_LEVEL_COUNT:
		var harness = _start(runner, level)
		var screen = harness.screen()
		var board = screen.board
		var stage = harness.module.stage
		runner.assert_true(stage.background_key == Rr2Assets.MATCH_PLAY_BACKGROUND and stage.palette_key == Rr2Assets.MATCH_PLAY_PALETTE, "level %d shows the play background" % level)
		var grid = true
		for ii in Rr2MatchRules.CARD_COUNT:
			var row_sheet = 6100 + 4 * screen.rules.cards[ii].sheet_row + level
			var expected = Vector2i(32 + 125 * (ii % 4) + (11 if level == 0 else 0), 76 + 74 * (ii / 4))
			grid = grid and _placed(screen.moles.actors[ii], "MATCH:" + str(row_sheet), expected, ii / 4 + 1) and screen.moles.actors[ii].track_index == 0 and not screen.moles.labels[ii].visible
		runner.assert_true(grid, "level %d places 12 closed moles with the level's sheets" % level)
		var fixtures = board.kind_sign.track_index == level and board.level_digit.text == str(level + 1) and _placed(board.cursor, Rr2Assets.MATCH_CURSOR, Vector2i(2, 92), 2)
		fixtures = fixtures and _placed(board.kind_sign, Rr2Assets.MATCH_SIGN, Vector2i(338, 24), 0) and _placed(board.mouse, Rr2Assets.MATCH_MOUSE, Vector2i(15, 310), 5) and _placed(screen.rabbit.idler, Rr2Assets.MATCH_RABBIT_IDLE, Vector2i(110, 16), 0)
		runner.assert_true(fixtures and _shown(board.snails) == 0 and not board.wheelbarrow.is_active(), "level %d shows the sign, digit, cursor, mouse, and rabbit" % level)
		harness.stop()

func _test_pick_and_show(runner: Node) -> void:
	for level in Rr2Assets.ACTIVITY_LEVEL_COUNT:
		var harness = _start(runner, level)
		var screen = harness.screen()
		var mole = screen.moles.actors[5]
		var label = screen.moles.labels[5]
		harness.finishes_sounds = false
		_click_card(harness, 5)
		var picked = screen.rules.cursor == 5 and screen.board.cursor.base_position == Vector2i(127, 166) and screen.board.cursor.layer == 3
		runner.assert_true(picked and _playing(harness, Rr2Assets.MATCH_PICK_EFFECTS[level]) and mole.track_index == 1, "level %d click moves the cursor, plays the pick effect, and raises the mole" % level)
		var word_key = "MATCHSND:" + str(screen.rules.cards[5].sound_id)
		runner.assert_true(_wait(harness, func(): return label.visible), "level %d shows the word of a risen mole" % level)
		var drawn = mole.drawn_cels[0]
		var point = drawn.position + (Vector2i(76, 14) if level == 0 else Vector2i(mole.sheet.cel_size(drawn.cel).x / 2, 22))
		var lettered = label.text == screen.rules.cards[5].word and label.anchor_point == point and label.ink == (3 if level == 3 else 1)
		runner.assert_true(lettered and Rr2Assets.MATCH_MOLE_SHOWING.has(mole.track_index), "level %d places the word with the level's offset and ink" % level)
		runner.assert_true(_playing(harness, word_key) and screen.rabbit.talker.is_active() and screen.rabbit.talker.track_index == 1, "level %d speaks the word while the rabbit talks" % level)
		harness.host.sound.notify_playback_finished()
		harness.step(60)
		runner.assert_true(not harness.host.sound.is_playing() and screen.rules.first_card == 5 and label.visible and screen.rabbit.idler.is_active(), "level %d keeps one card showing without repeating the word" % level)
		harness.stop()

func _test_miss(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	var chosen = _miss_cards(harness)
	_click_card(harness, chosen[0])
	_click_card(harness, chosen[1])
	harness.finishes_sounds = false
	var resolved = _wait(harness, func(): return screen.rules.second_card < 0)
	runner.assert_true(resolved and screen.moles.showing_counts[chosen[1]] == 4, "a miss resolves after the second card's 4th showing")
	var released = chosen.all(func(card_index): return not screen.rules.cards[card_index].claimed and screen.moles.actors[card_index].track_index == 7 and not screen.moles.labels[card_index].visible)
	runner.assert_true(released and _playing(harness, Rr2Assets.MATCH_MISS_EFFECT), "a miss sinks both moles, plays the miss effect, and releases them")
	_click_card(harness, chosen[0])
	runner.assert_true(screen.rules.first_card == chosen[0], "a released card can be picked again at once")
	harness.stop()

func _test_pair(runner: Node) -> void:
	for level in Rr2Assets.ACTIVITY_LEVEL_COUNT:
		var harness = _start(runner, level)
		var screen = harness.screen()
		var chosen = _cards_of(harness, 0)
		_click_card(harness, chosen[0])
		_click_card(harness, chosen[1])
		harness.finishes_sounds = false
		var resolved = _wait(harness, func(): return screen.rules.second_card < 0)
		var found = chosen.all(func(card_index): return screen.rules.cards[card_index].claimed and screen.moles.actors[card_index].track_index == 8)
		runner.assert_true(resolved and found and _shown(screen.moles.sparkles) == 2 and _playing(harness, Rr2Assets.MATCH_PAIR_EFFECTS[level]), "level %d pair empties both mounds with sparkles and its effect" % level)
		var card_index = chosen[0]
		var shift = Vector2i(4, 0) if screen.rules.cards[card_index].sheet_row == 0 else Vector2i.ZERO
		var expected = Vector2i(66 + 125 * (card_index % 4), 54 + 74 * (card_index / 4)) + Rr2Assets.MATCH_LEVEL_OFFSETS[level] + shift
		runner.assert_true(screen.moles.sparkles[0].base_position == expected, "level %d places the sparkle on its card" % level)
		_click_card(harness, card_index)
		runner.assert_true(screen.rules.first_card < 0, "level %d ignores a found card" % level)
		harness.stop()

func _test_third_pick(runner: Node) -> void:
	var harness = _start(runner, 1)
	var screen = harness.screen()
	var chosen = _miss_cards(harness)
	var third = _cards_of(harness, 2)[0]
	_click_card(harness, chosen[0])
	_click_card(harness, chosen[1])
	_click_card(harness, third)
	var sunk = chosen.all(func(card_index): return screen.moles.actors[card_index].track_index == 7)
	runner.assert_true(sunk and screen.rules.first_card == third and screen.rules.second_card < 0 and screen.moles.actors[third].track_index == 1, "a third pick resolves the two cards up first")
	harness.stop()

func _test_inputs(runner: Node) -> void:
	var harness = _start(runner, 2)
	var screen = harness.screen()
	harness.press(KEY_LEFT)
	harness.press(KEY_UP)
	var stayed = screen.rules.cursor == 0
	for keycode in [KEY_RIGHT, KEY_RIGHT, KEY_RIGHT, KEY_RIGHT, KEY_DOWN, KEY_DOWN, KEY_DOWN]:
		harness.press(keycode)
	runner.assert_true(stayed and screen.rules.cursor == 11 and screen.board.cursor.base_position == Vector2i(377, 240), "arrows move the cursor without wrapping")
	for keycode in [KEY_SPACE, KEY_F1, KEY_1]:
		harness.press(keycode)
	runner.assert_true(screen.rules.first_card < 0 and harness.base_script() == PLAY_SCREEN, "Space, F1, and digits do nothing")
	harness.press(KEY_ENTER)
	runner.assert_true(screen.rules.first_card == 11 and _playing(harness, Rr2Assets.MATCH_PICK_EFFECTS[2]), "Enter picks the card under the cursor")
	harness.click(Vector2(Rr2Assets.MATCH_SIGN_HOTSPOT.get_center()))
	runner.assert_true(_playing(harness, Rr2Assets.MATCH_SIGN_SPEECH[2]), "a sign click speaks the kind line")
	harness.press(KEY_ESCAPE)
	harness.step()
	runner.assert_true(harness.base_script() == MAIN_MENU_SCREEN and harness.exit_count == 0, "Escape in play returns to the main menu")
	harness.stop()

func _test_cleared(runner: Node) -> void:
	for route in ["finish", "click", "enter", "escape"]:
		var harness = _start(runner, 0)
		var screen = harness.screen()
		var dealt = screen.rules.cards.duplicate()
		harness.finishes_sounds = false
		_find_pairs(harness, Rr2MatchRules.PAIR_COUNT)
		var pending = screen.phase == Rr2MatchScreen.Phase.PLAY and screen.rules.all_claimed() and screen.rules.correct_count == 0
		harness.step_until(func(): return screen.phase == Rr2MatchScreen.Phase.CLEARED, STEP_LIMIT)
		var counted = pending and screen.rules.correct_count == 1 and screen.rules.item_count == 2
		runner.assert_true(counted and screen.celebration.heads.size() == 2, "%s: a cleared board adds 1 correct and 2 snails and raises the heads" % route)
		harness.step(5)
		runner.assert_true(screen.phase == Rr2MatchScreen.Phase.CLEARED, "%s: the board waits for the celebration" % route)
		match route:
			"finish":
				harness.finishes_sounds = true
				_wait(harness, func(): return screen.phase == Rr2MatchScreen.Phase.PLAY)
			"click":
				harness.click(Vector2(250, 200))
			"enter":
				harness.press(KEY_ENTER)
			"escape":
				harness.press(KEY_ESCAPE)
				harness.step()
				runner.assert_true(harness.base_script() == MAIN_MENU_SCREEN, "Escape leaves a cleared board")
				harness.stop()
				continue
		var redealt = screen.phase == Rr2MatchScreen.Phase.PLAY and screen.rules.cards[0] != dealt[0] and screen.rules.cards.all(func(card): return not card.claimed)
		runner.assert_true(redealt and screen.moles.actors.all(func(actor): return actor.track_index == 0), "%s deals the next board" % route)
		harness.stop()

func _test_last_pair_pick(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	_find_pairs(harness, Rr2MatchRules.PAIR_COUNT)
	_click_card(harness, 0)
	runner.assert_true(screen.phase == Rr2MatchScreen.Phase.CLEARED and screen.rules.correct_count == 1, "picking with the last pair up resolves it and clears the board")
	harness.stop()
	harness = _start(runner, 0)
	_find_pairs(harness, Rr2MatchRules.PAIR_COUNT)
	harness.press(KEY_ESCAPE)
	harness.step()
	var session = harness.module.session
	runner.assert_true(session.correct_count(PROFILE_NAME, ACTIVITY, 0) == 0 and session.item_count(PROFILE_NAME, ACTIVITY, 0) == 0, "leaving with an unresolved last pair gives no reward")
	harness.stop()

func _test_rewards_and_level_up(runner: Node) -> void:
	var harness = _start(runner, 0, 8, 0)
	var screen = harness.screen()
	harness.finishes_sounds = false
	_clear_board(harness)
	runner.assert_true(screen.rules.gem_count == 1 and screen.rules.item_count == 10, "10 snails add a wheelbarrow helping")
	harness.press(KEY_ENTER)
	runner.assert_true(screen.rules.item_count == 0 and screen.rules.gem_count == 1 and _shown(screen.board.snails) == 0, "the next board starts the snails again")
	harness.stop()
	for level in [1, 3]:
		harness = _start(runner, level, 8, 2)
		screen = harness.screen()
		harness.finishes_sounds = false
		_clear_board(harness)
		var full = screen.rules.gem_count == 3 and screen.rules.level == level
		harness.press(KEY_ENTER)
		var next_level = mini(level + 1, 3)
		var session = harness.module.session
		var moved = screen.rules.level == next_level and harness.module.level(ACTIVITY) == next_level and screen.rules.gem_count == 0 and screen.rules.item_count == 0
		moved = moved and screen.board.kind_sign.track_index == next_level and screen.board.level_digit.text == str(next_level + 1) and not screen.board.wheelbarrow.is_active()
		runner.assert_true(full and moved, "3 helpings on level %d lead to level %d" % [level, next_level])
		var finished = session.activity_flags(PROFILE_NAME, ACTIVITY, level) & Rr2MatchScreen.LEVEL_COMPLETE_FLAG != 0
		runner.assert_true(finished and session.gem_count(PROFILE_NAME, ACTIVITY, level) == 0 and session.correct_count(PROFILE_NAME, ACTIVITY, level) == 1, "level %d is saved as finished with its score" % level)
		harness.stop()

func _test_saved_progress(runner: Node) -> void:
	var harness = _start(runner, 2, 4, 2)
	harness.finishes_sounds = false
	_clear_board(harness)
	harness.press(KEY_ESCAPE)
	harness.step()
	harness.module.show_activity(ACTIVITY)
	harness.host.clock.step_ticks(1)
	harness.press(KEY_ENTER)
	harness.host.clock.step_ticks(1)
	var screen = harness.screen()
	var restored = screen.rules.correct_count == 1 and screen.rules.item_count == 6 and screen.rules.gem_count == 2
	runner.assert_true(restored and _shown(screen.board.snails) == 3 and screen.board.wheelbarrow.track_index == 3, "counters are saved and restored on re-entry")
	harness.stop()

func _test_completed_level_click(runner: Node) -> void:
	_prepare(0)
	var session = Rr2Session.load_from(SAVE_DIRECTORY)
	session.set_score(PROFILE_NAME, ACTIVITY, 0, 15, 4)
	session.set_activity_flags(PROFILE_NAME, ACTIVITY, 0, Rr2MatchScreen.LEVEL_COMPLETE_FLAG)
	session.save()
	var harness = _launch(runner)
	harness.press(KEY_ENTER)
	harness.host.clock.step_ticks(1)
	var screen = harness.screen()
	harness.press(KEY_ENTER)
	var kept = screen.rules.correct_count == 15
	_click_card(harness, 1)
	var cleared = screen.rules.correct_count == 0 and screen.rules.try_count == 0 and harness.module.session.correct_count(PROFILE_NAME, ACTIVITY, 0) == 0
	runner.assert_true(kept and cleared and harness.module.session.activity_flags(PROFILE_NAME, ACTIVITY, 0) & Rr2MatchScreen.LEVEL_COMPLETE_FLAG == 0, "a mole click after a completed level zeroes the score, keys do not")
	harness.stop()

func _test_panel(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	harness.click(Vector2(Rr2Assets.MATCH_MOUSE_HOTSPOT.get_center()))
	var opening = screen.rabbit.idler.track_index == 7 and screen.board.mouse.track_index == 1
	var opened = _wait(harness, func(): return harness.top_script() == PANEL_SCRIPT)
	runner.assert_true(opening and opened and harness.module.flow.top_screen().context == ACTIVITY, "the mouse opens the panel with context match")
	harness.module.session.set_level(PROFILE_NAME, ACTIVITY, 3)
	harness.module.restart_level_on_base_screen()
	var rebuilt = screen.rules.level == 3 and screen.board.kind_sign.track_index == 3 and screen.board.level_digit.text == "4" and screen.moles.actors[0].sheet.key in [Rr2Assets.MATCH_MOLES[0][3], Rr2Assets.MATCH_MOLES[1][3]] and screen.moles.labels[0].ink == 3
	runner.assert_true(rebuilt and screen.phase == Rr2MatchScreen.Phase.DEMO, "a level change rebuilds for the new level and replays the demo")
	harness.module.close_overlay()
	runner.assert_true(_wait(harness, func(): return harness.module.flow.overlays().is_empty() and screen.phase == Rr2MatchScreen.Phase.PLAY) and screen.board.mouse.track_index == 0, "closing the panel resumes the screen")
	harness.click(Vector2(Rr2Assets.MATCH_MOUSE_HOTSPOT.get_center()))
	_wait(harness, func(): return harness.top_script() == PANEL_SCRIPT)
	harness.module.close_overlay()
	runner.assert_true(_wait(harness, func(): return screen.phase == Rr2MatchScreen.Phase.PLAY) and screen.board.mouse.track_index == 0, "closing without a change restores the mouse")
	harness.stop()

func _test_muted(runner: Node) -> void:
	var harness = _start(runner, 0, 0, 0, false, true)
	var screen = harness.screen()
	_clear_board(harness)
	var advanced = _wait(harness, func(): return screen.phase == Rr2MatchScreen.Phase.PLAY)
	runner.assert_true(advanced and screen.rules.item_count == 2 and screen.rules.cards.all(func(card): return not card.claimed), "with speech off the cleared board still advances")
	harness.stop()
	harness = _start(runner, 0, 0, 0, true, false)
	screen = harness.screen()
	_clear_board(harness)
	advanced = _wait(harness, func(): return screen.phase == Rr2MatchScreen.Phase.PLAY)
	runner.assert_true(advanced and screen.rules.item_count == 2, "with sound off the cleared board still advances")
	harness.stop()
