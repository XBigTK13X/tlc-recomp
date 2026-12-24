extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const State = RrfBoardMeasureScreen.State

const SAVE_DIRECTORY = "user://test_rrf_board_measure/"
const PACK_PATH = "res://retail/rrf.tlczip"
const PLAYER_NAME = "Amy"
const SCREEN_NAME = "board_measure"
const SEED = 47
const TICK_LIMIT = 900
const CHANGE_TICKS = 3
const DEAL_LIMIT = 200
const BACKGROUND_POINT = Vector2(420, 40)

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrfBoardMeasureScreen:
		return module.flow.base_screen() as RrfBoardMeasureScreen

	func state() -> RrfBoardMeasureScreen.State:
		return screen().state

	func rules() -> RrfBoardMeasureRules:
		return screen().rules

	func rack() -> RrfBoardMeasureRack:
		return screen().rack

	func talk() -> RrfBoardMeasureTalk:
		return screen().talk

	func effects() -> Array[String]:
		return screen().effects

	func speak_until(condition: Callable) -> bool:
		for ii in TICK_LIMIT:
			if condition.call():
				return true
			finish_voices([screen().music_handle])
			step()
		return false

	func wait() -> bool:
		return speak_until(func(): return state() == State.WAITING)

	func arrive(is_cut: bool = true) -> void:
		module.replace_screen(SCREEN_NAME)
		step(CHANGE_TICKS)
		if is_cut:
			key(KEY_SPACE)

	func key(keycode: Key) -> void:
		module.flow.handle_input(EngineTestSupport.key_press(keycode))

	func point_of(spot: String) -> Vector2:
		return Vector2(screen().hotspots.spot_rect(spot).get_center())

	func click_spot(spot: String) -> void:
		click(point_of(spot))

	func move(point: Vector2) -> void:
		var motion = InputEventMouseMotion.new()
		motion.position = point
		module.flow.handle_input(motion)

	func block_spot() -> String:
		return "block_" + str(rules().unit())

	func slot_of(asked: bool) -> int:
		var slot = 0
		while rules().boards()[slot].is_asked != asked or rules().boards()[slot].is_gone:
			slot += 1
		return slot

	func measure(slot: int) -> void:
		click_spot(block_spot())
		while not rules().is_covered(slot):
			click_spot("rack_" + str(slot))
		click_spot(block_spot())

	func deliver(slot: int) -> void:
		measure(slot)
		click_spot("rack_" + str(slot))
		click_spot("building")

	func build() -> void:
		wait()
		deliver(slot_of(true))
		wait()

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	for test_name in [
		"_test_layout", "_test_drawn_boards", "_test_order", "_test_blocks", "_test_stacking", "_test_carried_board",
		"_test_unmeasured", "_test_wrong", "_test_right", "_test_projects", "_test_levels", "_test_cursors",
		"_test_exits", "_test_keys", "_test_touch",
	]:
		var harness = _open(runner)
		call(test_name, runner, harness)
		harness.stop()

func _open(runner: Node) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrf", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrfAssets.NATIVE_SIZE)
	harness.module = RrfModule.new()
	harness.start_module()
	harness.module.random_pick.random.seed = SEED
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	harness.module.session.clear_first_visit(SCREEN_NAME)
	harness.module.session.mark_hour_shown(12)
	harness.arrive()
	return harness

func _project_cel(harness: Harness) -> int:
	return harness.screen().scene.project_actor.drawn_cels[0].cel

func _frame_cel(harness: Harness, project: int, frame: int) -> int:
	return harness.screen().stage.pack.sheet(RrfAssets.BOARD_MEASURE_PROJECT_SHEETS[project]).frame_front_cel(0, frame).code

