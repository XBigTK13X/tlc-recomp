extends "res://testing/suites/rr2_vowel_pond_test_support.gd"

const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const MAIN_MENU_SCREEN = "res://game/rr2/screen/rr2_main_menu_screen.gd"
const PANEL_SCRIPT = "res://game/rr2/overlay/rr2_control_panel.gd"

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_keys(runner)
	_test_layout(runner)
	_test_stored_rewards(runner)
	_test_announcement(runner)
	_test_sign_word(runner)
	_test_fish_word(runner)
	_test_fish_timing(runner)
	_test_inputs(runner)
	_test_pair_inputs(runner)
	_test_correct_catch(runner)
	_test_wrong_catch(runner)
	_test_lock(runner)
	_test_round_reward(runner)
	_test_gem(runner)
	_test_level_up(runner)
	_test_callback_and_label(runner)
	_test_mouse_and_level_change(runner)
	_test_leaving(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "Vowel Pond logs no errors " + str(errors))

func _test_keys(runner: Node) -> void:
	var pack = TlcPack.open_path(PACK_PATH)
	var words = Rr2Words.from_pack(pack)
	var sounds = pack.keys(TlcPack.KIND_SOUNDS)
	var wanted: Array = [Rr2Assets.VOWEL_POND_TITLE_SOUND, Rr2Assets.VOWEL_POND_CONVERT_SOUND, Rr2Assets.VOWEL_POND_GEM_SOUND, Rr2Assets.VOWEL_POND_SHORT_SPEECH, Rr2Assets.VOWEL_POND_LONG_SPEECH, Rr2Assets.VOWEL_POND_PHRASE_SPEECH, Rr2Assets.VOWEL_POND_FULL_SHORE_SPEECH, Rr2Assets.VOWEL_POND_NEXT_GEM_SPEECH, Rr2Assets.VOWEL_POND_FISH_CLICK_SPEECH, Rr2Assets.VOWEL_POND_PAIR_PRAISE_SPEECH]
	for list in [Rr2Assets.VOWEL_POND_SWIM_OFF_SOUNDS, Rr2Assets.VOWEL_POND_VOWEL_NAME_SPEECH, Rr2Assets.VOWEL_POND_SHORT_VOWEL_SPEECH, Rr2Assets.VOWEL_POND_SHORT_HELP_SPEECH, Rr2Assets.VOWEL_POND_LONG_HELP_SPEECH, Rr2Assets.VOWEL_POND_PAIR_HELP_SPEECH, Rr2Assets.VOWEL_POND_FIRST_PRAISE_SPEECH, Rr2Assets.VOWEL_POND_FIRST_PAIR_PRAISE_SPEECH, Rr2Assets.VOWEL_POND_PRAISE_SPEECH]:
		wanted.append_array(list)
	for table in [Rr2Assets.VOWEL_POND_LEVEL_FINISHED_SPEECH, Rr2Assets.VOWEL_POND_LESSON_SPEECH, Rr2Assets.VOWEL_POND_REPEAT_HELP_SPEECH]:
		for list in table:
			wanted.append_array(list)
	for level in Rr2Assets.ACTIVITY_LEVEL_COUNT:
		for group_index in words.vowel_group_count(level):
			wanted.append_array(words.vowel_words(level, group_index).map(func(record): return Rr2Assets.vowel_pond_sound(record.sound_id)))
	wanted.append_array(words.vowel_demo_words().map(func(record): return Rr2Assets.vowel_pond_sound(record.sound_id)))
	var missing = wanted.filter(func(key): return not sounds.has(key))
	runner.assert_true(missing.is_empty(), "every Vowel Pond sound key resolves in the pack " + str(missing.slice(0, 8)))
	pack.close()

