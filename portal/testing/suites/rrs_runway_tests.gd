extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrs_runway/"
const PACK_PATH = "res://retail/rrs.tlczip"
const PLAYER = "Runway Tester"
const SEED = 3700
const STEP_LIMIT = 60
const FIRST_OBJECT_STEP = 14
const STORED_PAST_END = 12

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrsModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrsRunwayScreen:
		return module.flow.base_screen() as RrsRunwayScreen

	func enter_run(run_index: int) -> void:
		var session = module.session
		for player_name in session.profile_names():
			session.delete_profile(player_name)
		session.add_player(PLAYER)
		session.world_opened()
		session.record().runway = run_index
		session.random.seed = SEED + run_index
		module.replace_screen("runway")
		step()
		screen().step_timer.restart()
		host.clock.advanced.emit(1)

	func run_steps(count: int) -> void:
		var period = screen().step_timer.period_milliseconds
		for ii in count:
			host.clock.advanced.emit(period)

	func played(sound_key: String) -> bool:
		return module.sound_handles.has(sound_key)

	func place(slot: int, kind: RrsRunwayObject.Kind, lane: int, event: int) -> RrsRunwayObject:
		var object = RrsRunwayObject.new(kind, RrsRunwayDeck.FALL_PICTURE if kind == RrsRunwayObject.Kind.FALL else 0, lane)
		object.event = event
		screen().course.slots[slot] = object
		return object

	func hit_with(kind: RrsRunwayObject.Kind) -> void:
		screen().course.slots.fill(null)
		place(0, kind, screen().runner.lane, RrsRunwayCourse.HIT_EVENT - 1)
		run_steps(1)

	func send(keycode: Key, control: bool = false) -> void:
		var event = EngineTestSupport.key_press(keycode)
		event.ctrl_pressed = control
		module.flow.handle_input(event)

	func press_and_tick(keycode: Key) -> void:
		send(keycode)
		step()

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrs", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrsAssets.NATIVE_SIZE)
	harness.module = RrsModule.new()
	harness.start_module()
	_test_entry(runner, harness)
	_test_layout_and_road(runner, harness)
	_test_objects(runner, harness)
	_test_outcomes(runner, harness)
	_test_endings(runner, harness)
	_test_input_and_quit(runner, harness)
	_test_leaving(runner, harness)
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _corner(actor: TlcActor) -> Vector2i:
	return actor.drawn_cels.back().position

func _test_entry(runner: Node, harness: Harness) -> void:
	var table: Dictionary = harness.module.words().table(RrsAssets.TABLE_RUNWAY)
	for run_index in [0, 4, 8, STORED_PAST_END]:
		harness.enter_run(run_index)
		var screen = harness.screen()
		var expected_run = 0 if run_index == STORED_PAST_END else run_index
		var part: Dictionary = table.parts[RrsRunwayRules.part_of(expected_run)]
		runner.assert_eq(screen.run, expected_run, "run %d opens" % run_index)
		runner.assert_eq(int(harness.module.session.record().runway), expected_run, "the run is stored")
		runner.assert_eq(screen.stage.background_key, str(part.background), "backdrop of run %d" % run_index)
		runner.assert_eq(screen.stage.palette_key, str(part.palette), "palette of run %d" % run_index)
		runner.assert_eq(screen.board.roads[0][0].sheet.key, str(part.road), "road of run %d" % run_index)
		runner.assert_eq(harness.host.use_music_player().current_key(), str(part.music), "music of run %d" % run_index)

func _test_layout_and_road(runner: Node, harness: Harness) -> void:
	harness.enter_run(0)
	var screen = harness.screen()
	runner.assert_eq(_corner(screen.figure.actor), RrsAssets.RUNWAY_SAM_CORNER, "Sam starts in the middle lane")
	runner.assert_eq(screen.board.lives.map(func(life): return _corner(life).x), [110, 60, 10], "three lives")
	runner.assert_true(screen.board.lives.all(func(life): return life.visible), "all lives show")
	runner.assert_eq(screen.score_plate.value, 0, "the plate starts at 0")
	runner.assert_true(screen.board.roads.all(func(halves): return halves.all(func(half): return not half.visible)), "no road before the first step")
	for step_index in FIRST_OBJECT_STEP - 1:
		harness.run_steps(1)
		var event_index = step_index % RrsAssets.RUNWAY_ROAD_EVENT_COUNT
		for ii in screen.board.roads.size():
			runner.assert_eq(screen.board.roads[ii][0].visible, ii <= event_index, "road pair %d at step %d" % [ii, step_index + 1])
			runner.assert_eq(screen.board.roads[ii][1].visible, ii <= event_index, "mirrored road pair %d at step %d" % [ii, step_index + 1])
		runner.assert_true(screen.board.objects.all(func(actor): return not actor.visible), "no object at step %d" % (step_index + 1))
	var right: TlcActor = screen.board.roads[0][1]
	var cel: Dictionary = right.drawn_cels.back()
	runner.assert_true(right.mirrored, "the right road is mirrored")
	runner.assert_eq(cel.position.x + right.sheet.cel_size(cel.cel).x, RrsRunwayRules.SCREEN_WIDTH, "the right road ends at the right edge")
	harness.run_steps(1)
	runner.assert_eq(screen.board.objects.filter(func(actor): return actor.visible).size(), 1, "the first object starts on step 14")

