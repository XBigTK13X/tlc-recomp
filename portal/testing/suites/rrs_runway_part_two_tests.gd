extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const RunwayTests = preload("res://testing/suites/rrs_runway_tests.gd")

const SAVE_DIRECTORY = "user://test_rrs_runway_two/"
const PACK_PATH = "res://retail/rrs.tlczip"
const PROGRESS_PATH = "res://game/rrs/screen/rrs_progress_screen.gd"
const RUN = 1
const FINISH_STEP_LIMIT = 200

class Harness:
	extends RunwayTests.Harness

	func enter_at_stop(run_index: int = RUN) -> void:
		enter_run(run_index)
		var order: Array = module.words().play_order()
		for index in order.size():
			if str(order[index].get("screen", "")) == RrsProgress.ENTRY_RUNWAY:
				module.session.record().place = index
				break

	func finish() -> void:
		for ii in FINISH_STEP_LIMIT:
			if screen().ending != null:
				return
			screen().course.slots.fill(null)
			run_steps(1)

	func stand() -> void:
		for ii in FINISH_STEP_LIMIT:
			if screen().ending.is_picture_done:
				return
			run_steps(1)

	func tunes() -> Array:
		return RrsAssets.RUNWAY_FINISH_TUNE_SOUNDS.filter(func(tune): return played(tune))

	func stop_tune() -> void:
		for tune in tunes():
			screen().stop_sound_key(tune)

	func touch(index: int, point: Vector2, pressed: bool) -> void:
		var event = InputEventScreenTouch.new()
		event.index = index
		event.position = point
		event.pressed = pressed
		module.flow.handle_input(event)

	func let_go(keycode: Key) -> void:
		var event = RunwayTests.EngineTestSupport.key_press(keycode)
		event.pressed = false
		module.flow.handle_input(event)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrs", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrsAssets.NATIVE_SIZE)
	harness.module = RrsModule.new()
	harness.start_module()
	_test_finish(runner, harness)
	_test_skip(runner, harness)
	_test_quit_during_tune(runner, harness)
	_test_results(runner, harness)
	_test_music(runner, harness)
	_test_taps(runner, harness)
	_test_touch(runner, harness)
	_test_quit_mid_run(runner, harness)
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_finish(runner: Node, harness: Harness) -> void:
	harness.enter_at_stop()
	var screen = harness.screen()
	harness.finish()
	runner.assert_eq(screen.ending.kind, RrsRunwayEnding.Kind.FINISHED, "the run can be finished")
	runner.assert_true(harness.played(RrsAssets.RUNWAY_FINISHED_SOUND), "the finish sounds")
	runner.assert_true(not harness.played(RrsAssets.RUNWAY_SAM_FINISH_SOUND) and harness.tunes().is_empty(), "Sam and the tune wait")
	while screen.ending.event <= RrsRunwayEnding.LINE_AFTER_EVENT:
		harness.run_steps(1)
	runner.assert_true(harness.played(RrsAssets.RUNWAY_SAM_FINISH_SOUND) and harness.tunes().is_empty(), "Sam speaks first")
	harness.stand()
	runner.assert_eq(harness.tunes().size(), 1, "one of the two tunes plays")
	harness.run_steps(5)
	runner.assert_true(not screen.has_left, "the screen waits for the tune")
	harness.stop_tune()
	harness.run_steps(1)
	runner.assert_true(screen.has_left, "it leaves when picture and tune are done")

func _test_skip(runner: Node, harness: Harness) -> void:
	harness.enter_at_stop()
	var touched = harness.screen()
	touched.build_pad(true)
	harness.finish()
	harness.stand()
	harness.run_steps(3)
	harness.touch(0, Vector2(RrsWorldPad.RECTS[RrsWorldPad.UP].get_center()), true)
	harness.run_steps(1)
	runner.assert_true(touched.has_left, "a touch button skips the tune too")
	for use_click in [false, true]:
		harness.enter_at_stop()
		var screen = harness.screen()
		harness.finish()
		if use_click:
			harness.click(Vector2(320, 240))
		else:
			harness.send(KEY_ENTER)
		harness.stand()
		harness.run_steps(3)
		runner.assert_true(not screen.has_left, "an early key or click does not skip")
		harness.send(KEY_CTRL)
		harness.run_steps(1)
		runner.assert_true(not screen.has_left, "a modifier alone does not skip")
		if use_click:
			harness.click(Vector2(320, 240))
		else:
			harness.send(KEY_ENTER)
		harness.run_steps(1)
		runner.assert_true(screen.has_left, "a key or click skips the tune once the picture stands")

func _test_quit_during_tune(runner: Node, harness: Harness) -> void:
	harness.enter_at_stop()
	var screen = harness.screen()
	harness.finish()
	harness.stand()
	harness.press_and_tick(KEY_ESCAPE)
	harness.run_steps(5)
	runner.assert_true(not screen.has_left, "the question holds the screen")
	harness.press_and_tick(KEY_N)
	harness.run_steps(1)
	runner.assert_true(screen.has_left, "a tune cut off by the question counts as over")

