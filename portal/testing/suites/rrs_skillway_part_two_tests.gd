extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrs_skillway_two/"
const PACK_PATH = "res://retail/rrs.tlczip"
const PLAYER = "Skillway Talker"
const SEED = 2800
const STEP_MILLISECONDS = 84
const STEP_LIMIT = 400
const BONUS_PLACE = 10
const FAR_POINT = Vector2(600, 60)
const HURT_DRAWS = 40

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrsModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrsSkillwayScreen:
		return module.flow.base_screen() as RrsSkillwayScreen

	func run_steps(count: int) -> void:
		for ii in count:
			host.clock.advanced.emit(STEP_MILLISECONDS)

	func run_until(condition: Callable) -> bool:
		for ii in STEP_LIMIT:
			if condition.call():
				return true
			run_steps(1)
		return condition.call()

	func played(sound_key: String) -> bool:
		return module.sound_handles.has(sound_key)

	func hold(keycode: Key) -> void:
		module.flow.handle_input(EngineTestSupport.key_press(keycode))

	func let_go(keycode: Key) -> void:
		var event = EngineTestSupport.key_press(keycode)
		event.pressed = false
		module.flow.handle_input(event)

	func touch(index: int, point: Vector2, pressed: bool) -> void:
		var event = InputEventScreenTouch.new()
		event.index = index
		event.position = point
		event.pressed = pressed
		module.flow.handle_input(event)

	func drag(index: int, point: Vector2) -> void:
		var event = InputEventScreenDrag.new()
		event.index = index
		event.position = point
		module.flow.handle_input(event)

	func mouse_button(point: Vector2, pressed: bool) -> void:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = pressed
		module.flow.handle_input(event)

	func mouse_move(point: Vector2) -> void:
		var event = InputEventMouseMotion.new()
		event.position = point
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		module.flow.handle_input(event)

	func finish_lines_until(condition: Callable) -> bool:
		for ii in STEP_LIMIT:
			if condition.call():
				return true
			var queue: RrsLineQueue = screen().talker.queue
			if queue.current_key != "":
				host.sound_pool.stop(queue.current_handle)
			run_steps(1)
		return condition.call()

	func enter_place(place: int, rule_bit: int = -1) -> void:
		var previous = screen()
		if previous != null:
			previous.is_closed = true
		var session = module.session
		for player_name in session.profile_names():
			session.delete_profile(player_name)
		session.add_player(PLAYER)
		session.world_opened()
		session.skillway_memory = {}
		session.record().skillway = place
		for index in module.words().play_order().size():
			if str(module.words().play_order()[index].get("screen", "")) == RrsProgress.ENTRY_SKILLWAY:
				session.record().place = index
				break
		if rule_bit >= 0:
			var table: Dictionary = module.words().table(RrsAssets.TABLE_SKILLWAY)
			session.record().skillway_sets[int(table.places[place].room)] = rule_bit
		session.random.seed = SEED + place
		module.replace_screen("skillway")
		step(2)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrs", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrsAssets.NATIVE_SIZE)
	harness.module = RrsModule.new()
	harness.start_module()
	_test_first_line(runner, harness)
	_test_stopping(runner, harness)
	_test_next_line(runner, harness)
	_test_praise(runner, harness)
	_test_mouth(runner, harness)
	_test_fall(runner, harness)
	_test_bonus(runner, harness)
	_test_end(runner, harness)
	_test_leaving(runner, harness)
	_test_touch(runner, harness)
	_test_hanging(runner, harness)
	_test_overlay(runner, harness)
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _force_praise(harness: Harness) -> bool:
	var talker = harness.screen().talker
	for ii in STEP_LIMIT:
		talker.queue.stop()
		talker.state = RrsSkillwayTalker.State.WAIT
		talker.request_praise(TlcSoundPool.NO_HANDLE)
		harness.run_steps(1)
		if talker.state == RrsSkillwayTalker.State.PRAISE:
			return true
	return false

func _open_first_tile(harness: Harness) -> bool:
	var screen = harness.screen()
	for composition_key in screen.board.picture_keys():
		screen.movement.build_picture(int(str(composition_key).get_slice(":", 1)))
		if not screen.board.tiles.is_empty():
			return true
	return false

