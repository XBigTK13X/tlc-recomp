extends RefCounted

const PartOne = preload("res://testing/suites/rrk_get_your_bearings_tests.gd")
const Routes = preload("res://testing/suites/rrk_exit_route_get_your_bearings.gd")

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PartOne.PACK_PATH):
		print("SKIP: no retail pack at " + PartOne.PACK_PATH)
		return
	_test_entry_lines(runner)
	_test_demo(runner)
	_test_awards(runner)
	_test_bonus(runner)
	_test_owl(runner)
	_test_completion(runner)
	_test_practice(runner)
	_test_pop(runner)

func _open(runner: Node, counter: int, visited: bool, intro: bool, practice_level: int = 0):
	var part_one = PartOne.new()
	var harness = part_one._open(runner, counter, true, practice_level)
	var saved = harness.module.session
	if not visited or not intro:
		harness.module.show_screen("campsite")
		harness.step(PartOne.CHANGE_TICKS)
		saved.record().visited[RrkAssets.GET_YOUR_BEARINGS_VISITED_INDEX] = 1 if visited else 0
		if not intro:
			saved.clear_intro_played(4)
		harness.module.show_screen("skill_site", 4)
		harness.step(PartOne.CHANGE_TICKS)
	return harness

func _baby(line_id: String) -> String:
	return RrkAssets.GET_YOUR_BEARINGS_BABY_SOUNDS[line_id]

func _mattie(line_id: String) -> String:
	return RrkAssets.GET_YOUR_BEARINGS_MATTIE_SOUNDS[line_id]

func _papa(line_id: String) -> String:
	return RrkAssets.GET_YOUR_BEARINGS_PAPA_SOUNDS[line_id]

func _close(harness) -> void:
	PartOne.new()._close(harness)

func _win(harness) -> int:
	var screen = harness.screen()
	harness.settle()
	screen.reward.finds = 1
	var start = screen.played_clips.size()
	screen.choose(screen.current_round.hiding)
	return start

func _test_entry_lines(runner: Node) -> void:
	var cases = [[0, false, true, ["02", "03"]], [12, false, true, ["55"]], [0, true, true, ["03"]], [0, true, false, ["08"]]]
	for case in cases:
		var harness = _open(runner, case[0], case[1], case[2])
		var screen = harness.screen()
		var expected = case[3].map(_baby)
		harness.play_until(func(): return screen.played_clips.size() >= expected.size())
		runner.assert_eq(screen.played_clips.slice(0, expected.size()), expected, "E1 entry lines %s" % [case[3]])
		runner.assert_true(screen.session().visited(RrkAssets.GET_YOUR_BEARINGS_VISITED_INDEX), "E1 the site is marked visited")
		_close(harness)
	var cleared = _open(runner, 1, true, true)
	runner.assert_true(not cleared.screen().session().intro_played(4), "E1 the intro flag clears inside a level")
	_close(cleared)

func _test_demo(runner: Node) -> void:
	for level in range(1, 5):
		var harness = _open(runner, (level - 1) * 3, true, false)
		var screen = harness.screen()
		var seen: Array = []
		var clips = 0
		while screen.demo.active and harness.play_until(func(): return screen.played_clips.size() > clips or not screen.demo.active):
			clips = screen.played_clips.size()
			if screen.demo.active:
				seen.append(screen.board.highlighted_cells().size())
		harness.settle()
		var expected: Array = [[], [0, 5, 5, 5, 5, 5], [0, 0, 6, 6, 6, 6, 6, 6], []][level - 1]
		if level == 1 or level == 4:
			runner.assert_true(not screen.demo.active, "E2 level %d demo ends" % level)
		else:
			runner.assert_eq(seen, expected, "E2 highlighted cells per line at level %d" % level)
		var clue = screen.rules.current_clue(screen.current_round)
		runner.assert_eq(screen.board.highlighted_cells().size(), RrkGetYourBearingsRules.highlight_cells(level, clue.kind).size(), "E2 the clue highlight remains at level %d" % level)
		_close(harness)

