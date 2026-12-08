extends "res://testing/suites/rr2_dance_test_support.gd"

const ErrorCounter = preload("res://testing/suites/error_counter.gd")

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_demo(runner)
	_test_demo_skip_and_after_lines(runner)
	_test_no_demo(runner)
	_test_help(runner)
	_test_panel_help(runner)
	_test_after_demo_praise(runner)
	_test_laid_egg(runner)
	_test_tenth_egg(runner)
	_test_full_basket(runner)
	_test_covered_demo(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "Dance sequences log no errors " + str(errors))
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_demo(runner: Node) -> void:
	for level in Rr2Assets.ACTIVITY_LEVEL_COUNT:
		var harness = _start_demo(runner, level)
		var screen = harness.screen()
		var rules = screen.rules
		var flags = harness.module.session.activity_flags(PROFILE_NAME, ACTIVITY, level)
		var started = screen.phase == Rr2DanceScreen.Phase.DEMO and flags & Rr2DanceScreen.DEMO_SEEN_FLAG != 0 and not screen.rabbit.idler.is_active()
		runner.assert_true(started, "level %d starts with the demo and marks it seen" % level)
		var names = rules.dancers.map(func(dancer): return Rr2Assets.dance_name_sound(level, dancer.sound_key_index))
		var ordered = _wait(harness, func(): return rules.dancers.all(func(dancer): return dancer.place == Rr2Dancer.Place.FLOOR and dancer.column == dancer.rank))
		var ended = _wait(harness, func(): return screen.phase == Rr2DanceScreen.Phase.PLAY)
		var wanted: Array = Rr2Assets.DANCE_DEMO_SPEECH[level] + names + [Rr2Assets.DANCE_DEMO_STEP_SPEECH]
		var missing = wanted.filter(func(key): return not _requested(harness, key))
		runner.assert_true(ordered and ended and missing.is_empty(), "the level %d demo places the dancers in order with its lines and names %s" % [level, str(missing)])
		rules = screen.rules
		var unscored = rules.correct_count == 0 and rules.try_count == 0 and rules.item_count == 0 and harness.module.session.try_count(PROFILE_NAME, ACTIVITY, level) == 0
		runner.assert_true(unscored and screen.demo == null, "the level %d demo scores nothing" % level)
		harness.stop()

func _test_demo_skip_and_after_lines(runner: Node) -> void:
	for route in ["click", "enter"]:
		var harness = _start_demo(runner, 0)
		var screen = harness.screen()
		harness.finishes_sounds = false
		harness.step(6)
		if route == "click":
			harness.click(Vector2(5, 5))
		else:
			harness.press(KEY_ENTER)
		var after = screen.phase == Rr2DanceScreen.Phase.PLAY and screen.demo == null and screen.rabbit.opener.is_active() and harness.host.sound.is_playing_key(Rr2Assets.DANCE_AFTER_DEMO_SPEECH[0])
		runner.assert_true(after, "%s ends the demo and the new round opens with the first line" % route)
		harness.press(KEY_RIGHT)
		runner.assert_true(screen.rules.selected == 1 and harness.host.sound.is_playing_key(Rr2Assets.DANCE_AFTER_DEMO_SPEECH[0]), "names are not spoken over the rabbit lines")
		harness.step(40)
		harness.host.sound.notify_playback_finished()
		harness.step(2)
		runner.assert_true(screen.rabbit.follower.is_active() and harness.host.sound.is_playing_key(Rr2Assets.DANCE_AFTER_DEMO_SPEECH[1]), "the second line follows the first")
		harness.finishes_sounds = true
		runner.assert_true(_wait(harness, func(): return screen.rabbit.idler.is_active()), "the rabbit returns to idle after the lines")
		_click_bale(harness, 2)
		runner.assert_true(screen.rules.selected == 2, "the bales answer again after the lines")
		harness.stop()

