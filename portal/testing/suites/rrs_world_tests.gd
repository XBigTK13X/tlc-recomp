extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrs_world/"
const PACK_PATH = "res://retail/rrs.tlczip"
const PLAYER = "World Tester"
const STEP_MILLISECONDS = 84
const STEP_LIMIT = 600
const LINE_LIMIT = 40
const EMPTY_SPOT = Vector2i(2, 2)
const FIRST_DOOR_POINT = Vector2i(229, 247)

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrsModule

	func _module() -> TlcShellModule:
		return module

	func world() -> RrsWorldScreen:
		return module.flow.base_screen() as RrsWorldScreen

	func run_steps(count: int) -> void:
		for ii in count:
			host.clock.advanced.emit(STEP_MILLISECONDS)

	func run_until(condition: Callable) -> bool:
		for ii in STEP_LIMIT:
			if condition.call():
				return true
			run_steps(1)
		return condition.call()

	func hear_lines() -> Array:
		var heard: Array = []
		var queue = world().line_queue
		for ii in STEP_LIMIT:
			if not queue.is_running():
				break
			if queue.current_key != "":
				heard.append(queue.current_key)
				host.sound_pool.stop(queue.current_handle)
			run_steps(1)
		return heard

	func played(sound_key: String) -> bool:
		return module.sound_handles.has(sound_key)

	func hold(keycode: Key) -> void:
		module.flow.handle_input(EngineTestSupport.key_press(keycode))

	func let_go(keycode: Key) -> void:
		var event = EngineTestSupport.key_press(keycode)
		event.pressed = false
		module.flow.handle_input(event)

	func enter_world(view: int = 0, stage_reached: int = 0, is_new_player: bool = false) -> void:
		var session = module.session
		for player_name in session.profile_names():
			session.delete_profile(player_name)
		session.add_player(PLAYER)
		if not is_new_player:
			session.world_opened()
		session.record().world_view = view
		session.record().stage = stage_reached
		module.replace_screen("world")
		step(2)

	func land() -> bool:
		return run_until(func(): return world().state != RrsWorldScreen.State.ARRIVING)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrs", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrsAssets.NATIVE_SIZE)
	harness.module = RrsModule.new()
	harness.start_module()
	_test_views(runner, harness)
	_test_arrival(runner, harness)
	_test_first_visit(runner, harness)
	_test_idle_and_clicks(runner, harness)
	_test_other_views(runner, harness)
	_test_open_doors(runner, harness)
	_test_closed_doors(runner, harness)
	_test_walking(runner, harness)
	_test_jumping(runner, harness)
	_test_sequences(runner, harness)
	_test_keys(runner, harness)
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_views(runner: Node, harness: Harness) -> void:
	for view in RrsAssets.WORLD_COMPOSITIONS.size():
		harness.enter_world(view)
		var screen = harness.world()
		runner.assert_eq(screen.view_composition.key, RrsAssets.WORLD_COMPOSITIONS[view], "view %d shows its composition" % view)
		runner.assert_eq(harness.host.sound_pool.is_idle() and screen.music_started, false, "view %d has no music before Sam lands" % view)

func _test_arrival(runner: Node, harness: Harness) -> void:
	harness.enter_world()
	var screen = harness.world()
	harness.run_steps(1)
	runner.assert_true(harness.played(RrsAssets.WORLD_OPENING_SOUND), "the first step plays its sound")
	harness.hold(KEY_RIGHT)
	screen.click(FIRST_DOOR_POINT)
	harness.run_steps(2)
	runner.assert_true(screen.state == RrsWorldScreen.State.ARRIVING and not screen.is_walking, "walking is refused while Sam drops in")
	runner.assert_true(harness.world() == screen, "a door is refused while Sam drops in")
	harness.let_go(KEY_RIGHT)
	runner.assert_true(harness.land(), "Sam lands")
	runner.assert_true(screen.sam.bounds().position.x > 250 and screen.sam.bounds().end.y <= 480, "Sam stands in the picture")
	runner.assert_true(screen.music_started and harness.host.music_player.current_key() == str(screen.table[RrsAssets.WORLD_FIELD_MUSIC]), "a returning player hears the music at once")
	runner.assert_true(not screen.line_queue.is_running(), "a returning player hears no opening")