func _test_layout(runner: Node, harness: Harness) -> void:
	var screen = harness.screen()
	var base = screen.layer_base
	runner.assert_true(screen.stage.palette_key == RrfAssets.BOARD_MEASURE_PALETTE and screen.stage.background_key == RrfAssets.BOARD_MEASURE_BACKGROUND, "palette and picture")
	runner.assert_true(screen.scene.project == 0 and _project_cel(harness) == _frame_cel(harness, 0, 0) and screen.scene.project_actor.layer == base + 4, "the first project with no board built in")
	for slot in 3:
		var actor = harness.rack().actors[slot]
		runner.assert_true(actor.base_position == Vector2i(50 + 80 * slot, 120) and actor.layer == base + 14 and harness.rack().images[slot].get_size() == Vector2i(70, 270), "board " + str(slot) + " in the rack")
	for unit in 3:
		var wall = screen.scene.wall_actors[unit]
		runner.assert_true(wall.visible and wall.layer == base + 17 + unit and wall.drawn_cels.size() == 1, "wall block " + str(unit))
	runner.assert_true(harness.talk().babs.pose >= 0 and harness.talk().rabbit.pose == 0, "Babs and Rabbit")
	runner.assert_true(harness.host.sound_pool.is_active(screen.music_handle) and RrfAssets.BOARD_MEASURE_MUSIC.has(screen.music_key), "the music plays")

func _opaque_row(image: Image, row: int) -> bool:
	return range(image.get_width()).any(func(column): return image.get_pixel(column, row).a > 0.0)

func _test_drawn_boards(runner: Node, harness: Harness) -> void:
	var seen: Dictionary = {}
	for ii in DEAL_LIMIT:
		harness.rules().deal(1 + ii % 3)
		harness.rack().show_boards(ii % 4)
		for slot in 3:
			var length = harness.rules().boards()[slot].length
			var image = harness.rack().images[slot]
			var first_row = 0
			while first_row < image.get_height() and not _opaque_row(image, first_row):
				first_row += 1
			if first_row != 270 - length or not _opaque_row(image, 269):
				runner.assert_true(false, "board of " + str(length) + " starts at row " + str(first_row))
				return
			seen[RrfBoardMeasureRules.has_long_end(length)] = true
	runner.assert_true(seen.size() == 2, "both ends stand on the bottom edge at their length")

func _test_order(runner: Node, harness: Harness) -> void:
	var requested = harness.talk().requested
	runner.assert_true(harness.state() == State.ORDERING and requested.size() >= 4, "the Order starts " + str(requested))
	harness.click_spot(harness.block_spot())
	harness.click_spot("rack_0")
	harness.key(KEY_SPACE)
	runner.assert_true(harness.state() == State.ORDERING and harness.effects().is_empty() and harness.talk().is_speaking(), "nothing cuts the Order")
	runner.assert_true(harness.screen().cursor_at(Vector2i(85, 250)) == RrfAssets.CursorNumber.ARROW and harness.screen().cursor_at(Vector2i(100, 450)) == 8, "only the strip has its cursor")
	runner.assert_true(harness.wait() and harness.talk().babs.pose == 0 and harness.talk().rabbit.pose == 0, "then waiting at rest")

func _test_blocks(runner: Node, harness: Harness) -> void:
	harness.wait()
	var scene = harness.screen().scene
	var unit = harness.rules().unit()
	var other = (unit + 1) % 3
	harness.move(harness.point_of(harness.block_spot()))
	runner.assert_true(scene.wall_frame(unit) == 1 and harness.screen().cursor_at(Vector2i(harness.point_of(harness.block_spot()))) == 3, "the asked block lights")
	harness.move(harness.point_of("block_" + str(other)))
	runner.assert_true(scene.wall_frame(unit) == 0 and scene.wall_frame(other) == 0 and harness.screen().cursor_at(Vector2i(harness.point_of("block_" + str(other)))) == 2, "no other does")
	harness.click_spot("block_" + str(other))
	runner.assert_true(harness.state() == State.SPEAKING and not harness.rules().has_block() and harness.effects().is_empty() and harness.talk().requested.size() > 0, "another block only has its name")
	harness.click_spot(harness.block_spot())
	var actor = harness.screen().hand.block_actors[unit]
	var size = actor.sheet.cel_size(actor.drawn_cels[0].cel)
	runner.assert_true(harness.effects() == [RrfAssets.BOARD_MEASURE_BLOCK_TAKEN_SOUND] and harness.rules().has_block() and harness.state() == State.SPEAKING, "the asked block is taken and named")
	runner.assert_true(not scene.wall_actors[unit].visible and harness.module.cursors.is_hidden, "off the wall, no cursor")
	runner.assert_true(Vector2i(actor.drawn_cels[0].position) == Vector2i(harness.point_of(harness.block_spot())) - size / 2 and actor.layer == harness.screen().layer_base + 50, "centered on the pointer")
	harness.click_spot("block_" + str(other))
	runner.assert_true(not harness.rules().has_block() and scene.wall_actors[unit].visible and not harness.module.cursors.is_hidden and harness.effects()[-1] == RrfAssets.BOARD_MEASURE_BLOCK_BACK_SOUND, "any wall block takes it back")