func _test_layout(runner: Node) -> void:
	for level in Rr2Assets.ACTIVITY_LEVEL_COUNT:
		var harness = _start(runner, level)
		var screen = harness.screen()
		var board = screen.board
		var stage = harness.module.stage
		var scene = stage.background_key == (Rr2Assets.VOWEL_POND_PLAY_BACKGROUNDS[3] if level == 3 else Rr2Assets.VOWEL_POND_PLAY_BACKGROUNDS[0]) and stage.palette_key == "VP:" + str(9100 + level) and board.level_digit.text == str(level + 1)
		runner.assert_true(scene, "level %d shows its background, palette, and digit" % level)
		var placed = _placed(board.mouse, Rr2Assets.VOWEL_POND_MOUSE, Vector2i(15, 310), 1) and _placed(board.net, Rr2Assets.VOWEL_POND_NET, Vector2i(194, 113), 7)
		placed = placed and _placed(board.faces[0], Rr2Assets.VOWEL_POND_FACE_BLINK, Vector2i(210, 75), 1) and _placed(board.faces[1], Rr2Assets.VOWEL_POND_FACE_TALK, Vector2i(210, 75), 0) and _placed(board.faces[2], Rr2Assets.VOWEL_POND_FACE_HAPPY, Vector2i(210, 75), 1) and _placed(board.faces[3], Rr2Assets.VOWEL_POND_FACE_SAD, Vector2i(210, 75), 1)
		placed = placed and _placed(board.ears, Rr2Assets.VOWEL_POND_EARS, Vector2i(215, 37), 1) and _placed(screen.raccoon.actor, Rr2Assets.VOWEL_POND_RACCOON, Vector2i(446, 0), 0)
		placed = placed and _placed(board.list_boards[0], Rr2Assets.VOWEL_POND_LIST_BOARDS[0], Vector2i(147, 91), 0) and _placed(board.labels[0], Rr2Assets.VOWEL_POND_LABELS[0], Vector2i(145, 141), 1)
		placed = placed and _placed(board.shore_fish[9], Rr2Assets.VOWEL_POND_SHORE_FISH, Vector2i(355, 326), 0) and _placed(board.gems[2], Rr2Assets.VOWEL_POND_GEM, Vector2i(462, 305), 5) and _placed(board.convert, Rr2Assets.VOWEL_POND_CONVERT, Vector2i(118, 326), 3)
		placed = placed and screen.swimmers.pools[0].size() == 3 and screen.swimmers.pools[1].size() == 3 and screen.swimmers.pools[0][2].actor.sheet.key == Rr2Assets.VOWEL_POND_FISH[0] and screen.swimmers.pools[1][2].actor.base_position == Vector2i(0, 215)
		runner.assert_true(placed and _shown(board.faces) == 1 and board.faces[0].is_active(), "level %d places the play actors" % level)
		var sides = 2 if level == 3 else 1
		var pair = board.labels.size() == sides and board.list_boards.size() == sides and board.list_words.size() == sides
		if level == 3:
			pair = pair and _placed(board.list_boards[1], Rr2Assets.VOWEL_POND_LIST_BOARDS[1], Vector2i(274, 98), 0) and _placed(board.labels[1], Rr2Assets.VOWEL_POND_LABELS[1], Vector2i(277, 140), 1)
		runner.assert_true(pair, "level %d has %d bucket lists and labels" % [level, sides])
		var rules = screen.rules
		var expected = [rules.group + 5 if level == 1 else rules.group]
		if level == 3:
			expected = [rules.group + 5, rules.group]
		var tracks = board.labels.map(func(actor): return actor.track_index)
		runner.assert_true(tracks == expected, "level %d label tracks are %s" % [level, str(expected)])
		harness.stop()

func _test_stored_rewards(runner: Node) -> void:
	var harness = _start(runner, 1, 4, 2)
	var board = harness.screen().board
	runner.assert_true(_shown(board.shore_fish) == 4 and _shown(board.gems) == 2 and board.shore_fish[3].state == TlcActor.ActorState.IDLE, "stored fish and frogs are shown on entry")
	harness.stop()

