extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const PathOneTests = preload("res://testing/suites/rrk_path_1_trail_gateway_tests.gd")
const TurtleRoutes = preload("res://testing/suites/rrk_exit_route_turtle.gd")

const SAVE_DIRECTORY = "user://test_rrk_path_5/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const IDLE_TICKS = 150
const PATH = 5
const VISITED = RrkAssets.P5_GATEWAY_VISITED_INDEX

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_trail(runner)
	_test_entry(runner)
	_test_lines(runner)
	_test_wrong(runner)
	_test_solve(runner)
	_test_crossing(runner)
	_test_talkers(runner)
	_test_animals(runner)
	_test_idle(runner)
	_test_leaving(runner)
	_test_pop(runner)
	_test_exit_routes(runner)

func _open(runner: Node, screen_name: String = "gateway", prepare: Callable = Callable()) -> PathOneTests.Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = PathOneTests.Harness.new()
	harness.attach(runner, "rrk", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = RrkModule.new()
	harness.start_module()
	var session = harness.module.session
	session.create_profile(PLAYER_NAME)
	session.set_active_profile(PLAYER_NAME)
	if prepare.is_valid():
		prepare.call(session)
	harness.module.replace_screen(screen_name, PATH)
	harness.step(CHANGE_TICKS)
	return harness

func _close(harness: PathOneTests.Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _visited(session) -> void:
	session.mark_visited(VISITED)

func _ready_gateway(runner: Node) -> PathOneTests.Harness:
	var harness = _open(runner, "gateway", _visited)
	harness.settle()
	return harness

func _wrong_slot(gateway: RrkGatewayScreen, step: int = 1) -> int:
	return (gateway.puzzle.rules.correct_slot + step) % RrkTurtleGateRules.SLOT_COUNT

func _choose(gateway: RrkGatewayScreen, slot: int) -> void:
	gateway.on_hotspot(RrkTurtleGate.turtle_spot(slot))

func _shown(puzzle: RrkTurtleGate) -> Array:
	return range(3).map(func(slot): return puzzle.turtles[slot].visible and puzzle.letters[slot].visible)

func _lines(harness: PathOneTests.Harness, start: int) -> Array:
	harness.finishes_sounds = true
	harness.settle()
	return harness.screen().played_clips.slice(start)

func _speak_next(harness: PathOneTests.Harness) -> String:
	var cast = harness.screen().cast
	harness.finishes_sounds = false
	harness.play_until(func(): return cast.handle != TlcSoundPool.NO_HANDLE, false)
	return harness.screen().played_clips.back()

func _pixel_for(gateway: RrkGatewayScreen, spot_name: String, player: RrkAnimationPlayer) -> Vector2:
	var size = player.cel_regions[player.current_cel].size
	for offset_y in range(0, size.y, 2):
		for offset_x in range(0, size.x, 2):
			var point = Vector2(player.cel_origin + Vector2i(offset_x, offset_y))
			if player.current_cel_pixel(point) and gateway.hotspots.spot_at(point) == spot_name:
				return point
	return Vector2(-1, -1)

func _test_trail(runner: Node) -> void:
	var harness = _open(runner, "trail")
	var trail = harness.trail()
	var music = harness.host.music_player
	var ok = trail != null and harness.module.stage.background_key == RrkAssets.trail_background(PATH)
	ok = ok and trail.walker.sequence_name == "DeqSeq"
	ok = ok and music.current_key() == RrkAssets.trail_music(PATH) and not music.is_looping()
	runner.assert_true(ok, "T1 trail 5 walks with its music")
	trail.handle_back()
	harness.press(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.trail() == trail and not trail.allows_pop, "T2 the trail ignores back and POP")
	var reached = harness.play_until(func(): return harness.screen() != null)
	runner.assert_true(reached and harness.module.current_route == {"name": "gateway", "path": PATH}, "T2 the walk ends at gateway 5")
	harness.module.replace_screen("trail", PATH)
	harness.step(CHANGE_TICKS)
	harness.click(Vector2(600, 20))
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.screen() != null, "T2 a click skips the walk")
	_close(harness)
	var quiet = _open(runner, "trail", func(session): session.set_music_enabled(false))
	runner.assert_true(quiet.host.music_player == null or quiet.host.music_player.current_key() != RrkAssets.trail_music(PATH), "T1 no trail music with music off")
	_close(quiet)

func _test_entry(runner: Node) -> void:
	var harness = _open(runner)
	var puzzle = harness.screen().puzzle
	var ok = harness.screen().locked and _shown(puzzle) == [true, true, true]
	ok = ok and puzzle.picture.visible and puzzle.picture.current_cel == puzzle.rules.picture
	ok = ok and puzzle.wiggles.all(func(wiggle): return not wiggle.visible) and puzzle.corrects.all(func(correct): return not correct.visible)
	ok = ok and puzzle.turtles.all(func(turtle): return range(3).all(func(slot): return puzzle.letters[slot].z_index > puzzle.turtles[slot].z_index))
	runner.assert_true(ok, "T3 entry shows three lettered turtles and the picture")
	_close(harness)

func _test_lines(runner: Node) -> void:
	var first = _open(runner)
	var gateway = first.screen()
	var word = RrkTurtleGate.word_sound(gateway.puzzle.rules.picture)
	var expected = [RrkAssets.P5_GATEWAY_MAT_GOAL_SOUND] + RrkAssets.P5_GATEWAY_CROW_FIRST_SOUNDS + [word]
	var early = gateway.locked
	first.play_until(func(): return not gateway.locked)
	var unlocked_at = gateway.played_clips.duplicate()
	first.settle()
	runner.assert_true(early and gateway.played_clips == expected and unlocked_at == expected, "T4 the first visit is locked through the picture word: " + str(gateway.played_clips))
	_close(first)
	var later = _open(runner, "gateway", _visited)
	gateway = later.screen()
	later.finishes_sounds = false
	later.play_until(func(): return gateway.cast.handle != TlcSoundPool.NO_HANDLE, false)
	var unlocked = not gateway.locked and gateway.played_clips == [RrkAssets.P5_GATEWAY_CROW_AGAIN_SOUNDS[0]]
	later.finishes_sounds = true
	later.settle()
	word = RrkTurtleGate.word_sound(gateway.puzzle.rules.picture)
	runner.assert_true(unlocked and gateway.played_clips == RrkAssets.P5_GATEWAY_CROW_AGAIN_SOUNDS + [word], "T5 a later visit is unlocked while the crow speaks")
	_close(later)

func _test_wrong(runner: Node) -> void:
	var harness = _ready_gateway(runner)
	var gateway = harness.screen()
	var puzzle = gateway.puzzle
	var slot = _wrong_slot(gateway)
	var start = gateway.played_clips.size()
	harness.finishes_sounds = false
	_choose(gateway, slot)
	var shown = puzzle.wiggles[slot].visible and not puzzle.turtles[slot].visible and not puzzle.letters[slot].visible and not gateway.locked
	var clips = _lines(harness, start)
	var expected = [RrkAssets.P5_GATEWAY_MAT_ANSWER_SOUND, RrkTurtleGate.letter_sound(puzzle.rules.letters[slot])] + RrkAssets.P5_GATEWAY_CROW_WRONG_SOUNDS
	var restored = not puzzle.wiggles[slot].visible and _shown(puzzle) == [true, true, true] and not gateway.locked
	runner.assert_true(shown and restored and clips == expected, "T6 a wrong turtle wiggles, explains, and returns: " + str(clips))
	harness.finishes_sounds = false
	_choose(gateway, slot)
	var other = _wrong_slot(gateway, 2)
	_choose(gateway, other)
	var cut = puzzle.turtles[slot].visible and not puzzle.wiggles[slot].visible and not puzzle.turtles[other].visible and puzzle.wiggles[other].visible
	runner.assert_true(cut, "T7 a second choice restores the first turtle")
	harness.finishes_sounds = true
	harness.settle()
	var real = puzzle.turtles[slot]
	var point = _pixel_for(gateway, RrkTurtleGate.turtle_spot(slot), real)
	harness.finishes_sounds = false
	harness.click(point)
	runner.assert_true(point.x >= 0 and puzzle.wiggle_slot == slot, "T6 clicking a turtle chooses it")
	_close(harness)

func _test_solve(runner: Node) -> void:
	var harness = _ready_gateway(runner)
	var gateway = harness.screen()
	var puzzle = gateway.puzzle
	var slot = puzzle.rules.correct_slot
	var correct = puzzle.corrects[slot]
	var start = gateway.played_clips.size()
	harness.finishes_sounds = false
	_choose(gateway, slot)
	var ok = gateway.locked and puzzle.is_solved and correct.visible and _shown(puzzle) == [false, false, false]
	var clips: Array = [_speak_next(harness)]
	for ii in 3:
		harness.finish_line()
		harness.play_until(func(): return gateway.cast.handle == TlcSoundPool.NO_HANDLE, false)
		clips.append(_speak_next(harness))
	ok = ok and gateway.locked and not puzzle.has_arrived
	harness.finish_line()
	ok = ok and harness.play_until(func(): return puzzle.has_arrived, false)
	ok = ok and not gateway.cast.crow.visible and not gateway.locked and correct.placed_position() == Vector2i(239, 263)
	clips.append(_speak_next(harness))
	var expected = [RrkAssets.P5_GATEWAY_MAT_ANSWER_SOUND, RrkTurtleGate.letter_sound(puzzle.rules.letters[slot])] + RrkAssets.P5_GATEWAY_CROW_RIGHT_SOUNDS + [RrkAssets.P5_GATEWAY_MAT_GO_ON_SOUND]
	runner.assert_true(ok and clips == expected and gateway.played_clips.slice(start) == expected, "T8 the right turtle swims out after the lines: " + str(clips))
	_close(harness)

func _test_crossing(runner: Node) -> void:
	var harness = _ready_gateway(runner)
	var gateway = harness.screen()
	var puzzle = gateway.puzzle
	var early = not puzzle.has_arrived
	gateway.on_hotspot(RrkTurtleGate.CORRECT_SPOT)
	early = early and not gateway.leaving and harness.module.current_route.name == "gateway"
	_choose(gateway, puzzle.rules.correct_slot)
	harness.play_until(func(): return puzzle.has_arrived)
	harness.settle()
	var correct = puzzle.corrects[puzzle.rules.correct_slot]
	harness.click(_pixel_for(gateway, RrkTurtleGate.CORRECT_SPOT, correct))
	var running = gateway.leaving and gateway.locked and gateway.cast.mattie.sequence_name == "Run"
	var rode = harness.play_until(func(): return puzzle.turtle_ride.playing)
	rode = rode and not gateway.cast.mattie.visible and not correct.visible
	harness.play_until(func(): return harness.module.current_route.name == "entrance")
	runner.assert_true(early and running and rode and harness.module.current_route == {"name": "entrance", "path": PATH}, "T9 the turtle carries Mattie to entrance 5 only after the solve")
	_close(harness)

func _test_talkers(runner: Node) -> void:
	var harness = _ready_gateway(runner)
	var gateway = harness.screen()
	var puzzle = gateway.puzzle
	var word = RrkTurtleGate.word_sound(puzzle.rules.picture)
	var start = gateway.played_clips.size()
	gateway.on_hotspot(RrkTurtleGate.PICTURE_SPOT)
	var picture = _lines(harness, start)
	start = gateway.played_clips.size()
	gateway.on_hotspot(RrkGatewayScreen.CROW_SPOT)
	var crow = _lines(harness, start)
	runner.assert_true(picture == [word] and crow == [RrkAssets.P5_GATEWAY_CROW_PROMPT_SOUND, word], "T10 picture and crow say the word")
	start = gateway.played_clips.size()
	gateway.on_hotspot(RrkGatewayScreen.MATTIE_SPOT)
	var unsolved = _lines(harness, start)
	runner.assert_true(unsolved.size() == 1 and RrkAssets.P5_GATEWAY_MAT_HINT_SOUNDS.has(unsolved[0]), "T11 an unsolved hint")
	var session = harness.module.session
	var limit = session.trivia_limit()
	session.record().factoid_id = limit - 1
	var positions: Array = []
	for ii in 2:
		harness.press_spot(RrkGatewayScreen.LENNY_SPOT)
		harness.settle()
		positions.append([session.lenny_position(), gateway.played_clips.back()])
	runner.assert_true(positions == [[limit, RrkAssets.lenny_trivia_sound(limit - 1)], [1, RrkAssets.lenny_trivia_sound(0)]], "T12 Lenny advances and wraps")
	_choose(gateway, puzzle.rules.correct_slot)
	harness.play_until(func(): return puzzle.has_arrived)
	harness.settle()
	start = gateway.played_clips.size()
	gateway.on_hotspot(RrkTurtleGate.PICTURE_SPOT)
	gateway.on_hotspot(RrkGatewayScreen.CROW_SPOT)
	runner.assert_true(_lines(harness, start).is_empty(), "T10 nothing after the solve")
	gateway.on_hotspot(RrkGatewayScreen.MATTIE_SPOT)
	var solved = _lines(harness, start)
	runner.assert_true(solved.size() == 1 and RrkAssets.P5_GATEWAY_MAT_SOLVED_SOUNDS.has(solved[0]), "T11 a solved hint")
	_close(harness)

func _test_animals(runner: Node) -> void:
	var harness = _ready_gateway(runner)
	var gateway = harness.screen()
	var puzzle = gateway.puzzle
	var cases = [
		[RrkTurtleGate.BUOY_SPOT, puzzle.ants, null],
		[RrkTurtleGate.FROG_SPOT, puzzle.frog, null],
		[RrkTurtleGate.FISH_SPOT, puzzle.fish, puzzle.bubble_fish],
		[RrkTurtleGate.SNAKE_SPOT, puzzle.snake, puzzle.bubble_snake],
	]
	for case in cases:
		var player: RrkAnimationPlayer = case[1]
		gateway.on_hotspot(case[0])
		var ok = player.playing and player.visible and (case[2] == null or not case[2].visible)
		ok = ok and harness.play_until(func(): return not player.playing)
		ok = ok and player.visible == (case[0] == RrkTurtleGate.FROG_SPOT) and (case[2] == null or case[2].visible)
		runner.assert_true(ok, "T13 " + case[0] + " plays once and restores")
	var groups: Array = []
	for ii in 3:
		harness.press_spot(RrkTurtleGate.BUTTERFLY_SPOT)
		groups.append(puzzle.butterflies.map(func(group): return group.playing))
		harness.play_until(func(): return puzzle.butterflies.all(func(group): return not group.visible))
	runner.assert_true(groups == [[true, false], [false, true], [true, false]], "T13 butterflies alternate")
	_close(harness)

func _test_idle(runner: Node) -> void:
	var harness = _open(runner, "gateway", _visited)
	var gateway = harness.screen()
	var puzzle = gateway.puzzle
	harness.step(IDLE_TICKS + 2)
	var quiet_while_locked = gateway.last_draw == -1 or not gateway.locked
	harness.settle()
	harness.finishes_sounds = false
	gateway.idle_count = 0
	gateway.last_draw = -1
	harness.step(IDLE_TICKS - 1)
	var early = gateway.last_draw == -1
	harness.step(1)
	runner.assert_true(quiet_while_locked and early and gateway.last_draw >= 0 and gateway.last_draw < 10, "T14 one draw runs after fifteen seconds")
	harness.finishes_sounds = true
	harness.settle()
	harness.play_until(func(): return not puzzle.scratch.playing)
	var draws = [3, 3, 0]
	gateway.draw_source = func(): return draws.pop_front()
	gateway.last_draw = -1
	var ok = gateway.run_idle() == 3 and puzzle.scratch.playing and not puzzle.turtles[2].visible and not puzzle.letters[2].visible
	ok = ok and gateway.run_idle() == 0 and puzzle.ants.playing
	harness.play_until(func(): return not puzzle.scratch.playing)
	ok = ok and _shown(puzzle) == [true, true, true] and not puzzle.scratch.visible
	runner.assert_true(ok, "T14 the scratch hides and restores, and draws never repeat")
	_choose(gateway, puzzle.rules.correct_slot)
	gateway.idle_count = 0
	harness.finishes_sounds = false
	gateway.last_draw = -1
	harness.step(IDLE_TICKS + 2)
	var locked_quiet = gateway.locked and gateway.last_draw == -1
	harness.finishes_sounds = true
	harness.play_until(func(): return puzzle.has_arrived)
	harness.settle()
	draws.assign([3])
	gateway.last_draw = -1
	gateway.run_idle()
	runner.assert_true(locked_quiet and not puzzle.scratch.playing and _shown(puzzle) == [false, false, false], "T14 none while locked and no scratch after the solve")
	_close(harness)

func _test_leaving(runner: Node) -> void:
	for way in ["region", "escape", "android"]:
		var harness = _open(runner)
		var gateway = harness.screen()
		gateway.handle_back()
		harness.press(KEY_ESCAPE)
		var ignored = not gateway.leaving
		harness.settle()
		if way == "region":
			harness.press_spot(RrkGatewayScreen.BACK_SPOT)
		elif way == "escape":
			harness.press(KEY_ESCAPE)
		else:
			harness.module.handle_back()
		var walking = gateway.locked and gateway.cast.mattie.sequence_name == "Leave"
		harness.play_until(func(): return harness.module.current_route.name == "campsite")
		harness.step(CHANGE_TICKS)
		runner.assert_true(ignored and walking and harness.module.current_route == {"name": "campsite", "path": PATH}, "T15 " + way + " walks back to campsite 5")
		_close(harness)
	var saved = _open(runner)
	saved.settle()
	saved.press_spot(RrkGatewayScreen.LENNY_SPOT)
	saved.screen().handle_back()
	saved.play_until(func(): return saved.module.current_route.name == "campsite")
	saved.step(CHANGE_TICKS)
	var stored = RrkSession.load_from(SAVE_DIRECTORY)
	stored.set_active_profile(PLAYER_NAME)
	runner.assert_true(stored.visited(VISITED) and stored.lenny_position() == 1, "T16 leaving saves the visit and Lenny's position")
	_close(saved)

func _test_pop(runner: Node) -> void:
	var harness = _ready_gateway(runner)
	var gateway = harness.screen()
	gateway.on_hotspot(RrkGatewayScreen.CROW_SPOT)
	var music = harness.host.music_player
	gateway.open_pop()
	harness.step(CHANGE_TICKS)
	var opened = harness.module.flow.top_screen() is RrkPopScreen and gateway.cast.paused
	music.stop()
	harness.module.close_overlay()
	harness.step(CHANGE_TICKS)
	var resumed = not gateway.cast.paused and music.current_key() == RrkAssets.gateway_music(PATH) and music.is_looping()
	harness.settle()
	runner.assert_true(opened and resumed and not gateway.locked, "T16 POP pauses, and returning restarts the music")
	_close(harness)

func _test_exit_routes(runner: Node) -> void:
	var exit_routes = preload("res://testing/suites/rrk_exit_routes.gd")
	for route in TurtleRoutes.ROUTES:
		var harness = _open(runner)
		var portal_host = Node.new()
		portal_host.set_script(preload("res://testing/suites/rrk_exit_route_host.gd"))
		portal_host.module = harness.module
		portal_host.game_host = harness.host
		runner.assert_true(exit_routes.new().leave(portal_host, route), "T17 exit route " + route + " leaves the game")
		portal_host.free()
		_close(harness)