func _test_first_visit(runner: Node, harness: Harness) -> void:
	harness.enter_world(0, 0, true)
	harness.land()
	var screen = harness.world()
	var table = screen.table
	runner.assert_eq(screen.state, RrsWorldScreen.State.FIRST_VISIT, "a new player hears the first visit")
	runner.assert_eq(int(harness.module.session.record().activity), RrsProgress.WORLD_OPENED_ACTIVITY, "the opening is marked as heard")
	runner.assert_true(not screen.music_started, "the music waits for the opening")
	screen.click(EMPTY_SPOT)
	harness.run_steps(2)
	runner.assert_eq(screen.state, RrsWorldScreen.State.VISITOR_ARRIVAL, "a click goes on to the visitor")
	runner.assert_true(screen.visitor.state != RrsWorldVisitor.State.ABSENT, "the visitor arrives")
	runner.assert_true(harness.run_until(func(): return screen.visitor.state == RrsWorldVisitor.State.WAITING), "the visitor is there")
	var heard = harness.hear_lines()
	runner.assert_eq(heard.size(), _sounds_of(table[RrsAssets.WORLD_FIELD_VISITOR_ARRIVES]).size(), "every line of the arrival is heard")
	harness.run_until(func(): return screen.music_started and screen.visitor.state == RrsWorldVisitor.State.ABSENT)
	runner.assert_true(screen.music_started and screen.visitor.state == RrsWorldVisitor.State.ABSENT, "the visitor leaves and the music starts")
	harness.module.replace_screen("world")
	harness.step(2)
	harness.land()
	runner.assert_true(not harness.world().line_queue.is_running(), "entering again starts no opening")
	harness.enter_world(0, 0, true)
	harness.land()
	screen = harness.world()
	screen.on_key_event(EngineTestSupport.key_press(KEY_F1))
	runner.assert_eq(screen.line_queue.current_key, str(_sounds_of(screen.table[RrsAssets.WORLD_FIELD_SAM_LINES][screen.session().line_turns.world_sam - 1])[0]), "F1 goes on with a Sam line")
	harness.hear_lines()
	harness.run_steps(3)
	runner.assert_eq(screen.state, RrsWorldScreen.State.WAITING, "and the rest of the opening is skipped")

func _test_idle_and_clicks(runner: Node, harness: Harness) -> void:
	harness.module.session.line_turns.clear()
	harness.enter_world()
	harness.land()
	var screen = harness.world()
	var lines: Array = screen.table[RrsAssets.WORLD_FIELD_SAM_LINES]
	harness.run_steps(RrsWorldScreen.IDLE_MILLISECONDS / STEP_MILLISECONDS - 2)
	runner.assert_true(not screen.line_queue.is_running(), "Sam is quiet before 30 seconds")
	harness.run_steps(3)
	runner.assert_eq(screen.line_queue.current_key, _sounds_of(lines[0])[0], "after 30 seconds Sam says the first line")
	runner.assert_true(screen.line_queue.is_talking(screen.sam.head), "his mouth moves")
	harness.hear_lines()
	screen.click(screen.sam.bounds().get_center())
	runner.assert_eq(screen.line_queue.current_key, _sounds_of(lines[1])[0], "a click on Sam gives the next line")
	screen.click(EMPTY_SPOT)
	runner.assert_true(not screen.line_queue.is_running() and harness.host.music_player.current_key() != "", "a click stops the line, not the music")
	for ii in lines.size() - 2:
		screen.say_sam_line()
	screen.say_sam_line()
	runner.assert_eq(screen.line_queue.current_key, _sounds_of(lines[0])[0], "the list comes round again")
	var visitor_lines: Array = screen.table[RrsAssets.WORLD_FIELD_VISITOR_LINES]
	screen.say_visitor_line()
	harness.run_until(func(): return screen.line_queue.current_key != "")
	runner.assert_eq(screen.line_queue.current_key, _sounds_of(visitor_lines[0])[0], "the visitor says their first line after arriving")
	runner.assert_eq(screen.visitor.state, RrsWorldVisitor.State.WAITING, "the visitor is there to say it")