func _test_announcement(runner: Node) -> void:
	for level in [0, 1]:
		var harness = _enter(runner, level)
		var screen = harness.screen()
		var announcing = _wait(harness, func(): return screen.phase == Rr2VowelPondScreen.Phase.ANNOUNCING)
		var lines = screen.sound_lines(1)
		var vowel = screen.rules.vowel()
		var kind = Rr2Assets.VOWEL_POND_LONG_SPEECH if level == 1 else Rr2Assets.VOWEL_POND_SHORT_SPEECH
		var sound = "VPSOUND:" + str((9503 if level == 1 else 9506) + 6 * vowel)
		var target = lines[Rr2VowelPondScripts.TARGET]
		var fish_before_target = [false]
		harness.host.sound.finished.connect(func(key):
			if key == target:
				fish_before_target[0] = screen.swimmers.state != Rr2VowelPondSwimmers.State.GONE)
		var no_fish_at_start = screen.swimmers.state == Rr2VowelPondSwimmers.State.GONE
		var done = _wait(harness, func(): return screen.phase == Rr2VowelPondScreen.Phase.IDLE)
		var ordered = _in_order(harness.played, [kind, "VPSOUND:" + str(9503 + 6 * vowel), sound, Rr2Assets.VOWEL_POND_PHRASE_SPEECH, target])
		runner.assert_true(announcing and done and ordered, "level %d announces the sound in order %s" % [level, str(harness.played)])
		runner.assert_true(no_fish_at_start and fish_before_target[0], "the first fish appears before the target word")
		harness.stop()
	for use_click in [true, false]:
		var harness = _enter(runner, 0)
		var screen = harness.screen()
		_wait(harness, func(): return screen.phase == Rr2VowelPondScreen.Phase.ANNOUNCING)
		harness.press(KEY_LEFT)
		var still_announcing = screen.phase == Rr2VowelPondScreen.Phase.ANNOUNCING
		if use_click:
			harness.click(Vector2(20, 20))
		else:
			harness.press(KEY_ENTER)
		var skipped = screen.phase == Rr2VowelPondScreen.Phase.IDLE and screen.swimmers.state == Rr2VowelPondSwimmers.State.ENTERING and screen.rules.try_count == 0
		runner.assert_true(still_announcing and skipped, "%s skips the announcement and a fish is present" % ("a click" if use_click else "Enter"))
		harness.stop()
	var silent = _enter(runner, 0, 0, 0, false)
	var arrived = _wait(silent, func(): return silent.screen().swimmers.is_waiting())
	var no_speech = silent.played.all(func(key): return not key.begins_with(Rr2Assets.VOWEL_POND_SHORT_SPEECH.left(-2)) and not key.begins_with(Rr2Assets.VOWEL_POND_LONG_SPEECH.left(-2)))
	runner.assert_true(arrived and no_speech, "with speech off the fish still arrives")
	silent.stop()