func _test_stacking(runner: Node, harness: Harness) -> void:
	harness.wait()
	var slot = harness.slot_of(true)
	var image = harness.rack().images[slot]
	var before = image.get_data()
	harness.click_spot(harness.block_spot())
	harness.click_spot("rack_" + str(slot))
	var board = harness.rules().boards()[slot]
	runner.assert_true(board.blocks == 1 and harness.rules().has_block() and harness.effects()[-1] == RrfAssets.BOARD_MEASURE_STACK_SOUND and harness.state() == State.WAITING, "one block stacked, the hand keeps it")
	var unit_length = harness.rules().unit_length()
	runner.assert_true(image.get_data() != before and _opaque_row(image, 270 - unit_length / 2), "the block is in the picture of the board")
	while not harness.rules().is_covered(slot):
		harness.click_spot("rack_" + str(slot))
	var blocks = board.blocks
	var sounds = harness.effects().size()
	harness.click_spot("rack_" + str(slot))
	runner.assert_true(board.blocks == blocks and harness.effects().size() == sounds, "nothing on a covered board")

func _test_carried_board(runner: Node, harness: Harness) -> void:
	harness.wait()
	harness.measure(1)
	harness.click_spot("rack_1")
	var actor = harness.rack().actors[1]
	var length = harness.rules().boards()[1].length
	runner.assert_true(harness.rules().carried_board() == 1 and harness.effects()[-1] == RrfAssets.BOARD_MEASURE_BOARD_TAKEN_SOUND and harness.module.cursors.is_hidden, "a board is taken")
	harness.move(BACKGROUND_POINT)
	runner.assert_true(actor.base_position == Vector2i(BACKGROUND_POINT) - Vector2i(35, 270 - length / 2) and actor.layer == harness.screen().layer_base + 50, "it follows the pointer")
	harness.click_spot(harness.block_spot())
	runner.assert_true(harness.rules().carried_board() == 1, "the wall does nothing")
	harness.click_spot("rack_2")
	runner.assert_true(harness.rules().carried_board() == -1 and actor.base_position == Vector2i(130, 120) and actor.layer == harness.screen().layer_base + 14 and harness.effects()[-1] == RrfAssets.BOARD_MEASURE_BOARD_DOWN_SOUND, "any slot puts it back into its own")
	runner.assert_true(harness.rules().boards()[1].blocks > 0 and not harness.module.cursors.is_hidden, "with its blocks")

func _test_unmeasured(runner: Node, harness: Harness) -> void:
	harness.wait()
	harness.click_spot("rack_0")
	harness.click_spot("building")
	runner.assert_true(harness.state() == State.SPEAKING and harness.rules().carried_board() == 0 and harness.screen().talk.requested[-1] in ["12186", "12187", "12188"], "not measured, still carried")
	harness.click_spot("rack_0")
	runner.assert_true(harness.state() == State.WAITING and harness.rules().carried_board() == -1 and not harness.talk().is_speaking(), "a click cuts and acts")

