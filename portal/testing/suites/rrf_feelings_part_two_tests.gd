extends "res://testing/suites/rrf_feelings_tests.gd"

func test_names() -> Array:
	return [
		"_test_ending", "_test_hits", "_test_regions", "_test_hints", "_test_exit", "_test_board", "_test_blinking",
	]

func _test_ending(runner: Node, harness: Harness) -> void:
	var table = harness.table()
	var moves = {0: Vector2i(-21, 5), 1: Vector2i(-2, 0), 2: Vector2i(15, -2)}
	var finished: Dictionary = {}
	for visit in 3:
		harness.wait()
		var screen = harness.screen()
		var game = harness.game()
		var figure = harness.wanted()
		finished[figure] = true
		harness.click_figure(figure)
		harness.press(KEY_A)
		var hand = game.hand
		var ticks = 0
		var follows = true
		var painted = false
		var locked = true
		while harness.module.current_screen == SCREEN_NAME and ticks < TICK_LIMIT:
			var index = hand.step_index
			if index >= 0 and index < 10:
				follows = follows and hand.hand.drawn_cels[0].position == HAND_START + moves[figure] * (index + 1) and hand.arm.drawn_cels[0].position == ARM_START + moves[figure] * (index + 1)
			elif index == 10:
				painted = harness.playing_keys().has(str(table.painting_sound))
				painted = painted and hand.hand.sheet.key == RrfAssets.FEELINGS_PAINTING_SHEET
				painted = painted and hand.hand.base_position == Vector2i(int(table.paint_offsets[figure][0]), int(table.paint_offsets[figure][1]))
			elif index == 11:
				painted = painted and hand.arm.drawn_cels.is_empty()
			elif index == 59:
				locked = locked and hand.hand.drawn_cels.size() == 3
			harness.click_at(EXIT_POINT)
			harness.press(KEY_A)
			screen.handle_back()
			locked = locked and screen.state == SOLVING
			harness.step()
			ticks += 1
		runner.assert_true(follows, "hand and arm move by the vector of figure " + str(figure))
		runner.assert_true(painted, "the arm is gone and the painting starts for figure " + str(figure))
		runner.assert_true(locked and ticks == ENDING_TICKS, "the ending takes " + str(ticks) + " ticks and cannot be cut")
		runner.assert_true(harness.module.current_screen == "travel" and str(harness.module.trip.movie).get_file() == "rtruninb", "the way inside is a movie")
		runner.assert_true(harness.go_to(PLACE_NAME) and harness.module.previous_screen == SCREEN_NAME, "then the studio")
	runner.assert_true(finished.size() == 3, "every figure was painted once")

func _test_hits(runner: Node, harness: Harness) -> void:
	harness.wait()
	var board = harness.game().board
	runner.assert_true(board.figure_at(FIRST_BOX.position) == 0 and board.figure_at(FIRST_BOX.position - Vector2i(1, 0)) == -1, "the left edge of a box")
	runner.assert_true(board.figure_at(FIRST_BOX.end - Vector2i(12, 1)) == 0 and board.figure_at(Vector2i(100, FIRST_BOX.end.y)) == -1, "the bottom edge of a box")
	var first_shared = Vector2i(SECOND_BOX.position.x + 5, 200)
	var second_shared = Vector2i(THIRD_BOX.position.x + 5, 200)
	runner.assert_true(board.figure_at(first_shared) == 0 and board.figure_at(second_shared) == 1, "the lower number wins")
	var point = harness.figure_point(harness.wrong())
	harness.click_at(ASKER_POINT)
	var question_end = harness.game().rules.question_clips()[-1]
	runner.assert_true(harness.clip_keys() == [str(harness.table().ask_again), question_end], "the asker repeats the question " + str(point))
	harness.speak_until(WAITING)
	harness.click_at(GROUND_POINT)
	runner.assert_true(harness.screen().state == WAITING, "the ground gives nothing")
	board.remove(0)
	runner.assert_true(board.figure_at(first_shared) == 1, "the other one after a removal")