func _test_no_demo(runner: Node) -> void:
	for speech in [true, false]:
		_prepare(0, 0, 0, speech, speech)
		var harness = _launch(runner)
		_enter_play(harness)
		var flags = harness.module.session.activity_flags(PROFILE_NAME, ACTIVITY, 0)
		var played = harness.screen().phase == Rr2DanceScreen.Phase.PLAY and harness.screen().demo == null and flags & Rr2DanceScreen.DEMO_SEEN_FLAG != 0
		runner.assert_true(played, "no demo when %s" % ("it was seen" if speech else "speech is off"))
		harness.stop()

func _test_help(runner: Node) -> void:
	for route in ["rabbit", "board", "key"]:
		var harness = _start(runner, 0)
		var screen = harness.screen()
		harness.finishes_sounds = false
		if route == "key":
			harness.press(KEY_R)
		else:
			var spot = Rr2Assets.DANCE_RABBIT_HOTSPOT if route == "rabbit" else Rr2Assets.DANCE_BOARD_HOTSPOT
			harness.click(Vector2(spot.get_center()))
		var first = screen.rabbit.follower.is_active() and harness.host.sound.is_playing_key(Rr2Assets.DANCE_RABBIT_HELP_SPEECH[0])
		harness.step(40)
		harness.host.sound.notify_playback_finished()
		var second = _wait(harness, func(): return harness.host.sound.is_playing_key(Rr2Assets.DANCE_RABBIT_HELP_SPEECH[1]))
		runner.assert_true(first and second, "%s help requests both lines in turn" % route)
		harness.step(40)
		runner.assert_true(screen.rabbit.talker.is_active(), "%s help keeps the rabbit talking while the line plays" % route)
		_click_floor(harness, 2)
		var stopped = not harness.host.sound.is_playing() and screen.rabbit.idler.is_active() and screen.rules.dancers.all(func(dancer): return dancer.place == Rr2Dancer.Place.BALE)
		runner.assert_true(stopped, "a click during %s help only stops it" % route)
		_click_floor(harness, 2)
		runner.assert_true(screen.rules.dancers[0].place == Rr2Dancer.Place.FLOOR, "the floor answers after %s help" % route)
		harness.stop()

func _test_panel_help(runner: Node) -> void:
	for level in Rr2Assets.ACTIVITY_LEVEL_COUNT:
		var harness = _start(runner, level)
		harness.finishes_sounds = false
		harness.module.play_help_on_base_screen()
		var helping = harness.screen().rabbit.helper.is_active() and harness.host.sound.is_playing_key(Rr2Assets.DANCE_PANEL_HELP_SPEECH[level])
		runner.assert_true(helping, "level %d HELP requests its line" % level)
		harness.stop()

func _test_after_demo_praise(runner: Node) -> void:
	var harness = _start_demo(runner, 0)
	var screen = harness.screen()
	harness.press(KEY_ENTER)
	harness.click(Vector2(5, 5))
	var first = _finish_round(harness)
	var second = _finish_round(harness)
	runner.assert_true(first and second and harness.played.count(Rr2Assets.DANCE_AFTER_DEMO_WIN_SPEECH) == 1, "only the first won round after a demo requests its praise")
	harness.stop()
	harness = _start_demo(runner, 0, 9)
	harness.press(KEY_ENTER)
	harness.click(Vector2(5, 5))
	_finish_round(harness)
	runner.assert_true(not _requested(harness, Rr2Assets.DANCE_AFTER_DEMO_WIN_SPEECH), "a demo with nine eggs owes no praise")
	harness.stop()