func _test_wrong(runner: Node, harness: Harness) -> void:
	harness.wait()
	var table = harness.screen().words().table(RrfAssets.TABLE_BOARD_MEASURE).wrong
	var slot = harness.slot_of(false)
	harness.talk().requested.clear()
	harness.deliver(slot)
	var actor = harness.rack().actors[slot]
	var side = table.too_long if harness.rules().is_too_long() else table.too_short
	var said = harness.talk().requested.slice(-3)
	runner.assert_true(harness.state() == State.BUSY and actor.base_position == Vector2i(390, 90) and actor.layer == harness.screen().layer_base + 14, "the wrong board stands at the building place")
	runner.assert_true(said[0] in table.openers and said[1] in side and said[2] in table.ends, "its three lines " + str(said))
	harness.click_spot("rack_" + str(harness.slot_of(true)))
	harness.key(KEY_SPACE)
	runner.assert_true(harness.state() == State.BUSY and harness.rules().carried_board() == -1, "no input")
	runner.assert_true(harness.speak_until(func(): return harness.effects().has(RrfAssets.BOARD_MEASURE_GONE_SOUND)) and harness.state() == State.BUSY and not actor.visible, "gone before the last line")
	var requests = harness.talk().requested.size()
	runner.assert_true(harness.wait() and harness.talk().requested.size() == requests, "no new Order")
	var others = range(3).filter(func(other): return other != slot)
	runner.assert_true(others.all(func(other): return harness.rack().is_shown(other)), "the other two stay")
	harness.click_spot(harness.block_spot())
	var sounds = harness.effects().size()
	harness.click_spot("rack_" + str(slot))
	runner.assert_true(harness.effects().size() == sounds and harness.screen().cursor_at(Vector2i(harness.point_of("rack_" + str(slot)))) == 2, "the empty slot does nothing")

func _test_right(runner: Node, harness: Harness) -> void:
	harness.wait()
	var slot = harness.slot_of(true)
	harness.talk().requested.clear()
	harness.deliver(slot)
	var actor = harness.rack().actors[slot]
	var screen = harness.screen()
	runner.assert_true(harness.state() == State.BUILDING and actor.layer == screen.layer_base + 5 and actor.base_position == Vector2i(390, 90), "the right board")
	runner.assert_true(harness.talk().requested.slice(-2) == ["3139", "3142"] and harness.talk().requested[-3] in ["12105", "12106", "12107"], "praise and the Build")
	var works = func(): return harness.effects().any(func(key): return key in RrfAssets.BOARD_MEASURE_WORK_SOUNDS)
	runner.assert_true(harness.speak_until(works) and not actor.visible and harness.talk().babs.pose == RrfCharacter.NO_POSE, "the board and Babs are hidden at work")
	runner.assert_true(screen.scene.spark_keys.size() == 8 and screen.scene.spark_keys[6] == RrfAssets.BOARD_MEASURE_LAST_SPARK_SHEET, "eight sparks")
	runner.assert_true(harness.speak_until(func(): return _project_cel(harness) == _frame_cel(harness, 0, 1)) and harness.talk().babs.pose == 0, "the project changes and Babs is back")
	harness.click_spot("building")
	runner.assert_true(harness.speak_until(func(): return harness.state() == State.ORDERING), "a new deal and Order")
	runner.assert_true(range(3).all(func(other): return harness.rack().is_shown(other) and harness.rules().boards()[other].blocks == 0), "a full rack")

func _test_projects(runner: Node, harness: Harness) -> void:
	var session = harness.module.session
	for ii in 4:
		runner.assert_true(session.rounds(SCREEN_NAME) == 0 and harness.screen().scene.built == ii, "board " + str(ii))
		harness.wait()
		harness.deliver(harness.slot_of(true))
		if ii < 3:
			harness.speak_until(func(): return harness.state() == State.ORDERING)
	var saved = RrfSession.load_from(SAVE_DIRECTORY, session.clock_table)
	runner.assert_true(saved.rounds(SCREEN_NAME) == 1 and saved.level(SCREEN_NAME) == 2 and saved.finished_projects() == 1, "saved at delivery")
	harness.speak_until(func(): return harness.state() == State.ORDERING)
	runner.assert_true(harness.screen().scene.project == 1 and harness.screen().scene.built == 0 and _project_cel(harness) == _frame_cel(harness, 1, 0) and harness.rules().level() == 2, "the next project at the next level")
	for ii in 3:
		session.finish_project()
	for ii in 5:
		harness.arrive()
		runner.assert_true(harness.screen().scene.project == ii % 4, "after four rounds the projects go on " + str(ii))
		session.finish_project()

func _test_levels(runner: Node, harness: Harness) -> void:
	harness.build()
	runner.assert_true(harness.rules().level() == 1 and harness.screen().scene.built == 1, "level 1")
	harness.arrive()
	runner.assert_true(harness.screen().scene.built == 0 and _project_cel(harness) == _frame_cel(harness, 0, 0), "entering again starts over")
	harness.wait()
	harness.module.session.count_round(SCREEN_NAME)
	runner.assert_true(harness.rules().level() == 1, "the level waits for the next deal")
	harness.build()
	runner.assert_true(harness.rules().level() == 2, "then follows the rounds")