func _test_sign_word(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	harness.step(10)
	var label = screen.raccoon.word_label
	var cel = screen.raccoon.actor.drawn_cels[0]
	runner.assert_true(label.visible and label.text == screen.rules.target_word() and label.anchor_point == cel.position + Vector2i(42, 49), "the sign shows the target word")
	_catch(harness, true)
	_ready(harness)
	var away = _wait(harness, func(): return not screen.raccoon.sign_up)
	harness.step()
	runner.assert_true(away and not label.visible, "the sign is put away after a correct catch")
	harness.stop()

func _test_fish_word(runner: Node) -> void:
	var right = Rr2VowelPondSwimmers.word_x(false, 0, 87) == -13 and Rr2VowelPondSwimmers.word_x(false, 175, 162) == 237 and Rr2VowelPondSwimmers.word_x(false, 0, 34) == Rr2VowelPondSwimmers.HIDDEN_WORD
	var left = Rr2VowelPondSwimmers.word_x(true, 23, 147) == 70 and Rr2VowelPondSwimmers.word_x(true, 413, 70) == 467 and Rr2VowelPondSwimmers.word_x(true, 359, 124) == 423
	runner.assert_true(right and left, "the fish word x follows both formulas")
	var measure = func(text): return text.length() * 10
	var early = Rr2VowelPondSwimmers.clip_word("abcde", -15, measure)
	var late = Rr2VowelPondSwimmers.clip_word("abcde", 455, measure)
	var inside = Rr2VowelPondSwimmers.clip_word("abcde", 100, measure)
	runner.assert_true(early.text == "cde" and early.x == 5 and late.text == "ab" and late.x == 455 and inside.text == "abcde", "letters before 0 or past 480 are not drawn")
	var harness = _start(runner, 0)
	harness.step(10)
	var swimmer = harness.screen().swimmers.current
	var cel = swimmer.actor.drawn_cels[0]
	var wanted = Rr2VowelPondSwimmers.word_x(swimmer.from_left, cel.position.x, swimmer.actor.sheet.cel_size(cel.cel).x)
	runner.assert_true(swimmer.label.visible and swimmer.label.text == harness.screen().swimmers.fish.word and swimmer.label.anchor_point == Vector2i(wanted, 233), "a waiting fish carries its word")
	harness.stop()

func _test_fish_timing(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	var swimmers = screen.swimmers
	var first = swimmers.current
	var ticks = swimmers.wait_ticks_left
	harness.step(ticks - 1)
	var waiting = swimmers.current == first and swimmers.is_waiting()
	harness.step()
	var left = swimmers.current != first and swimmers.state == Rr2VowelPondSwimmers.State.ENTERING and first.actor.layer == 3 and first.actor.track_index == 2
	runner.assert_true(ticks == 50 and waiting and left, "a waiting fish leaves after 50 ticks and the next one starts")
	harness.press(KEY_LEFT)
	harness.click(_point(Rr2Assets.VOWEL_POND_BUCKET_SPOTS[0]))
	runner.assert_true(screen.phase == Rr2VowelPondScreen.Phase.IDLE and screen.rules.try_count == 0, "netting an entering fish does nothing")
	_ready(harness)
	var second = swimmers.current
	harness.click(_point(Rr2Assets.VOWEL_POND_SIDE_SPOTS[0]))
	runner.assert_true(swimmers.current != second and second.actor.track_index == 2 and screen.rules.try_count == 0, "a side click makes the fish leave at once")
	_ready(harness)
	harness.step(20)
	var moving = swimmers.is_waiting() and swimmers.current.actor.state == TlcActor.ActorState.PLAYING
	runner.assert_true(moving and swimmers.wait_ticks_left == 30, "a waiting fish keeps moving")
	harness.finishes_sounds = false
	harness.click(_point(Rr2Assets.VOWEL_POND_SIGN_SPOT))
	var announcing = screen.phase == Rr2VowelPondScreen.Phase.ANNOUNCING
	harness.step(5)
	runner.assert_true(announcing and swimmers.wait_ticks_left == ticks, "the sign click repeats the announcement and gives the fish its full wait again")
	harness.stop()

func _test_inputs(runner: Node) -> void:
	var netted: Array = []
	var input_names = ["bucket", "center", "tail", "left", "enter"]
	for input_name in input_names:
		var harness = _start(runner, 0)
		var screen = harness.screen()
		var tail = 0 if screen.swimmers.fish.from_left else 1
		match input_name:
			"bucket":
				harness.click(_point(Rr2Assets.VOWEL_POND_BUCKET_SPOTS[0]))
			"center":
				harness.click(_point(Rr2Assets.VOWEL_POND_FISH_SPOT))
			"tail":
				harness.click(_point(Rr2Assets.VOWEL_POND_STRIP_SPOTS[tail]))
			"left":
				harness.press(KEY_LEFT)
			"enter":
				harness.press(KEY_ENTER)
		if screen.phase == Rr2VowelPondScreen.Phase.RESOLVING and screen.rules.try_count == 1:
			netted.append(input_name)
		harness.stop()
	runner.assert_true(netted == input_names, "bucket, center, tail, Left, and Enter net the fish %s" % str(netted))
	var harness = _start(runner, 0)
	var screen = harness.screen()
	var current = screen.swimmers.current
	var head = 1 if screen.swimmers.fish.from_left else 0
	harness.click(_point(Rr2Assets.VOWEL_POND_STRIP_SPOTS[head]))
	runner.assert_true(screen.swimmers.current != current and screen.rules.try_count == 0, "the head strip lets the fish go")
	_ready(harness)
	current = screen.swimmers.current
	harness.press(KEY_RIGHT)
	harness.press(KEY_SPACE)
	runner.assert_true(screen.phase == Rr2VowelPondScreen.Phase.IDLE and screen.swimmers.current == current and screen.rules.try_count == 0, "Right and Space do nothing below level 4")
	harness.stop()

func _test_pair_inputs(runner: Node) -> void:
	var harness = _start(runner, 3)
	var screen = harness.screen()
	var tail = 0 if screen.swimmers.fish.from_left else 1
	harness.click(_point(Rr2Assets.VOWEL_POND_FISH_SPOT))
	harness.click(_point(Rr2Assets.VOWEL_POND_STRIP_SPOTS[tail]))
	harness.press(KEY_ENTER)
	harness.click(_point(Rr2Assets.VOWEL_POND_SIGN_SPOT))
	runner.assert_true(screen.phase == Rr2VowelPondScreen.Phase.IDLE and screen.rules.try_count == 0, "level 4 ignores the center, tail, Enter, and sign")
	var expected_tries = 0
	var all_netted = true
	for input_name in ["left_bucket", "right_bucket", "left_key", "right_key"]:
		_ready(harness)
		match input_name:
			"left_bucket":
				harness.click(_point(Rr2Assets.VOWEL_POND_BUCKET_SPOTS[0]))
			"right_bucket":
				harness.click(_point(Rr2Assets.VOWEL_POND_BUCKET_SPOTS[1]))
			"left_key":
				harness.press(KEY_LEFT)
			"right_key":
				harness.press(KEY_RIGHT)
		expected_tries += 1
		all_netted = all_netted and screen.rules.try_count == expected_tries
	runner.assert_true(all_netted, "level 4 nets with both buckets and both arrows")
	harness.stop()

func _test_correct_catch(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	_fish_where(harness, true)
	var fish = screen.swimmers.fish
	harness.played = []
	var caught = _catch(harness, true)
	var board = screen.board
	runner.assert_true(board.net.state == TlcActor.ActorState.PLAYING and board.face(Rr2VowelPondBoard.Face.TALK).is_active(), "the net moves while the rabbit says the word")
	_ready(harness)
	var label = screen.board.list_words[0][0]
	runner.assert_true(caught and harness.played.has(Rr2Assets.vowel_pond_sound(fish.sound_id)), "a correct catch says the word")
	runner.assert_true(label.visible and label.text == fish.word and label.anchor_point == Vector2i(169, 130), "the word is listed on the bucket")
	var session = Rr2Session.load_from(SAVE_DIRECTORY)
	runner.assert_true(screen.rules.correct_count == 1 and screen.rules.try_count == 1 and session.correct_count(PROFILE_NAME, ACTIVITY, 0) == 1 and session.try_count(PROFILE_NAME, ACTIVITY, 0) == 1, "a correct catch adds to correct and tries")
	harness.stop()

func _test_wrong_catch(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	_fish_where(harness, false)
	var fish = screen.swimmers.fish
	harness.played = []
	_catch(harness, false)
	_wait(harness, func(): return screen.phase != Rr2VowelPondScreen.Phase.RESOLVING)
	var complained = _in_order(harness.played, [Rr2Assets.vowel_pond_sound(fish.sound_id), Rr2Assets.vowel_pond_sound(9809), Rr2Assets.vowel_pond_sound(9812)])
	runner.assert_true(complained and screen.phase == Rr2VowelPondScreen.Phase.IDLE and screen.rules.correct_count == 0 and screen.rules.try_count == 1, "a wrong catch says the word and complains %s" % str(harness.played))
	_catch(harness, false)
	var replayed = _wait(harness, func(): return screen.phase != Rr2VowelPondScreen.Phase.RESOLVING) and screen.phase == Rr2VowelPondScreen.Phase.ANNOUNCING
	runner.assert_true(replayed and screen.rules.wrong_streak == 0 and screen.swimmers.state != Rr2VowelPondSwimmers.State.GONE, "two wrong catches in a row replay the announcement")
	harness.stop()

func _test_lock(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	_catch(harness, true)
	harness.press(KEY_ESCAPE)
	harness.press(KEY_LEFT)
	harness.click(_point(Rr2Assets.PANEL_ACTIVITY_OPEN_SPOTS[Rr2Assets.Activity.VOWEL_POND]))
	harness.click(_point(Rr2Assets.VOWEL_POND_SIGN_SPOT))
	harness.step()
	runner.assert_true(screen.phase == Rr2VowelPondScreen.Phase.RESOLVING and screen.rules.try_count == 1 and harness.module.flow.overlays().is_empty() and harness.base_script() != MAIN_MENU_SCREEN, "input during a catch changes nothing")
	harness.stop()

func _test_round_reward(runner: Node) -> void:
	for level in [0, 3]:
		var harness = _start(runner, level)
		var screen = harness.screen()
		var added = 2 if level == 3 else 1
		var board = screen.board
		var wiped = [false]
		var happy = [false]
		harness.host.clock.ticked.connect(func(_tick_index):
			if screen.raccoon.is_running() and screen.phase == Rr2VowelPondScreen.Phase.RESOLVING:
				happy[0] = board.face(Rr2VowelPondBoard.Face.HAPPY).is_active()
			if board.cover != null and not board.mouse.is_active() and not board.net.is_active() and not board.ears.is_active() and _shown(board.faces + board.labels + board.shore_fish) == 0:
				wiped[0] = true)
		var finished = _catch_round(harness)
		var restarted = screen.rules.left_words.is_empty() and screen.rules.item_count == added and _shown(board.shore_fish) == added and board.mouse.is_active()
		runner.assert_true(happy[0], "the rabbit stays happy through the praise at level %d" % level)
		var cleared = board.cover == null and not board.list_words[0][0].visible and screen.raccoon.actor.is_active() != (level == 3)
		runner.assert_true(finished and wiped[0] and restarted and cleared, "level %d finishes a round with %d shore fish, wipes, and starts another" % [level, added])
		harness.stop()

func _test_gem(runner: Node) -> void:
	var harness = _start(runner, 0, 9, 0)
	var screen = harness.screen()
	harness.played = []
	var finished = _catch_round(harness)
	var ordered = _in_order(harness.played, [Rr2Assets.VOWEL_POND_FULL_SHORE_SPEECH, Rr2Assets.VOWEL_POND_NEXT_GEM_SPEECH, Rr2Assets.VOWEL_POND_CONVERT_SOUND, Rr2Assets.VOWEL_POND_GEM_SOUND])
	runner.assert_true(finished and ordered, "the 10th fish speaks and turns into a frog %s" % str(harness.played))
	runner.assert_true(screen.rules.item_count == 0 and screen.rules.gem_count == 1 and _shown(screen.board.shore_fish) == 0 and _shown(screen.board.gems) == 1, "the shore empties and one frog is shown")
	harness.stop()

func _test_level_up(runner: Node) -> void:
	for level in [0, 3]:
		var harness = _start(runner, level, 8 if level == 3 else 9, 2)
		var screen = harness.screen()
		harness.played = []
		var blank_lines = {}
		harness.host.sound.finished.connect(func(key):
			if screen.board.cover != null:
				blank_lines[key] = true)
		var finished = _catch_round(harness)
		var next_level = mini(level + 1, 3)
		var lines = Rr2Assets.VOWEL_POND_LEVEL_FINISHED_SPEECH[level]
		runner.assert_true(finished and _in_order(harness.played, [Rr2Assets.VOWEL_POND_FULL_SHORE_SPEECH, Rr2Assets.VOWEL_POND_GEM_SOUND, lines[0], lines[1]]) and not harness.played.has(Rr2Assets.VOWEL_POND_NEXT_GEM_SPEECH), "the third frog says the level lines %s" % str(harness.played))
		runner.assert_true(blank_lines.has(lines[0]) and blank_lines.has(lines[1]) and screen.board.cover == null, "the screen is blank for the level lines")
		var rebuilt = screen.rules.level == next_level and screen.board.level_digit.text == str(next_level + 1) and _shown(screen.board.gems) == 0
		var saved = Rr2Session.load_from(SAVE_DIRECTORY)
		runner.assert_true(rebuilt and saved.level(PROFILE_NAME, ACTIVITY) == next_level, "level %d rebuilds at level %d and saves it" % [level, next_level])
		runner.assert_true(saved.activity_flags(PROFILE_NAME, ACTIVITY, level) & Rr2VowelPondScreen.LEVEL_COMPLETE_FLAG != 0 and saved.gem_count(PROFILE_NAME, ACTIVITY, level) == 0, "level %d is stored as completed" % level)
		harness.stop()

func _test_callback_and_label(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	harness.finishes_sounds = false
	var choices = {}
	for ii in 40:
		screen.on_sheet_callback(Rr2Assets.VOWEL_POND_EFFECT_CALLBACK, TlcAnimationEvent.create(9304, 23, Rr2Assets.VOWEL_POND_EFFECT_CALLBACK, 0))
		choices[harness.host.sound.current_key()] = true
	runner.assert_true(choices.size() == 2 and choices.has(Rr2Assets.vowel_pond_sound(9304)) and choices.has(Rr2Assets.vowel_pond_sound(9305)), "callback 9304 plays 9304 or 9305")
	harness.finishes_sounds = true
	harness.step()
	_ready(harness)
	harness.played = []
	harness.click(_point(Rr2Assets.VOWEL_POND_LABEL_SPOTS[0]))
	harness.press(KEY_LEFT)
	var locked = screen.phase == Rr2VowelPondScreen.Phase.ANNOUNCING and screen.rules.try_count == 0
	var lines = screen.sound_lines(1)
	var named = _wait(harness, func(): return screen.phase == Rr2VowelPondScreen.Phase.IDLE) and _in_order(harness.played, [lines.kind, lines.name, lines.sound])
	runner.assert_true(locked and named, "a label click names the sound and holds the play until it is said")
	harness.stop()
	harness = _start(runner, 3)
	screen = harness.screen()
	var vowel = screen.rules.vowel()
	harness.played = []
	harness.click(_point(Rr2Assets.VOWEL_POND_LABEL_SPOTS[1]))
	var short_named = _wait(harness, func(): return _in_order(harness.played, [Rr2Assets.VOWEL_POND_SHORT_SPEECH, "VPSOUND:" + str(9503 + 6 * vowel), "VPSOUND:" + str(9506 + 6 * vowel)]))
	runner.assert_true(short_named, "the right label at level 4 names the short sound")
	harness.stop()
	harness = _start(runner, 0)
	harness.played = []
	harness.click(_point(Rr2Assets.VOWEL_POND_SIGN_SPOT))
	var repeated = _wait(harness, func(): return harness.screen().phase == Rr2VowelPondScreen.Phase.IDLE)
	runner.assert_true(repeated and _in_order(harness.played, [Rr2Assets.VOWEL_POND_PHRASE_SPEECH, Rr2Assets.vowel_pond_sound(harness.screen().rules.target_sound_id())]), "a sign click requests the announcement speech")
	harness.stop()

func _test_mouse_and_level_change(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	harness.click(_point(Rr2Assets.PANEL_ACTIVITY_OPEN_SPOTS[Rr2Assets.Activity.VOWEL_POND]))
	runner.assert_true(harness.module.flow.overlays().is_empty() and screen.board.mouse.layer == 0, "the mouse plays before the panel opens")
	var opened = _wait(harness, func(): return harness.top_script() == PANEL_SCRIPT)
	runner.assert_true(opened and screen.board.mouse.state == TlcActor.ActorState.HELD and harness.module.flow.top_screen().context == ACTIVITY, "the panel opens when the mouse is done")
	harness.module.close_overlay()
	harness.step(2)
	runner.assert_true(screen.phase == Rr2VowelPondScreen.Phase.IDLE and screen.board.mouse.state == TlcActor.ActorState.IDLE and screen.board.mouse.layer == 1, "closing the panel returns the mouse to still")
	var session = harness.module.session
	for level in [0, 2]:
		session.set_activity_flags(PROFILE_NAME, ACTIVITY, level, Rr2VowelPondScreen.LESSON_HEARD_FLAG)
	_catch(harness, false)
	_ready(harness)
	session.set_level(PROFILE_NAME, ACTIVITY, 2)
	harness.module.restart_level_on_base_screen()
	harness.step()
	var rebuilt = screen.rules.level == 2 and screen.board.level_digit.text == "3" and harness.module.stage.palette_key == Rr2Assets.VOWEL_POND_PLAY_PALETTES[2] and screen.rules.try_count == 0
	var cleared = session.activity_flags(PROFILE_NAME, ACTIVITY, 0) == 0 and session.activity_flags(PROFILE_NAME, ACTIVITY, 2) == Rr2VowelPondScreen.LESSON_HEARD_FLAG and screen.phase == Rr2VowelPondScreen.Phase.TEACHING
	runner.assert_true(rebuilt and cleared and session.try_count(PROFILE_NAME, ACTIVITY, 0) == 1, "a level change saves the old level, clears the lesson flags, and rebuilds")
	harness.stop()

func _test_leaving(runner: Node) -> void:
	var harness = _start(runner, 0, 3, 1)
	_catch(harness, true)
	_ready(harness)
	harness.press(KEY_ESCAPE)
	harness.step()
	runner.assert_true(harness.base_script() == MAIN_MENU_SCREEN, "Escape returns to the main menu")
	harness.module.show_activity(ACTIVITY)
	harness.step()
	_ready(harness)
	var screen = harness.screen()
	var kept = screen.rules.correct_count == 1 and screen.rules.try_count == 1 and screen.rules.item_count == 3 and screen.rules.gem_count == 1
	runner.assert_true(kept and _shown(screen.board.shore_fish) == 3 and _shown(screen.board.gems) == 1, "counters, fish, and frogs persist across a re-entry")
	harness.stop()