func _test_results(runner: Node, harness: Harness) -> void:
	for kind in [RrsRunwayEnding.Kind.FINISHED, RrsRunwayEnding.Kind.FALL]:
		harness.enter_at_stop()
		var screen = harness.screen()
		var record: Dictionary = harness.module.session.record()
		var place = int(record.place)
		harness.run_steps(RunwayTests.FIRST_OBJECT_STEP)
		harness.hit_with(RrsRunwayObject.Kind.FITTING)
		harness.run_steps(RrsRunwayCourse.LAST_BURST_EVENT)
		if kind == RrsRunwayEnding.Kind.FALL:
			harness.hit_with(RrsRunwayObject.Kind.FALL)
		else:
			harness.finish()
		runner.assert_eq(screen.ending.kind, kind, "ending %d" % kind)
		harness.stand()
		harness.stop_tune()
		var possible = screen.course.possible()
		harness.run_steps(1)
		runner.assert_eq([record.points_earned, record.points_possible], [RrsRunwayCourse.SHAPE_POINTS, possible], "the result of ending %d is stored" % kind)
		runner.assert_eq(record.activity_points, RrsRunwayCourse.SHAPE_POINTS, "activity points of ending %d" % kind)
		runner.assert_eq(record.bonus_points, RrsRunwayRules.bonus(RrsRunwayCourse.SHAPE_POINTS, possible), "bonus of ending %d" % kind)
		runner.assert_eq([record.runway, record.place > place], [RUN + 1, true], "ending %d advances" % kind)
		harness.step(5)
		runner.assert_eq(harness.base_script(), PROGRESS_PATH, "ending %d opens progress" % kind)

func _test_quit_mid_run(runner: Node, harness: Harness) -> void:
	harness.enter_at_stop()
	var record: Dictionary = harness.module.session.record()
	var place = int(record.place)
	harness.run_steps(RunwayTests.FIRST_OBJECT_STEP)
	harness.hit_with(RrsRunwayObject.Kind.FITTING)
	harness.run_steps(RrsRunwayCourse.LAST_BURST_EVENT)
	harness.press_and_tick(KEY_ESCAPE)
	harness.press_and_tick(KEY_Y)
	runner.assert_eq([record.points_earned, record.runway, record.place], [0, RUN, place], "quitting stores nothing")

func _test_music(runner: Node, harness: Harness) -> void:
	harness.enter_at_stop()
	var player = harness.host.use_music_player()
	var key = player.current_key()
	runner.assert_true(not key.is_empty() and player.seamless_loops, "music starts with the screen and loops")
	harness.send(KEY_M, true)
	runner.assert_true(not harness.module.session.music_enabled, "the switch turns it off")
	harness.send(KEY_M, true)
	runner.assert_true(harness.module.session.music_enabled, "and on again")
	harness.finish()
	harness.stand()
	runner.assert_eq(player.current_key(), key, "music goes on under the tune")
	harness.stop_tune()
	harness.run_steps(1)
	harness.step(5)
	runner.assert_true(player.current_key() != key, "music stops on leaving")

func _test_taps(runner: Node, harness: Harness) -> void:
	harness.enter_at_stop()
	var screen = harness.screen()
	harness.run_steps(2)
	harness.send(KEY_LEFT)
	harness.let_go(KEY_LEFT)
	harness.run_steps(2)
	runner.assert_eq(screen.runner.lane, 0, "a short tap moves one lane")
	harness.send(KEY_SPACE)
	harness.let_go(KEY_SPACE)
	harness.run_steps(1)
	runner.assert_true(screen.runner.is_airborne, "a short tap starts a jump")
	harness.run_steps(8)
	runner.assert_true(not screen.runner.is_airborne, "and only one")

func _test_touch(runner: Node, harness: Harness) -> void:
	harness.enter_at_stop()
	var screen = harness.screen()
	screen.build_pad(false)
	runner.assert_true(screen.pad_buttons.is_empty(), "no buttons without a touchscreen")
	screen.build_pad(true)
	runner.assert_eq(screen.pad_buttons.size(), 3, "three touch buttons")
	harness.run_steps(2)
	var right = Vector2(RrsWorldPad.RECTS[RrsWorldPad.RIGHT].get_center())
	var up = Vector2(RrsWorldPad.RECTS[RrsWorldPad.UP].get_center())
	harness.touch(0, right, true)
	harness.touch(1, up, true)
	harness.run_steps(1)
	runner.assert_eq([screen.runner.lane, screen.runner.is_airborne], [2, true], "two buttons at once")
	harness.touch(0, right, false)
	harness.touch(1, up, false)
	harness.press_and_tick(KEY_ESCAPE)
	runner.assert_true(screen.pad_buttons.all(func(button): return not button.visible), "the buttons are gone under the question")
	harness.press_and_tick(KEY_N)
	runner.assert_true(screen.pad_buttons.all(func(button): return button.visible), "and come back")