func _test_laid_egg(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	_solve(harness)
	var calling = _wait(harness, func(): return screen.celebration != null)
	calling = calling and screen.board.hen.track_index == 1 and screen.board.hen.layer == 10 and screen.rabbit.idler.track_index == 7 and _shown(screen.board.eggs) == 0
	runner.assert_true(calling and _requested(harness, Rr2Assets.DANCE_HEN_EFFECT), "the hen calls after the dance")
	var laying = _wait(harness, func(): return screen.celebration != null and screen.celebration.laid_egg != null)
	runner.assert_true(laying and _placed(screen.celebration.laid_egg, Rr2Assets.DANCE_LAID_EGG, Vector2i(242, 3), 15) and screen.board.hen.layer == 5, "the hen lays an egg")
	var added = _wait(harness, func(): return _shown(screen.board.eggs) == 1)
	var finished = _wait(harness, func(): return screen.phase == Rr2DanceScreen.Phase.PLAY)
	var order = [Rr2Assets.DANCE_LAID_EGG_EFFECTS[0], Rr2Assets.DANCE_LAID_EGG_EFFECTS[1], Rr2Assets.DANCE_EGG_ADDED_EFFECT].map(func(key): return harness.played.find(key))
	runner.assert_true(added and finished and order[0] >= 0 and order[0] < order[1] and order[1] < order[2], "the egg requests its sounds and joins the row " + str(order))
	harness.stop()

func _test_tenth_egg(runner: Node) -> void:
	var harness = _start(runner, 0, 9, 0)
	var screen = harness.screen()
	_solve(harness)
	var parading = _wait(harness, func(): return screen.celebration != null and screen.celebration.parade != null)
	var hidden = _shown(screen.board.eggs) == 0 and screen.board.signs.all(func(name_sign): return not name_sign.node.visible)
	runner.assert_true(parading and hidden and _placed(screen.celebration.parade, Rr2Assets.DANCE_PARADE, Vector2i(91, 312), 0), "ten eggs march with the eggs and signs hidden")
	var filling = _wait(harness, func(): return screen.board.basket.is_active())
	runner.assert_true(filling and screen.board.basket.track_index == 0 and screen.board.signs[0].node.visible, "the basket takes the egg and the signs return")
	var finished = _wait(harness, func(): return screen.phase == Rr2DanceScreen.Phase.PLAY)
	var order = [Rr2Assets.DANCE_TENTH_EGG_SPEECH, Rr2Assets.DANCE_BASKET_NOT_FULL_SPEECH, Rr2Assets.DANCE_PARADE_EFFECT, Rr2Assets.DANCE_BASKET_EFFECT].map(func(key): return harness.played.find(key))
	runner.assert_true(finished and order[0] >= 0 and order[0] < order[1] and order[1] < order[2] and order[2] < order[3], "the tenth egg sounds play in order " + str(order))
	harness.stop()

func _test_full_basket(runner: Node) -> void:
	var harness = _start(runner, 0, 9, 2)
	var screen = harness.screen()
	_solve(harness)
	var speaking = _wait(harness, func(): return screen.celebration != null and screen.celebration.step == Rr2DanceCelebration.Step.FIRST_LEVEL_LINE)
	runner.assert_true(speaking and not screen.board.hen.is_active() and not screen.rabbit.idler.is_active(), "a full basket hides the hen and rabbit")
	var moved = _wait(harness, func(): return screen.phase == Rr2DanceScreen.Phase.DEMO)
	var lines = [Rr2Assets.DANCE_TENTH_EGG_SPEECH, Rr2Assets.DANCE_LEVEL_FINISHED_SPEECH[0][0], Rr2Assets.DANCE_LEVEL_FINISHED_SPEECH[0][1]].all(func(key): return harness.played.has(key))
	runner.assert_true(moved and lines and not harness.played.has(Rr2Assets.DANCE_BASKET_NOT_FULL_SPEECH) and screen.rules.level == 1 and screen.board.hen.is_active(), "the third basket egg says the level lines and demonstrates the next level")
	harness.stop()

func _test_covered_demo(runner: Node) -> void:
	var harness = _start_demo(runner, 0)
	var screen = harness.screen()
	harness.finishes_sounds = false
	harness.step(6)
	harness.module.open_quit_dialog()
	harness.step(60)
	var quiet = harness.host.sound.is_playing_key(Rr2Assets.QUIT_QUESTION_SPEECH)
	harness.finishes_sounds = true
	harness.step(2)
	harness.click(Vector2(Rr2Assets.QUIT_NO_HOTSPOT.get_center()))
	var closed = _wait(harness, func(): return harness.module.flow.overlays().is_empty())
	var resumed = _wait(harness, func(): return screen.phase == Rr2DanceScreen.Phase.PLAY)
	runner.assert_true(quiet and closed and resumed, "the demo stays quiet under the quit dialog and resumes after NO")
	harness.stop()