func _test_cursors(runner: Node, harness: Harness) -> void:
	harness.wait()
	var screen = harness.screen()
	for expected in [[Vector2i(60, 30), 3], [Vector2i(600, 320), 3], [Vector2i(600, 450), 3], [Vector2i(100, 450), 8], [Vector2i(428, 220), 3], [Vector2i(85, 250), 3], [Vector2i(420, 40), 2]]:
		runner.assert_true(screen.cursor_at(expected[0]) == expected[1], "cursor at " + str(expected[0]))
	harness.click_spot("block_" + str((harness.rules().unit() + 1) % 3))
	runner.assert_true(screen.cursor_at(Vector2i(428, 220)) == 2 and screen.cursor_at(Vector2i(100, 450)) == 8, "speaking")

func _test_exits(runner: Node, harness: Harness) -> void:
	var ways = [func(): harness.click(Vector2(100, 460)), func(): harness.key(KEY_ESCAPE), func(): harness.screen().handle_back()]
	var reaches = [
		func(): harness.wait(),
		func(): pass,
		func():
			harness.wait()
			harness.click_spot(harness.block_spot()),
		func():
			harness.wait()
			harness.click_spot("rack_0"),
		func():
			harness.wait()
			harness.deliver(harness.slot_of(false)),
		func():
			harness.wait()
			harness.deliver(harness.slot_of(true)),
	]
	for ii in reaches.size():
		harness.arrive()
		reaches[ii].call()
		ways[ii % ways.size()].call()
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.module.current_screen == "workshop" and not harness.module.cursors.is_hidden, "exit " + str(ii))
		var keys = harness.host.sound_pool._voices.filter(func(voice): return voice != null).map(func(voice): return voice.key)
		runner.assert_true(not keys.any(func(key): return RrfAssets.BOARD_MEASURE_MUSIC.has(key) or RrfAssets.BOARD_MEASURE_WORK_SOUNDS.has(key)), "no sound is left " + str(ii))

func _test_keys(runner: Node, harness: Harness) -> void:
	harness.wait()
	var requests = harness.talk().requested.size()
	for keycode in [KEY_ENTER, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_A, KEY_BACKSPACE]:
		harness.key(keycode)
	runner.assert_true(harness.state() == State.WAITING and harness.effects().is_empty() and harness.talk().requested.size() == requests, "keys do nothing")
	harness.click_spot("block_" + str((harness.rules().unit() + 1) % 3))
	harness.key(KEY_A)
	runner.assert_true(harness.state() == State.WAITING and not harness.talk().is_speaking(), "a letter cuts a name")

func _touch(harness: Harness, point: Vector2, pressed: bool) -> void:
	var event = EngineTestSupport.mouse_press(point, MOUSE_BUTTON_LEFT, pressed)
	event.device = InputEvent.DEVICE_ID_EMULATION
	harness.module.flow.handle_input(event)

func _test_touch(runner: Node, harness: Harness) -> void:
	harness.wait()
	_touch(harness, harness.point_of("rack_0"), true)
	_touch(harness, harness.point_of("rack_0"), false)
	runner.assert_true(harness.rules().carried_board() == 0, "a tap takes a board")
	_touch(harness, harness.point_of("rack_0"), true)
	_touch(harness, harness.point_of("rack_0"), false)
	runner.assert_true(harness.rules().carried_board() == -1, "a second tap puts it back")
	_touch(harness, harness.point_of("rack_0"), true)
	_touch(harness, BACKGROUND_POINT, false)
	runner.assert_true(harness.rules().carried_board() == 0, "a drag to nothing keeps it")
	_touch(harness, harness.point_of("rack_0"), true)
	_touch(harness, harness.point_of("rack_0"), false)
	_touch(harness, harness.point_of(harness.block_spot()), true)
	_touch(harness, harness.point_of("rack_1"), false)
	runner.assert_true(harness.rules().boards()[1].blocks == 1, "a dragged block is stacked where it lifts")