func _reach_at_tile(harness: Harness, tile_number: int) -> void:
	var screen = harness.screen()
	var tile: Dictionary = screen.board.tiles[0]
	screen.round_state.slots[tile.slot] = tile_number
	var hit: Rect2i = tile.hit
	screen.movement.reached.emit(Rect2i(hit.position - Vector2i(hit.size.x, 0), Vector2i(hit.size.x * 2, hit.size.y)), 0, false, false)

func _test_first_line(runner: Node, harness: Harness) -> void:
	var table: Dictionary = harness.module.words().table(RrsAssets.TABLE_SKILLWAY)
	for place in [0, 12]:
		for rule_bit in 2:
			harness.enter_place(place, rule_bit)
			var screen = harness.screen()
			harness.run_steps(1)
			var room: Dictionary = table.rooms[int(table.places[place].room)]
			var first_rule: Array = room.rules[rule_bit].lines[0]
			runner.assert_eq(screen.talker.state, RrsSkillwayTalker.State.LINE, "place %d set %d starts a line at once" % [place, rule_bit])
			runner.assert_eq(screen.talker.queue.current_key, str(first_rule[0].sound), "place %d set %d starts with the first rule line" % [place, rule_bit])

func _test_stopping(runner: Node, harness: Harness) -> void:
	harness.enter_place(0, 0)
	var talker = harness.screen().talker
	harness.run_steps(1)
	runner.assert_true(talker.queue.is_running(), "a line runs")
	harness.hold(KEY_ENTER)
	harness.let_go(KEY_ENTER)
	runner.assert_true(not talker.queue.is_running(), "a key stops the line")
	runner.assert_eq(talker.idle_left, talker.speech.idle_milliseconds(), "a key restarts the idle time")
	talker.skip_wait()
	harness.run_steps(1)
	runner.assert_true(talker.queue.is_running(), "the next line runs")
	harness.click(FAR_POINT)
	runner.assert_true(not talker.queue.is_running(), "a click stops the line")
	runner.assert_true(_force_praise(harness), "praise runs")
	harness.hold(KEY_ENTER)
	harness.let_go(KEY_ENTER)
	runner.assert_true(talker.queue.is_running() and talker.state == RrsSkillwayTalker.State.PRAISE, "a key does not stop praise")
	harness.click(FAR_POINT)
	runner.assert_true(not talker.queue.is_running(), "a click stops praise")

func _test_next_line(runner: Node, harness: Harness) -> void:
	harness.enter_place(0, 0)
	var screen = harness.screen()
	var talker = screen.talker
	harness.run_steps(1)
	harness.hold(KEY_ENTER)
	harness.let_go(KEY_ENTER)
	runner.assert_true(talker.idle_left > 0, "the idle time runs")
	harness.hold(KEY_F1)
	harness.let_go(KEY_F1)
	runner.assert_eq(talker.idle_left, 0, "F1 ends the wait")
	talker.step(true)
	runner.assert_eq(talker.state, RrsSkillwayTalker.State.WAIT, "no line while an arrow is held")
	harness.run_steps(1)
	runner.assert_eq(talker.state, RrsSkillwayTalker.State.LINE, "F1 gives the next line")
	harness.click(FAR_POINT)
	harness.click(Vector2(screen.movement.figure.bounds().get_center()))
	runner.assert_eq(talker.idle_left, 0, "a click on Sam ends the wait")
	harness.run_steps(1)
	runner.assert_eq(talker.state, RrsSkillwayTalker.State.LINE, "a click on Sam gives the next line")
	harness.hold(KEY_LEFT)
	harness.hold(KEY_F1)
	harness.run_steps(1)
	runner.assert_eq(talker.state, RrsSkillwayTalker.State.WAIT, "no line while walking")
	harness.let_go(KEY_LEFT)