func _test_awards(runner: Node) -> void:
	var harness = _open(runner, 0, true, true)
	var screen = harness.screen()
	harness.settle()
	screen.choose(screen.current_round.hiding)
	harness.settle()
	runner.assert_eq(screen.session().counter(4), 0, "E3 the first find earns nothing")
	var start = screen.played_clips.size()
	var first_round = screen.current_round
	screen.choose(first_round.hiding)
	runner.assert_eq(screen.session().counter(4), 1, "E3 the second find is saved at once")
	runner.assert_true(not screen.reward.picture.visible, "E3 no picture yet")
	runner.assert_true(harness.play_until(func(): return screen.reward.picture.visible), "E3 the picture appears")
	runner.assert_eq([screen.reward.gopher.current_cel, screen.reward.picture.current_cel], [23, 0], "E3 picture at cel 23")
	harness.play_until(func(): return screen.current_round != first_round)
	var expected = [RrkAssets.GET_YOUR_BEARINGS_CLOCK_SOUND, _papa("01"), _baby("27"), _papa("02"), _mattie("18"), _baby("28"), _mattie("02"), _baby("29")]
	runner.assert_eq(harness.clips_after(start).slice(0, expected.size()), expected, "E3 lines for counter 1")
	_close(harness)
	var cases = {
		3: [_papa("05"), _mattie("04"), _baby("32"), _mattie("05"), _mattie("06")],
		7: [_papa("09"), _mattie("09"), _baby("38")],
		12: [_mattie("13"), _baby("52A"), _papa("14"), _mattie("14"), _baby("53")],
	}
	for counter in cases:
		var run = _open(runner, counter - 1, true, true)
		if counter == 7:
			run.screen().session().award_bonus(4)
		var from = _win(run)
		var expected_lines: Array = [RrkAssets.GET_YOUR_BEARINGS_CLOCK_SOUND] + cases[counter]
		run.play_until(func(): return run.screen().played_clips.size() >= from + expected_lines.size())
		runner.assert_eq(run.clips_after(from).slice(0, expected_lines.size()), expected_lines, "E3 lines for counter %d" % counter)
		_close(run)

func _test_bonus(runner: Node) -> void:
	var harness = _open(runner, 6, true, true)
	var screen = harness.screen()
	_win(harness)
	var found_round = screen.current_round
	runner.assert_true(screen.session().bonus(4) > 0 and screen.session().counter(4) == 6, "E4 bonus saved, counter stays")
	runner.assert_true(harness.play_until(func(): return screen.reward.cut.active), "E4 the cutscene starts")
	runner.assert_true(screen.locked and screen.reward.picture.current_cel == 6, "E4 bonus picture while locked")
	runner.assert_eq(screen.stage.background_key, RrkAssets.GET_YOUR_BEARINGS_CUT_BACKGROUND, "E4 cutscene backdrop")
	runner.assert_true(harness.play_until(func(): return screen.reward.cut.spike != null), "E4 Spike appears")
	runner.assert_eq(screen.reward.cut.spike.sequence_name, "Found1", "E4 Spike sequence")
	runner.assert_true(harness.play_until(func(): return screen.current_round != found_round), "E4 the next board")
	runner.assert_true(not screen.reward.cut.active and screen.special_item.visible and not screen.reward.picture.visible, "E4 board restored")
	runner.assert_eq(screen.stage.background_key, RrkAssets.GET_YOUR_BEARINGS_BACKGROUND, "E4 backdrop restored")
	_close(harness)

func _offered(runner: Node):
	var harness = _open(runner, 2, true, true)
	var screen = harness.screen()
	_win(harness)
	runner.assert_true(harness.play_until(func(): return screen.reward.offering), "E5 the owl is offered")
	return harness

func _test_owl(runner: Node) -> void:
	var harness = _offered(runner)
	var screen = harness.screen()
	var waiting_round = screen.current_round
	runner.assert_eq(screen.session().level(4), 2, "E5 the level rises at 3")
	for ii in 20:
		screen.advance_animation(Routes.FRAME_MILLISECONDS)
		screen.on_tick()
	runner.assert_true(screen.current_round == waiting_round and not screen.locked, "E5 no round while the owl waits")
	harness.click(Vector2(10, 100))
	runner.assert_true(harness.play_until(func(): return screen.demo.active), "E5 dismissal runs the demo")
	runner.assert_true(screen.session().intro_played(4) and screen.current_round.level == 2, "E5 dismissal saves the intro flag")
	harness.settle()
	runner.assert_true(screen.played_clips.has(_baby("33")) and screen.played_clips.has(_baby("05E")), "E5 dismissal and demo lines")
	_close(harness)
	var ride = _offered(runner)
	var offering = ride.screen()
	ride.click(Vector2(offering.reward.owl.cel_origin + offering.reward.owl.cel_regions[offering.reward.owl.current_cel].size / 2))
	ride.step(PartOne.CHANGE_TICKS)
	runner.assert_true(ride.module.flow.base_screen() is RrkOwlRideScreen, "E5 the owl opens the ride")
	_close(ride)
	var escaped = _offered(runner)
	escaped.press(KEY_ESCAPE)
	escaped.step(PartOne.CHANGE_TICKS)
	runner.assert_true(escaped.module.flow.base_screen() is RrkEntranceScreen, "E5 Escape leaves while the owl waits")
	_close(escaped)

