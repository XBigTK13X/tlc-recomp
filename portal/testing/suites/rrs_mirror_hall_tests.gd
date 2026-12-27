extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrs_mirror_hall/"
const PACK_PATH = "res://retail/rrs.tlczip"
const PLAYER = "Hall Tester"
const SEED = 3210
const STEP_MILLISECONDS = 84
const STEP_LIMIT = 600
const IDLE_MILLISECONDS = 60000
const VISITOR_POINT = Vector2(130, 210)
const CLOSED_DOOR_POINT = Vector2(460, 250)
const EMPTY_POINT = Vector2(300, 50)
const PLAIN_CLICKS = 10
const PLAIN_TURNS = "mirror_hall_plain_line"
const SAM_CORNER = Vector2i(240, 300)

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrsModule
	var table: Dictionary = {}

	func _module() -> TlcShellModule:
		return module

	func hall() -> RrsMirrorHallScreen:
		return module.flow.base_screen() as RrsMirrorHallScreen

	func queue() -> RrsLineQueue:
		return hall().talker.line_queue

	func run_milliseconds(milliseconds: int) -> void:
		for ii in ceili(milliseconds / float(STEP_MILLISECONDS)):
			host.clock.advanced.emit(STEP_MILLISECONDS)

	func run_until(condition: Callable) -> bool:
		for ii in STEP_LIMIT:
			if condition.call():
				return true
			host.clock.advanced.emit(STEP_MILLISECONDS)
		return condition.call()

	func hear_lines() -> Array:
		var heard: Array = []
		for ii in STEP_LIMIT:
			if not queue().is_running():
				break
			if queue().current_key != "":
				heard.append(queue().current_key)
				host.sound_pool.stop(queue().current_handle)
			host.clock.advanced.emit(STEP_MILLISECONDS)
		return heard

	func sounds_of(steps: Array) -> Array:
		return steps.filter(func(entry): return entry.has("sound")).map(func(entry): return entry.sound)

	func is_among(heard: Array, field: String) -> bool:
		return table[field].any(func(steps): return sounds_of(steps) == heard)

	func play_music_key() -> String:
		var player = host.use_music_player()
		return "" if player.is_paused() else player.current_key()

	func enter(finished: bool = false, has_round: bool = false, level: int = 0) -> void:
		var session = module.session
		for player_name in session.profile_names():
			session.delete_profile(player_name)
		session.add_player(PLAYER)
		session.world_opened()
		session.record().mirror = level
		session.random.seed = SEED + level
		if finished:
			session.mark_finished()
		if has_round:
			session.unfinished["mirror"] = true
		open_hall()

	func open_hall() -> void:
		module.replace_screen("mirror_hall")
		step(2)

	func on_board() -> bool:
		return module.flow.base_screen() is RrsMirrorScreen

	func wait_idle() -> void:
		run_milliseconds(IDLE_MILLISECONDS)

func run(runner: Node) -> void:
	_test_rules(runner)
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrs", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrsAssets.NATIVE_SIZE)
	harness.module = RrsModule.new()
	harness.start_module()
	harness.table = harness.module.words().table(RrsAssets.TABLE_MIRROR_HALL)
	_test_introduction(runner, harness)
	_test_entry_rows(runner, harness)
	_test_sam_and_mouths(runner, harness)
	_test_visitor_clicks(runner, harness)
	_test_doors(runner, harness)
	_test_interrupts(runner, harness)
	_test_reminders(runner, harness)
	_test_music(runner, harness)
	_test_overlays(runner, harness)
	_test_round_trip(runner, harness)
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_rules(runner: Node) -> void:
	var rows = [[false, false], [false, true], [true, true], [true, false]]
	var openings = [RrsMirrorHallRules.Opening.INTRODUCTION, RrsMirrorHallRules.Opening.SILENT, RrsMirrorHallRules.Opening.SILENT, RrsMirrorHallRules.Opening.PRAISE]
	var answers = [[false, false, true, false, false], [true, false, true, false, false], [true, true, true, false, true], [true, true, false, true, true]]
	for ii in rows.size():
		var finished: bool = rows[ii][0]
		var has_round: bool = rows[ii][1]
		runner.assert_eq(RrsMirrorHallRules.opening(finished, has_round), openings[ii], "row %d opening" % (ii + 1))
		var given = [RrsMirrorHallRules.visitor_waits(finished, has_round), RrsMirrorHallRules.door_is_open(finished), RrsMirrorHallRules.board_is_open(finished, has_round), RrsMirrorHallRules.dismisses_visitor(finished, has_round), RrsMirrorHallRules.enter_leaves(finished)]
		runner.assert_eq(given, answers[ii], "row %d visitor, door, board, dismissal, and Enter" % (ii + 1))
	runner.assert_eq(RrsRoomTalker.next_different(3, 3, 4), 0, "3 after 3 gives 0")
	runner.assert_eq(RrsRoomTalker.next_different(-1, 2, 4), 2, "with no previous line the draw counts")
	for previous in 4:
		for drawn in 4:
			runner.assert_true(RrsRoomTalker.next_different(previous, drawn, 4) != previous, "never the previous line")