func _test_objects(runner: Node, harness: Harness) -> void:
	harness.enter_run(0)
	var screen = harness.screen()
	var slots: Array[RrsRunwayObject] = [RrsRunwayObject.new(RrsRunwayObject.Kind.FITTING, 0, 0), RrsRunwayObject.new(RrsRunwayObject.Kind.FITTING, 0, 2), RrsRunwayObject.new(RrsRunwayObject.Kind.FALL, RrsRunwayDeck.FALL_PICTURE, 1), null]
	for event_index in [1, 19, 20, 32]:
		for object in slots:
			if object != null:
				object.event = event_index
		screen.board.show_objects(slots)
		var left = screen.board.object_rectangle(0)
		var right = screen.board.object_rectangle(1)
		runner.assert_eq(right, Rect2i(Vector2i(RrsRunwayRules.mirrored_x(left.position.x, left.size.x), left.position.y), left.size), "the right lane mirrors the left at event %d" % event_index)
		runner.assert_eq(screen.board.objects[1].sheet.key, screen.board.objects[0].sheet.key, "the right lane shows the left sheet")
		runner.assert_eq(screen.board.objects[0].layer > screen.figure.actor.layer, event_index <= 19, "in front of Sam at event %d" % event_index)
		runner.assert_true(screen.board.objects[2].layer < screen.figure.actor.layer, "a fall is behind Sam at event %d" % event_index)
	slots[0].event = 19
	screen.board.show_objects(slots)
	var before = screen.board.object_rectangle(0)
	slots[0].event = 20
	slots[0].burst_event = 1
	screen.board.show_objects(slots)
	runner.assert_true(not screen.board.objects[0].visible and screen.board.bursts[0].visible, "the burst replaces the object")
	runner.assert_eq(_corner(screen.board.bursts[0]), before.position + before.size / 2 - RrsAssets.RUNWAY_BURST_SHIFT, "the burst stands on event 19")

func _test_outcomes(runner: Node, harness: Harness) -> void:
	harness.enter_run(1)
	var screen = harness.screen()
	harness.run_steps(FIRST_OBJECT_STEP)
	harness.hit_with(RrsRunwayObject.Kind.FITTING)
	runner.assert_true(harness.played(RrsAssets.RUNWAY_HIT_SOUND), "a hit sounds at once")
	runner.assert_true(not harness.played(RrsAssets.RUNWAY_FITS_SOUND), "points wait for the burst")
	harness.run_steps(RrsRunwayCourse.LAST_BURST_EVENT)
	runner.assert_true(harness.played(RrsAssets.RUNWAY_FITS_SOUND), "a fitting shape sounds")
	runner.assert_eq(screen.score_plate.value, RrsRunwayCourse.SHAPE_POINTS, "a fitting shape adds 10")
	harness.hit_with(RrsRunwayObject.Kind.WRONG)
	harness.run_steps(RrsRunwayCourse.LAST_BURST_EVENT)
	runner.assert_true(harness.played(RrsAssets.RUNWAY_LIFE_SOUND), "a wrong shape takes a life aloud")
	runner.assert_eq(screen.board.lives.map(func(life): return life.visible), [false, true, true], "the right life goes first")
	harness.run_steps(3)
	runner.assert_true(harness.played(RrsAssets.RUNWAY_STUMBLE_SOUND), "Sam stumbles at his next stumble picture")