func _test_completion(runner: Node) -> void:
	for party in [true, false]:
		var harness = _open(runner, 11, true, true)
		var screen = harness.screen()
		if party:
			for path_number in [1, 2, 3, 5]:
				screen.session().set_counter(path_number, RrkGetYourBearingsRules.FULL_COUNTER)
				screen.session().award_bonus(path_number)
			screen.session().award_bonus(4)
		_win(harness)
		if party:
			harness.play_until(func(): return screen.leaving)
			harness.step(PartOne.CHANGE_TICKS)
			runner.assert_eq(harness.module.current_route.get("name", ""), "closing", "E6 a complete game goes to closing")
		else:
			runner.assert_true(harness.play_until(func(): return screen.reward.offering), "E6 otherwise the owl")
		_close(harness)
	var done = _open(runner, 12, true, true)
	var complete = done.screen()
	runner.assert_eq(complete.papa.sequence_name, "Sit", "E6 Papa is awake")
	var start = _win(done)
	done.settle()
	runner.assert_true(complete.session().counter(4) == 12 and not done.clips_after(start).has(_baby("29")), "E6 no rewards when complete")
	start = complete.played_clips.size()
	complete.click_baby()
	done.settle()
	complete.click_mattie()
	done.settle()
	runner.assert_eq(done.clips_after(start), [_baby("55"), RrkAssets.GET_YOUR_BEARINGS_MATTIE_COMPLETE_SOUND], "E6 complete lines")
	_close(done)

func _test_practice(runner: Node) -> void:
	var harness = _open(runner, 0, true, true, 2)
	var screen = harness.screen()
	harness.settle()
	var before = screen.session().record().duplicate(true)
	runner.assert_eq(screen.current_round.level, 2, "E7 practice level")
	var first_round = screen.current_round
	var start = _win(harness)
	harness.play_until(func(): return screen.current_round != first_round)
	harness.settle()
	runner.assert_eq(harness.clips_after(start).slice(0, 2), [RrkAssets.GET_YOUR_BEARINGS_CLOCK_SOUND, _papa("17")], "E7 practice find")
	runner.assert_true(screen.session().record() == before and not screen.reward.picture.visible, "E7 practice saves nothing")
	screen.open_list()
	harness.step(PartOne.CHANGE_TICKS)
	var level_set = harness.module.flow.top_screen() as RrkLevelSetScreen
	runner.assert_true(level_set != null, "E7 the list sign opens the level set")
	level_set.choose(4)
	harness.module.flow.pop_overlay()
	harness.step(PartOne.CHANGE_TICKS)
	runner.assert_eq(screen.current_round.level, 4, "E7 a level change restarts the round")
	_close(harness)

func _test_pop(runner: Node) -> void:
	var harness = _open(runner, 6, true, true)
	var screen = harness.screen()
	_win(harness)
	harness.play_until(func(): return screen.reward.cut.active)
	var current_round = screen.current_round
	screen.open_pop()
	harness.step(PartOne.CHANGE_TICKS)
	var paused_cel = screen.reward.cut.mouth.current_cel
	screen.advance_animation(Routes.FRAME_MILLISECONDS)
	runner.assert_true(harness.module.flow.top_screen() != screen and screen.reward.cut.mouth.current_cel == paused_cel, "E8 POP pauses the cutscene")
	harness.module.flow.pop_overlay()
	harness.step(PartOne.CHANGE_TICKS)
	runner.assert_true(screen.current_round == current_round and screen.reward.cut.active, "E8 the board is kept")
	runner.assert_true(harness.play_until(func(): return screen.current_round != current_round), "E8 the cutscene resumes")
	_close(harness)