func _test_praise(runner: Node, harness: Harness) -> void:
	harness.enter_place(0, 0)
	var screen = harness.screen()
	var talker = screen.talker
	var pool: TlcSoundPool = harness.module.host.sound_pool
	harness.run_steps(1)
	talker.request_praise(TlcSoundPool.NO_HANDLE)
	runner.assert_eq(talker.state, RrsSkillwayTalker.State.LINE, "praise never breaks into a line")
	talker.queue.stop()
	talker.state = RrsSkillwayTalker.State.WAIT
	var handle = screen.play_sound(RrsAssets.SKILLWAY_TILE_RIGHT_SOUND)
	talker.request_praise(handle)
	runner.assert_eq(talker.state, RrsSkillwayTalker.State.PRAISE_PENDING, "praise waits for the sound")
	pool.stop(handle)
	harness.run_steps(1)
	runner.assert_true(talker.state != RrsSkillwayTalker.State.PRAISE_PENDING, "praise comes after the sound")
	harness.enter_place(0, 0)
	screen = harness.screen()
	runner.assert_true(_open_first_tile(harness), "the room has a tile")
	screen.talker.queue.stop()
	screen.talker.state = RrsSkillwayTalker.State.WAIT
	_reach_at_tile(harness, 15)
	runner.assert_eq(screen.talker.state, RrsSkillwayTalker.State.WAIT, "no praise after a wrong tile")
	if _open_first_tile(harness):
		_reach_at_tile(harness, 0)
		runner.assert_eq(screen.talker.state, RrsSkillwayTalker.State.PRAISE_PENDING, "praise after a fitting tile")

func _test_mouth(runner: Node, harness: Harness) -> void:
	harness.enter_place(0, 0)
	var screen = harness.screen()
	var head: TlcActor = screen.walker.sam.head
	harness.run_steps(1)
	runner.assert_true(screen.talker.queue.lips.is_running(), "the line moves the mouth")
	runner.assert_true(harness.run_until(func(): return head.event_index > RrsSam.HEAD_REST_EVENT), "the mouth opens")
	harness.finish_lines_until(func(): return not screen.talker.queue.is_running() and not screen.talker.queue.lips.is_running())
	runner.assert_eq(head.event_index, RrsSam.HEAD_REST_EVENT, "the mouth rests afterwards")
	harness.enter_place(0, 0)
	screen = harness.screen()
	runner.assert_true(_force_praise(harness), "praise runs for the mouth test")
	harness.hold(KEY_LEFT)
	harness.run_steps(2)
	runner.assert_true(not screen.movement.figure.is_standing(), "Sam walks")
	runner.assert_true(screen.talker.queue.lips.counts_only, "the mouth is not shown while he walks")
	runner.assert_true(screen.talker.queue.is_running() or screen.talker.state == RrsSkillwayTalker.State.WAIT, "the line goes on or ended by itself")
	harness.let_go(KEY_LEFT)

func _test_fall(runner: Node, harness: Harness) -> void:
	harness.enter_place(0, 0)
	var screen = harness.screen()
	var talker = screen.talker
	talker.queue.stop()
	talker.idle_left = 600000
	var sounds: Array = harness.module.words().table(RrsAssets.TABLE_SKILLWAY).hurt_sounds
	var waited = false
	var at_once = false
	for ii in HURT_DRAWS:
		harness.module.sound_handles.clear()
		talker.pending_hurt = ""
		screen.movement.fell.emit()
		if talker.pending_hurt != "":
			waited = true
			runner.assert_true(not harness.played(talker.pending_hurt), "the first four wait")
			harness.run_steps(1)
			runner.assert_true(talker.pending_hurt == "", "the sound comes when Sam stands")
		else:
			at_once = true
			runner.assert_eq(harness.module.sound_handles.size(), 1, "the last four sound at once")
	runner.assert_true(waited and at_once, "both kinds of hurt sound are drawn from %d" % sounds.size())
	runner.assert_true(not talker.queue.lips.is_running(), "a hurt sound moves no mouth")