func _test_endings(runner: Node, harness: Harness) -> void:
	harness.enter_run(1)
	var screen = harness.screen()
	harness.run_steps(FIRST_OBJECT_STEP)
	for ii in RrsRunwayCourse.LIFE_COUNT:
		harness.hit_with(RrsRunwayObject.Kind.WRONG)
		harness.run_steps(RrsRunwayCourse.LAST_BURST_EVENT)
	runner.assert_true(screen.ending != null and screen.ending.kind == RrsRunwayEnding.Kind.OUT_OF_LIVES, "the third wrong shape ends the run")
	runner.assert_true(harness.played(RrsAssets.RUNWAY_OUT_OF_LIVES_SOUND), "out of lives sounds")
	runner.assert_true(not harness.played(RrsAssets.RUNWAY_LIFE_SOUND), "the last life goes silently")
	for lane in RrsRunwayDeck.LANE_COUNT:
		harness.enter_run(1)
		screen = harness.screen()
		harness.run_steps(FIRST_OBJECT_STEP)
		screen.runner.lane = lane
		screen.course.slots.fill(null)
		harness.place(0, RrsRunwayObject.Kind.FALL, lane, RrsRunwayCourse.HIT_EVENT - 1)
		var other = harness.place(1, RrsRunwayObject.Kind.FITTING, lane, 5)
		harness.run_steps(1)
		var corner = RrsAssets.RUNWAY_SAM_CORNER + Vector2i((lane - 1) * RrsAssets.RUNWAY_LANE_WIDTH, 0)
		runner.assert_eq(screen.figure.actor.base_position, corner, "Sam stays in lane %d" % lane)
		var lines: Array = screen.fall_lines.filter(func(line): return harness.played(str(line)))
		runner.assert_eq(lines.size(), 1, "one fall line in lane %d" % lane)
		var road_event = screen.road_event
		var other_event = other.event
		harness.run_steps(2)
		runner.assert_eq(screen.figure.actor.sheet.key, RrsAssets.RUNWAY_FALL_SHEET, "the fall takes Sam's place")
		runner.assert_eq(screen.figure.actor.base_position, corner, "the fall starts where Sam was in lane %d" % lane)
		runner.assert_eq(screen.road_event, road_event, "the road stands still")
		runner.assert_eq(other.event, other_event, "the other objects stand still")
		runner.assert_true(screen.board.objects[1].visible, "the other objects stay in sight")

func _test_input_and_quit(runner: Node, harness: Harness) -> void:
	harness.enter_run(1)
	var screen = harness.screen()
	harness.run_steps(FIRST_OBJECT_STEP)
	var road_event = screen.road_event
	var runner_event = screen.runner.event
	harness.press_and_tick(KEY_ESCAPE)
	runner.assert_true(harness.module.flow.top_screen() is RrsQuitQuestion, "Escape asks")
	road_event = screen.road_event
	runner_event = screen.runner.event
	harness.run_steps(10)
	runner.assert_eq([screen.road_event, screen.runner.event], [road_event, runner_event], "nothing moves under the question")
	harness.press_and_tick(KEY_N)
	harness.run_steps(1)
	runner.assert_true(screen.road_event != road_event and harness.screen() == screen, "the run goes on where it stood")
	harness.hit_with(RrsRunwayObject.Kind.FALL)
	for keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_SPACE, KEY_TAB, KEY_F1, KEY_ENTER]:
		harness.send(keycode)
	harness.send(KEY_P, true)
	harness.click(Vector2(320, 240))
	runner.assert_true(not harness.module.has_pending_change() and harness.module.flow.overlays().is_empty(), "nothing answers while Sam falls")
	runner.assert_eq(screen.runner.lane, 1, "Sam is not steered")
	harness.press_and_tick(KEY_ESCAPE)
	runner.assert_true(harness.module.flow.top_screen() is RrsQuitQuestion, "Escape asks while Sam falls")
	harness.press_and_tick(KEY_N)
	harness.module.handle_back()
	harness.step()
	runner.assert_true(harness.module.flow.top_screen() is RrsQuitQuestion, "back asks while Sam falls")
	harness.press_and_tick(KEY_N)

func _test_leaving(runner: Node, harness: Harness) -> void:
	harness.enter_run(1)
	var screen = harness.screen()
	harness.run_steps(FIRST_OBJECT_STEP)
	harness.hit_with(RrsRunwayObject.Kind.FALL)
	var period = screen.step_timer.period_milliseconds
	var progress_path = "res://game/rrs/screen/rrs_progress_screen.gd"
	var visits = harness.screens.count(progress_path)
	var steps = 0
	while not screen.has_left and steps < STEP_LIMIT:
		harness.host.clock.advanced.emit(period)
		steps += 1
	runner.assert_eq(steps, 7, "a fall leaves 7 steps after the end of the run")
	harness.send(KEY_ESCAPE)
	harness.click(Vector2(320, 240))
	harness.host.clock.advanced.emit(period)
	harness.step(5)
	runner.assert_eq(harness.base_script(), progress_path, "the run goes to progress")
	runner.assert_true(harness.module.flow.overlays().is_empty(), "input after leaving does nothing")
	runner.assert_eq(harness.screens.count(progress_path), visits + 1, "the screen leaves once")