func _test_introduction(runner: Node, harness: Harness) -> void:
	for level in [0, 5, 11]:
		harness.enter(false, false, level)
		var hall = harness.hall()
		runner.assert_true(hall != null and hall.hall_composition.key == RrsAssets.MIRROR_HALL_COMPOSITION, "a new stop shows the closed door")
		if hall == null:
			return
		runner.assert_true(hall.visitor.state == RrsWorldVisitor.State.ABSENT and hall.visitor.waiting.drawn_cels.is_empty(), "the visitor is away")
		harness.run_milliseconds(STEP_MILLISECONDS)
		runner.assert_true(harness.module.sound_handles.has(RrsAssets.VISITOR_ARRIVE_SOUND) and harness.queue().current_key == "", "the arrival comes before the first line")
		var early = harness.run_until(func(): return harness.queue().current_key != "" or hall.visitor.state == RrsWorldVisitor.State.WAITING)
		runner.assert_true(early and hall.visitor.state == RrsWorldVisitor.State.WAITING, "no line is heard before the visitor stands")
		runner.assert_eq(harness.hear_lines(), harness.sounds_of(harness.table.introductions[level]), "level %d introduction" % level)

func _test_entry_rows(runner: Node, harness: Harness) -> void:
	for finished in [false, true]:
		harness.enter(finished, true)
		var hall = harness.hall()
		var key = RrsAssets.MIRROR_HALL_FINISHED_COMPOSITION if finished else RrsAssets.MIRROR_HALL_COMPOSITION
		runner.assert_eq(hall.hall_composition.key, key, "an open round shows the composition of its row")
		harness.run_milliseconds(2000)
		runner.assert_true(hall.visitor.state == RrsWorldVisitor.State.WAITING and not harness.queue().is_running(), "the visitor is there and silent")
	harness.enter(true)
	harness.run_milliseconds(STEP_MILLISECONDS)
	var heard = harness.hear_lines()
	runner.assert_true(harness.is_among(heard, "praise"), "finishing is praised")
	runner.assert_eq(harness.hall().visitor.state, RrsWorldVisitor.State.ABSENT, "the visitor leaves after praise and stays away")
	runner.assert_true(harness.module.sound_handles.has(RrsAssets.VISITOR_LEAVE_SOUND), "with the leaving sound")

func _test_sam_and_mouths(runner: Node, harness: Harness) -> void:
	harness.enter(false, true)
	var hall = harness.hall()
	runner.assert_true(hall.sam.position == SAM_CORNER and hall.sam.facing_left and hall.sam.body.mirrored, "Sam stands mirrored at his corner")
	runner.assert_true(hall.sam.body.layer > hall.visitor.waiting.layer, "Sam is in front")
	for keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		harness.press(keycode)
		harness.run_milliseconds(500)
	runner.assert_true(hall.sam.position == SAM_CORNER and hall.sam.is_ready(), "no arrow moves Sam")
	harness.click(Vector2(hall.sam.bounds().get_center()))
	runner.assert_true(harness.run_until(func(): return harness.queue().lips.is_running()), "Sam's line has a mouth")
	runner.assert_true(harness.queue().is_talking(hall.sam.head), "the mouth is Sam's")
	runner.assert_true(harness.is_among(harness.hear_lines(), "sam_lines"), "a click on Sam plays a Sam list")
	harness.click(CLOSED_DOOR_POINT)
	runner.assert_true(harness.run_until(func(): return harness.queue().lips.is_running()), "a door line has a mouth")
	runner.assert_true(harness.queue().is_talking(hall.visitor.waiting), "the mouth is the visitor's")