func _test_other_views(runner: Node, harness: Harness) -> void:
	harness.enter_world(2)
	harness.land()
	var screen = harness.world()
	var lines: Array = screen.table[RrsAssets.WORLD_FIELD_SAM_LINES]
	screen.line_queue.start(lines.back())
	var heard = harness.hear_lines()
	var expected: Array = []
	var speaker = RrsLineQueue.CUE_SAM
	for entry in lines.back():
		if entry.has("cue"):
			speaker = str(entry.cue)
		elif speaker == RrsLineQueue.CUE_SAM:
			expected.append(str(entry.sound))
	runner.assert_eq(heard, expected, "outside view 0 only Sam's part is heard")

func _test_open_doors(runner: Node, harness: Harness) -> void:
	harness.enter_world()
	harness.land()
	var screen = harness.world()
	screen.click(FIRST_DOOR_POINT)
	screen.click(FIRST_DOOR_POINT)
	harness.step(2)
	var next = harness.module.flow.base_screen()
	runner.assert_true(next is RrsPlaceholderScreen and next.screen_name == RrsModule.TRANSITION_SCREEN, "an open door leads to the transition")
	runner.assert_eq(int(harness.module.session.record().place), 1, "the door sets the place")
	for door in harness.module.words().doors():
		if not door.has("leads_to"):
			continue
		harness.enter_world(0, int(door.open_from_stage))
		harness.land()
		harness.world()._click_region(int(door.region))
		runner.assert_true(harness.module.session.record().place >= int(door.leads_to.play_order_position), "door %d opens at its stage" % int(door.region))
		harness.step(2)
	harness.enter_world(4, 8)
	harness.land()
	harness.module.session.record().place = 77
	harness.world()._click_region(int(harness.module.words().doors()[6].region))
	runner.assert_eq(str(harness.module.session.current_stop().screen), "world", "after the closing a door leads to the world again")
	harness.step(2)

func _test_closed_doors(runner: Node, harness: Harness) -> void:
	harness.enter_world(0, 0)
	harness.land()
	var screen = harness.world()
	var doors = harness.module.words().doors()
	screen._click_region(1003)
	runner.assert_true(harness.played(str(RrsProgress.find_door(doors, 1003).closed.sound)), "door 1003 before stage 4")
	screen._click_region(1006)
	runner.assert_true(harness.played(str(RrsProgress.find_door(doors, 1006).closed.sound)), "door 1006 has its sound")
	for number in [1004, 1005, 1007]:
		var door = RrsProgress.find_door(doors, number)
		var view = {1004: 2, 1005: 3, 1007: 4}[number]
		harness.enter_world(view)
		harness.land()
		screen = harness.world()
		var sheet_number = int(str(door.closed.sequence).get_slice(":", 1))
		var later_sound = str(door.closed.later.sound)
		harness.module.sound_handles.erase(later_sound)
		screen._click_region(number)
		runner.assert_true(screen.view_composition.actor(sheet_number).state == TlcActor.ActorState.PLAYING and not harness.played(later_sound), "door %d plays its sequence first" % number)
		screen._click_region(number)
		runner.assert_true(harness.played(later_sound), "door %d then answers with Sam" % number)
		screen._walk_to_view(1)
		screen._walk_to_view(-1)
		harness.module.sound_handles.erase(later_sound)
		screen._click_region(number)
		runner.assert_true(not harness.played(later_sound), "door %d counts anew after a change of view" % number)
	harness.enter_world(5)
	harness.land()
	screen = harness.world()
	for attempt in 2:
		screen.view_composition.actor(2044).play(TlcShellScreen.FIRST_TRACK)
		screen._click_region(1008)
		runner.assert_eq(screen.view_composition.actor(2044).state, TlcActor.ActorState.PLAYING, "door 1008 plays its sequence every time")
	harness.enter_world(0, 4)
	harness.land()
	screen = harness.world()
	screen._click_region(1003)
	runner.assert_true(harness.played(str(RrsProgress.find_door(doors, 1003).closed.later.sound)), "door 1003 from stage 4")