func _test_bonus(runner: Node, harness: Harness) -> void:
	harness.enter_place(0, 0)
	harness.screen().bonus.change_picture()
	harness.run_steps(120)
	runner.assert_true(not harness.screen().bonus.flight.is_visible(), "no bonus piece at place 0")
	harness.enter_place(BONUS_PLACE, 0)
	var screen = harness.screen()
	var flight = screen.bonus.flight
	harness.run_steps(80)
	runner.assert_true(not flight.is_visible(), "no bonus piece before a change of picture")
	screen.bonus.change_picture()
	runner.assert_true(harness.run_until(func(): return flight.is_visible()), "the bonus piece appears")
	runner.assert_true(harness.played(RrsAssets.SKILLWAY_BONUS_FLIES_SOUND), "the bonus piece sounds")
	runner.assert_eq(screen.bonus.actor.layer, screen.layer_base + RrsSkillwayBonus.LAYER, "the bonus piece layer")
	screen.talker.queue.stop()
	screen.talker.state = RrsSkillwayTalker.State.WAIT
	harness.module.sound_handles.clear()
	var possible: int = screen.round_state.possible
	screen.movement.reached.emit(screen.bonus.rectangle(), 0, false, false)
	runner.assert_eq(screen.score_plate.value, 100, "a caught piece gives 100")
	runner.assert_eq(screen.round_state.possible, possible + 100, "a caught piece adds 100 possible")
	runner.assert_true(harness.played(RrsAssets.SKILLWAY_TILE_RIGHT_SOUND), "a caught piece sounds")
	runner.assert_eq(screen.talker.state, RrsSkillwayTalker.State.WAIT, "no praise after a bonus piece")
	runner.assert_true(not flight.is_visible(), "a caught piece is gone")
	harness.run_steps(500)
	runner.assert_true(not flight.is_visible(), "no second piece at place 10")

func _test_end(runner: Node, harness: Harness) -> void:
	var table: Dictionary = harness.module.words().table(RrsAssets.TABLE_SKILLWAY)
	harness.enter_place(0, 0)
	var screen = harness.screen()
	var record: Dictionary = harness.module.session.record()
	var before: Array = record.skillway_sets.duplicate()
	screen.round_state.earned = 40
	screen.round_state.possible = 40
	screen.movement.finish_room()
	runner.assert_eq(record.points_earned, 40, "the end stores the earned points")
	runner.assert_eq(record.points_possible, 40, "the end stores the possible points")
	runner.assert_eq(record.bonus_points, RrsSkillwayRules.bonus_points(40, 0, 40), "the end stores the bonus")
	runner.assert_true(record.skillway > 0, "the end advances")
	harness.step(3)
	runner.assert_true(harness.module.flow.base_screen() is RrsProgressScreen, "the end opens progress")
	var next_room = int(table.places[int(record.skillway)].room)
	for room in before.size():
		runner.assert_eq(record.skillway_sets[room], 1 - before[room] if room == next_room else before[room], "room %d set after the end" % room)

func _test_leaving(runner: Node, harness: Harness) -> void:
	var table: Dictionary = harness.module.words().table(RrsAssets.TABLE_SKILLWAY)
	harness.enter_place(3, 0)
	var session = harness.module.session
	var record: Dictionary = session.record()
	var room = int(table.places[3].room)
	var before: int = record.skillway_sets[room]
	harness.screen().round_state.earned = 60
	harness.module.replace_screen("sign_in")
	harness.step(3)
	runner.assert_eq(record.points_earned, 0, "leaving stores nothing")
	runner.assert_eq(record.skillway, 3, "leaving keeps the place")
	runner.assert_eq(record.skillway_sets[room], 1 - before, "leaving turns this room's set")