func _test_visitor_clicks(runner: Node, harness: Harness) -> void:
	for waits in [0, STEP_MILLISECONDS, 1500]:
		harness.enter()
		harness.run_milliseconds(waits)
		harness.click(VISITOR_POINT)
		harness.click(VISITOR_POINT)
		harness.step(2)
		runner.assert_true(harness.on_board(), "the visitor's place opens the board after %d ms" % waits)
	harness.enter(true, true)
	harness.click(VISITOR_POINT)
	runner.assert_true(not harness.module.session.unfinished.has("mirror"), "the old round is dropped")
	harness.step(2)
	runner.assert_true(harness.on_board(), "an open round can be played again")
	harness.enter(true, true)
	var order = int(harness.module.session.record().get("play_order_position", 0))
	harness.press(KEY_ENTER)
	harness.step(2)
	runner.assert_true(harness.module.flow.base_screen() is RrsTransitionScreen, "Enter leaves with the door open")
	harness.enter(true)
	var plain: Array = harness.module.words().table(RrsAssets.TABLE_ROOM_SPEECH).already_finished.sounds
	var previous = ""
	for ii in PLAIN_CLICKS:
		harness.click(VISITOR_POINT)
		var key = harness.queue().current_key
		runner.assert_true(plain.has(key) and key != previous, "one of the four lines, never twice running")
		runner.assert_true(not harness.queue().lips.is_running(), "a plain line has no mouth")
		previous = key
	harness.step(2)
	runner.assert_true(harness.hall() != null, "no board after all three answers")
	runner.assert_true(harness.module.session.line_turns.has(PLAIN_TURNS) and order >= 0, "the last plain line is kept")

func _test_doors(runner: Node, harness: Harness) -> void:
	harness.enter()
	harness.click(CLOSED_DOOR_POINT)
	runner.assert_true(harness.is_among(harness.hear_lines(), "door_lines"), "the closed door plays a door list")
	harness.step(2)
	runner.assert_true(harness.hall() != null, "the closed door does not leave")
	harness.enter(true)
	var session = harness.module.session
	var expected = session.record().duplicate(true)
	RrsProgress.advance(expected, harness.module.words().play_order())
	harness.click(CLOSED_DOOR_POINT)
	harness.click(CLOSED_DOOR_POINT)
	runner.assert_eq(session.record(), expected, "the open door advances once")
	harness.step(2)
	var transition = harness.module.flow.base_screen() as RrsTransitionScreen
	runner.assert_true(transition != null and transition.destination == RrsModule.PROGRESS_SCREEN, "and leaves for progress through the transition")

func _test_interrupts(runner: Node, harness: Harness) -> void:
	harness.enter()
	harness.run_until(func(): return harness.queue().current_key != "")
	var key = harness.queue().current_key
	harness.click(EMPTY_POINT)
	harness.run_milliseconds(3000)
	runner.assert_true(not harness.queue().is_running() and not harness.module.sound_handles.has(key), "a click on nothing stops the line for good")
	for keycode in [KEY_F1, KEY_SPACE, KEY_LEFT]:
		harness.click(CLOSED_DOOR_POINT)
		harness.press(keycode)
		runner.assert_true(not harness.queue().is_running(), "the key only stops the line")
	runner.assert_eq(harness.hall().visitor.state, RrsWorldVisitor.State.WAITING, "no dismissal before finishing")
	for finished in [false, true]:
		harness.enter(finished, true)
		harness.press(KEY_F1)
		harness.click(EMPTY_POINT)
		runner.assert_eq(harness.hall().visitor.state, RrsWorldVisitor.State.WAITING, "no dismissal with an open round")
	for input in ["click", "key"]:
		harness.enter(true)
		if input == "click":
			harness.click(EMPTY_POINT)
		else:
			harness.press(KEY_SPACE)
		runner.assert_eq(harness.hall().visitor.state, RrsWorldVisitor.State.LEAVING, "a %s sends the visitor away" % input)
	harness.click(Vector2(harness.hall().sam.bounds().get_center()))
	harness.run_milliseconds(STEP_MILLISECONDS)
	runner.assert_true(harness.queue().current_key != "" and harness.hall().visitor.state == RrsWorldVisitor.State.LEAVING, "Sam answers while the visitor leaves")

func _test_reminders(runner: Node, harness: Harness) -> void:
	harness.module.session.line_turns.erase("mirror_hall_reminder")
	harness.enter(false, true)
	var reminders: Array = harness.table.reminders.map(harness.sounds_of)
	harness.run_milliseconds(IDLE_MILLISECONDS - 1000)
	runner.assert_true(not harness.queue().is_running(), "no reminder before the idle time")
	harness.run_milliseconds(1000)
	runner.assert_eq(harness.hear_lines(), reminders[0], "the first reminder")
	harness.wait_idle()
	runner.assert_eq(harness.hear_lines(), reminders[1], "the second reminder")
	harness.wait_idle()
	runner.assert_eq(harness.hear_lines(), reminders[0], "the first again")
	harness.open_hall()
	harness.wait_idle()
	runner.assert_eq(harness.hear_lines(), reminders[1], "the turn goes on after coming back")
	harness.enter(true)
	harness.click(EMPTY_POINT)
	harness.run_until(func(): return harness.hall().visitor.state == RrsWorldVisitor.State.ABSENT)
	harness.wait_idle()
	runner.assert_eq(harness.hear_lines(), reminders[0], "a reminder after finishing")
	runner.assert_eq(harness.hall().visitor.state, RrsWorldVisitor.State.WAITING, "the visitor arrives for it and stays")