func _test_walking(runner: Node, harness: Harness) -> void:
	harness.enter_world()
	harness.land()
	var screen = harness.world()
	var start = screen.sam.position.x
	harness.hold(KEY_RIGHT)
	harness.run_steps(8)
	runner.assert_true(screen.is_walking and screen.sam.bounds().position.x > start, "Sam walks right while the key is held")
	harness.hold(KEY_LEFT)
	harness.run_steps(1)
	runner.assert_true(not screen.is_walking and screen.sam.is_ready(), "both keys stop him")
	harness.let_go(KEY_LEFT)
	harness.let_go(KEY_RIGHT)
	var stopped = screen.sam.position.x
	harness.run_steps(5)
	runner.assert_eq(screen.sam.position.x, stopped, "a released key leaves him standing")
	harness.hold(KEY_RIGHT)
	var last_left = screen.sam.bounds().position.x
	var smallest_move = 0
	for ii in STEP_LIMIT:
		harness.run_steps(1)
		if screen.view != 0:
			break
		smallest_move = mini(smallest_move, screen.sam.bounds().position.x - last_left)
		last_left = screen.sam.bounds().position.x
	runner.assert_true(smallest_move > -40, "the walk never jumps back when its sequence starts over")
	runner.assert_eq(screen.view, 1, "walking right leads to the next view")
	runner.assert_true(screen.sam.bounds().position.x < 0, "Sam enters it from the left")
	runner.assert_eq(int(harness.module.session.record().world_view), 1, "the view is stored")
	runner.assert_eq(harness.module.stage.palette_key, RrsAssets.WORLD_PALETTES[0], "the palette stays that of the start view")
	harness.let_go(KEY_RIGHT)
	harness.run_steps(1)
	harness.hold(KEY_LEFT)
	runner.assert_true(harness.run_until(func(): return screen.view == 0), "walking left leads to the previous view")
	runner.assert_true(screen.sam.facing_left and screen.sam.bounds().end.x > 600, "Sam enters it from the right")
	runner.assert_true(harness.run_until(func(): return screen.view == 5), "view 0 leads left to view 5")
	harness.let_go(KEY_LEFT)
	harness.run_steps(1)
	harness.hold(KEY_RIGHT)
	runner.assert_true(harness.run_until(func(): return screen.view == 0), "view 5 leads right to view 0")
	harness.let_go(KEY_RIGHT)

func _test_jumping(runner: Node, harness: Harness) -> void:
	harness.enter_world()
	harness.land()
	var screen = harness.world()
	harness.hold(KEY_DOWN)
	harness.run_steps(30)
	runner.assert_eq(screen.sam.motion, RrsSam.Motion.CROUCH, "Sam stays down while Down is held")
	harness.let_go(KEY_DOWN)
	runner.assert_true(harness.run_until(func(): return screen.sam.is_ready()), "and gets up when it is released")
	var start = screen.sam.position
	harness.hold(KEY_UP)
	harness.run_steps(1)
	runner.assert_eq(screen.sam.motion, RrsSam.Motion.JUMP, "Up jumps")
	harness.let_go(KEY_UP)
	runner.assert_true(harness.run_until(func(): return screen.sam.is_ready()), "the jump ends")
	runner.assert_true(absi(screen.sam.position.x - start.x) < 20 and screen.sam.position.y == start.y, "he lands where he stood")
	harness.hold(KEY_UP)
	harness.hold(KEY_RIGHT)
	harness.run_steps(1)
	runner.assert_eq(screen.sam.motion, RrsSam.Motion.LEAP, "Up with Right leaps")
	harness.let_go(KEY_UP)
	harness.let_go(KEY_RIGHT)
	harness.run_until(func(): return screen.sam.is_ready())
	runner.assert_true(screen.sam.position.x > start.x + 100 and not screen.sam.facing_left, "to the right")