func _test_regions(runner: Node, harness: Harness) -> void:
	harness.wait()
	var screen = harness.screen()
	var arrow = RrfAssets.CursorNumber.ARROW
	var pointing = RrfAssets.CursorNumber.POINTING
	var expected = [
		[HAND_POINT, "rabbit", arrow], [BIRDS_POINT, "birds", pointing], [EXIT_POINT, "exit", RrfAssets.FEELINGS_EXIT_CURSOR],
		[SHARED_EXIT_POINT, "rabbit", arrow], [ASKER_POINT, "background", pointing], [GROUND_POINT, "background", arrow],
		[FIRST_BOX.get_center(), "background", pointing],
	]
	for entry in expected:
		var spot = screen.hotspots.spot_at(Vector2(entry[0]))
		runner.assert_true(spot == entry[1] and screen.cursor_at(entry[0]) == entry[2], "region " + str(entry) + " got " + spot + " " + str(screen.cursor_at(entry[0])))
	harness.click_at(BIRDS_POINT)
	runner.assert_true(screen.state == TALKING and harness.clip_keys() == [str(harness.table().hints.singer[0][0].clip)], "the birds sing")
	runner.assert_true(expected.all(func(entry): return screen.cursor_at(entry[0]) == arrow), "the arrow everywhere while anyone speaks")

func _test_hints(runner: Node, harness: Harness) -> void:
	harness.wait()
	var screen = harness.screen()
	var heard: Array = []
	for ii in 3:
		harness.click_at(HAND_POINT)
		heard.append(harness.clip_keys()[0])
		harness.speak_until(WAITING)
	runner.assert_true(heard[0] != heard[1] and heard[0] == heard[2], "the rabbit's two lines alternate " + str(heard))
	harness.step(IDLE_TICKS)
	var idle = harness.table().idle.map(func(variant): return str(variant[0].clip))
	runner.assert_true(screen.state == TALKING and idle.has(harness.clip_keys()[0]), "an idle line comes")

func _test_exit(runner: Node, harness: Harness) -> void:
	var farewells = harness.table().farewell.map(func(variant): return str(variant[0].clip))
	for is_cut in [false, true]:
		harness.wait()
		var screen = harness.screen()
		harness.click_at(EXIT_POINT)
		runner.assert_true(screen.state == FAREWELL and farewells.has(harness.clip_keys()[0]), "a farewell sound")
		if is_cut:
			harness.press(KEY_A)
		else:
			harness.speak_step()
			runner.assert_true(harness.module.current_screen == SCREEN_NAME, "one tick passes")
		harness.step()
		harness.step()
		runner.assert_true(harness.module.current_screen == "travel" and str(harness.module.trip.movie).get_file() == "rtrunotc", "then the way to the hub")
	harness.wait()
	var figure = harness.wrong()
	harness.click_figure(figure)
	var game = harness.game()
	harness.click_at(EXIT_POINT)
	runner.assert_true(harness.screen().state == FAREWELL and game.board.removed[figure], "the figure disappears before the farewell")

func _test_board(runner: Node, harness: Harness) -> void:
	harness.wait()
	var screen = harness.screen()
	var music = screen.loop_sound
	var feelings = range(3).map(func(figure): return harness.game().rules.feeling_at(figure))
	harness.ctrl_p()
	runner.assert_true(screen.state == OVERLAY and harness.module.flow.top_screen() is RrfOptionsBoard and not harness.playing_keys().has(music), "the board opens and the music stops")
	harness.module.close_overlay_and_resume()
	harness.step()
	runner.assert_true(screen.state == WAITING and harness.playing_keys().has(music), "the same music starts again")
	runner.assert_true(range(3).map(func(figure): return harness.game().rules.feeling_at(figure)) == feelings and _scene_is_clean(harness), "the game scene is unchanged")

func _test_blinking(runner: Node, harness: Harness) -> void:
	harness.visit_later()
	var birds = harness.screen().talk.characters.resting_birds
	var blinked = false
	for ii in BLINK_TICKS:
		if not harness.screen().talk.is_speaking():
			break
		blinked = blinked or birds.shown_frames.has(RrfCharacter.BLINK_FRAME)
		harness.step()
	runner.assert_true(blinked and harness.screen().state == GREETING, "the resting birds blink while others speak")