func _test_music(runner: Node, harness: Harness) -> void:
	harness.enter()
	harness.run_milliseconds(STEP_MILLISECONDS)
	runner.assert_eq(harness.play_music_key(), "", "no music during the introduction")
	harness.hear_lines()
	harness.run_milliseconds(200)
	runner.assert_eq(harness.play_music_key(), harness.table.music, "music after the introduction")
	harness.click(CLOSED_DOOR_POINT)
	runner.assert_eq(harness.play_music_key(), harness.table.music, "music goes on under a line")
	harness.enter(false, true)
	harness.run_milliseconds(STEP_MILLISECONDS)
	runner.assert_eq(harness.play_music_key(), harness.table.music, "music at once with an open round")
	harness.click(VISITOR_POINT)
	harness.step(2)
	runner.assert_eq(harness.play_music_key(), "", "no music on the board")
	harness.module.session.set_music_enabled(false)
	harness.enter(false, true)
	harness.run_milliseconds(STEP_MILLISECONDS)
	runner.assert_eq(harness.play_music_key(), "", "no music with the setting off")
	harness.module.session.set_music_enabled(true)

func _test_overlays(runner: Node, harness: Harness) -> void:
	var options = EngineTestSupport.key_press(KEY_P)
	options.ctrl_pressed = true
	for way in ["escape", "back", "options", "bezel"]:
		harness.enter(true)
		if way == "escape":
			harness.press(KEY_ESCAPE)
		elif way == "back":
			harness.module.handle_back()
		elif way == "options":
			harness.module.flow.handle_input(options)
		else:
			harness.press(KEY_TAB)
		harness.step(2)
		var top = harness.module.flow.top_screen()
		var opened = top is RrsOptions if way == "options" else (top is RrsBezel if way == "bezel" else top is RrsQuitQuestion)
		runner.assert_true(opened, "%s opens its board" % way)
		var sound_count = harness.module.sound_handles.size()
		harness.wait_idle()
		runner.assert_true(not harness.queue().is_running() and harness.module.sound_handles.size() == sound_count, "the hall stands still under %s" % way)
		harness.module.close_overlay()
		harness.step(2)
		var state = harness.hall().visitor.state
		runner.assert_eq(state == RrsWorldVisitor.State.WAITING, way == "bezel", "only the bezel keeps the visitor, %s" % way)
	harness.enter(true)
	var session = harness.module.session
	var stored = session.record().duplicate(true)
	harness.module.replace_screen("sign_in")
	harness.step(2)
	runner.assert_eq(session.record(), stored, "changing the player keeps the finished stop")

func _test_round_trip(runner: Node, harness: Harness) -> void:
	harness.enter()
	var session = harness.module.session
	harness.click(VISITOR_POINT)
	harness.step(2)
	var board = harness.module.flow.base_screen() as RrsMirrorScreen
	var left = RrsMirrorRules.is_left(board.round_state.section(), int(board.level_row.right_count))
	harness.press(KEY_SPACE)
	harness.press(KEY_LEFT if left else KEY_RIGHT)
	harness.run_until(func(): return board.state != RrsMirrorScreen.State.PRESSING)
	harness.finish_voices()
	harness.run_milliseconds(STEP_MILLISECONDS)
	harness.click(Vector2(20, 240))
	harness.step(2)
	var hall = harness.hall()
	runner.assert_true(hall != null and hall.hall_composition.key == RrsAssets.MIRROR_HALL_FINISHED_COMPOSITION, "one answer opens the door")
	if hall == null:
		return
	runner.assert_true(hall.visitor.state == RrsWorldVisitor.State.WAITING and session.unfinished.has("mirror"), "with the visitor there and the round open")
	harness.click(VISITOR_POINT)
	harness.step(2)
	board = harness.module.flow.base_screen() as RrsMirrorScreen
	runner.assert_eq([board.round_state.earned, board.round_state.answers_given, board.round_state.sections.size()], [0, 0, 3], "three new sentences and no points")