func _test_touch(runner: Node, harness: Harness) -> void:
	harness.enter_place(0, 0)
	var screen = harness.screen()
	runner.assert_eq(screen.pad_buttons.size(), 2, "a stick and a reach button, also without a touchscreen")
	var reaches = []
	screen.movement.reach_started.connect(func(): reaches.append(true))
	var controls = screen.held_controls
	var held = func(): return RrsWorldPad.KEYS.keys().filter(controls.is_held)
	var start = Vector2(RrsAssets.SKILLWAY_STICK_CENTER)
	harness.run_steps(1)
	var line_ran = screen.talker.queue.is_running()
	harness.touch(0, start, true)
	runner.assert_eq(held.call(), [], "a finger resting on the stick holds nothing")
	harness.drag(0, start + Vector2(-40, 4))
	runner.assert_eq([held.call(), line_ran, screen.talker.queue.is_running()], [[RrsWorldPad.LEFT], true, false], "dragging left walks left and stops the line")
	harness.touch(1, Vector2(RrsAssets.SKILLWAY_REACH_BUTTON.get_center()), true)
	runner.assert_true(controls.is_held(RrsWorldPad.LEFT) and controls.is_held(RrsSkillwayScreen.REACH), "stick and button at once")
	harness.run_steps(4)
	runner.assert_true(not reaches.is_empty(), "the button reaches")
	harness.drag(0, start + Vector2(4, -40))
	runner.assert_eq(held.call(), [RrsWorldPad.UP], "dragging up holds only Up")
	harness.drag(0, start + Vector2(30, -30))
	runner.assert_eq(held.call(), [RrsWorldPad.RIGHT, RrsWorldPad.UP], "dragging to a corner holds both")
	screen.movement.pause_steps = 24
	harness.touch(0, start, false)
	harness.touch(1, Vector2(RrsAssets.SKILLWAY_REACH_BUTTON.get_center()), false)
	runner.assert_eq([held.call(), screen.movement.pause_steps], [[], 0], "letting go holds nothing and ends Sam's pause")
	harness.mouse_button(start, true)
	harness.mouse_move(start + Vector2(40, 0))
	runner.assert_eq(held.call(), [RrsWorldPad.RIGHT], "the mouse drags the stick")
	harness.mouse_button(start, false)
	runner.assert_eq(held.call(), [], "letting the mouse go holds nothing")
	harness.mouse_button(Vector2(RrsAssets.SKILLWAY_REACH_BUTTON.get_center()), true)
	runner.assert_true(controls.is_held(RrsSkillwayScreen.REACH), "the mouse presses the reach button")
	harness.mouse_button(Vector2(RrsAssets.SKILLWAY_REACH_BUTTON.get_center()), false)
	var elsewhere = Vector2(260, 240)
	harness.touch(0, elsewhere, true)
	harness.drag(0, elsewhere + Vector2(0, 40))
	runner.assert_eq([held.call(), screen.pad_buttons[0].ring.position], [[RrsWorldPad.DOWN], elsewhere], "the stick comes to the finger")
	harness.touch(0, elsewhere, false)
	runner.assert_eq(screen.pad_buttons[0].ring.position, start, "the stick goes back when let go")
	var bezel_covers = Rect2i(RrsAssets.BEZEL_BUTTON_POSITION, RrsAssets.BEZEL_BUTTON_SIZE)
	runner.assert_true(not bezel_covers.intersects(RrsAssets.SKILLWAY_REACH_BUTTON) and not bezel_covers.intersects(RrsAssets.SKILLWAY_STICK_AREA), "the controls are clear of the bezel button")

func _test_hanging(runner: Node, harness: Harness) -> void:
	harness.enter_place(0, 0)
	var movement = harness.screen().movement
	var rope: Rect2i = movement.regions.matching_rows(RrsAssets.SKILLWAY_REGION_ROPE)[0].rectangle
	movement.figure.stand_at(Vector2i(rope.get_center().x - 60, movement.ground), false)
	harness.hold(KEY_UP)
	runner.assert_true(harness.run_until(func(): return movement.mode == RrsSkillwayMovement.Mode.CLIMB), "Sam takes the rope")
	harness.let_go(KEY_UP)
	runner.assert_true(harness.run_until(func(): return movement.figure.ready), "Sam takes orders again while he hangs still")
	harness.hold(KEY_SPACE)
	harness.let_go(KEY_SPACE)
	harness.run_steps(1)
	runner.assert_eq(movement.figure.sheet, RrsAssets.SAM_SKILLWAY_REACH_ROPE_OTHER, "Sam reaches from the rope")
	harness.run_until(func(): return movement.figure.ready)
	harness.hold(KEY_DOWN)
	runner.assert_true(harness.run_until(func(): return movement.mode == RrsSkillwayMovement.Mode.GROUND and movement.figure.is_standing()), "Sam climbs down again")
	runner.assert_eq(movement.figure.corner.y, movement.ground, "Sam stands on the floor")
	harness.let_go(KEY_DOWN)

func _test_overlay(runner: Node, harness: Harness) -> void:
	harness.enter_place(0, 0)
	var screen = harness.screen()
	harness.run_steps(1)
	var talker = screen.talker
	runner.assert_true(talker.queue.is_running(), "a line runs before the bezel")
	harness.module.show_screen("bezel")
	harness.step(2)
	harness.run_steps(2)
	runner.assert_true(talker.queue.is_suspended(), "the bezel suspends the line")
	runner.assert_true(screen.pad_buttons.all(func(button): return not button.visible), "the buttons are gone under the bezel")
	harness.module.close_overlay()
	harness.step(2)
	harness.run_steps(2)
	runner.assert_true(talker.queue.is_running() and not talker.queue.is_suspended(), "closing the bezel restores the line")