func _test_sequences(runner: Node, harness: Harness) -> void:
	for view in RrsAssets.WORLD_COMPOSITIONS.size():
		harness.enter_world(view)
		harness.land()
		var screen = harness.world()
		var not_spaced: Array = screen.table[RrsAssets.WORLD_FIELD_NOT_SPACED]
		var spaced: Array = []
		for ii in screen.view_composition.rows.size():
			screen.on_key_event(EngineTestSupport.key_press(KEY_SPACE))
			if screen.spaced_row >= 0 and not spaced.has(screen.spaced_row):
				spaced.append(screen.spaced_row)
		var ordered = spaced.duplicate()
		ordered.sort()
		runner.assert_eq(spaced, ordered, "view %d: Space goes in row order" % view)
		for row_index in spaced:
			var row = screen.view_composition.rows[row_index]
			var number = int(row.lookup_number)
			runner.assert_true(number < 2200 or (number > 2298 and number < 2500), "view %d: Space plays no visitor and nothing from 2500" % view)
			runner.assert_true(not not_spaced.has(row.key), "view %d: Space skips what it must" % view)
	for pair in [[1, 2030, 2031], [1, 2029, 2129], [2, 2028, 2128], [5, 2033, 2032]]:
		harness.enter_world(pair[0])
		harness.land()
		var screen = harness.world()
		screen.view_composition.actor(pair[1]).resume()
		var second = screen.view_composition.actor(pair[2])
		runner.assert_true(harness.run_until(func(): return second.state == TlcActor.ActorState.PLAYING), "%d starts %d" % [pair[1], pair[2]])
	harness.enter_world(1)
	harness.land()
	var screen = harness.world()
	var row = screen.view_composition.rows[screen.view_composition.find_row(2031)]
	var first_sound = str(row.sounds[0].key)
	screen.view_composition.actor(2031).resume()
	runner.assert_true(not harness.played(first_sound), "a row sound waits for its event")
	runner.assert_true(harness.run_until(func(): return harness.played(first_sound)), "and plays at it")

func _test_keys(runner: Node, harness: Harness) -> void:
	harness.enter_world()
	harness.land()
	var screen = harness.world()
	harness.press(KEY_ENTER)
	harness.step()
	runner.assert_true(harness.module.flow.overlays().is_empty() and harness.world() == screen, "Enter does nothing")
	var control_p = EngineTestSupport.key_press(KEY_P)
	control_p.ctrl_pressed = true
	for pair in [[EngineTestSupport.key_press(KEY_ESCAPE), "quit_question"], [EngineTestSupport.key_press(KEY_TAB), "bezel"], [control_p, "options"]]:
		harness.module.flow.handle_input(pair[0])
		harness.step()
		var top = harness.module.flow.top_screen()
		var is_expected = top is RrsBezel if pair[1] == "bezel" else top is RrsOptions if pair[1] == "options" else top is RrsQuitQuestion
		runner.assert_true(is_expected, pair[1] + " opens from its key")
		harness.module.go_back()
		harness.step()
	harness.module.handle_back()
	harness.step()
	runner.assert_true(harness.module.flow.top_screen() is RrsQuitQuestion, "back opens the quit question")
	harness.module.go_back()
	harness.step()
	screen.shows_pad = true
	RrsWorldPad.add_to(screen, true)
	harness.module.flow.handle_input(EngineTestSupport.mouse_press(RrsWorldPad.RECTS[RrsWorldPad.RIGHT].get_center()))
	harness.run_steps(3)
	runner.assert_true(screen.is_walking, "the on-screen button walks")
	harness.module.flow.handle_input(EngineTestSupport.mouse_press(RrsWorldPad.RECTS[RrsWorldPad.RIGHT].get_center(), MOUSE_BUTTON_LEFT, false))
	harness.run_steps(1)
	runner.assert_true(not screen.is_walking, "and stops when released")

func _sounds_of(entries: Array) -> Array:
	var sounds: Array = []
	for entry in entries:
		if not entry.has("cue"):
			sounds.append(str(entry.sound))
	return sounds
