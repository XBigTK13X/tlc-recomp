extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const PathOneTests = preload("res://testing/suites/rrk_path_1_trail_gateway_tests.gd")
const SAVE_DIRECTORY = "user://test_rrk_path_4/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const PATH = 4
const UP = RrkLadderGateRules.Move.UP
const DOWN = RrkLadderGateRules.Move.DOWN
const LEFT = RrkLadderGateRules.Move.LEFT
const RIGHT = RrkLadderGateRules.Move.RIGHT

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_entry(runner)
	_test_lines(runner)
	_test_moves(runner)
	_test_solve(runner)
	_test_depth(runner)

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
	session.mark_visited(3)

func _visited_two(session) -> void:
	session.mark_visited(3)
	session.set_counter(PATH, 9)

func _press(harness: PathOneTests.Harness, move: RrkLadderGateRules.Move) -> void:
	harness.press_spot(RrkLadderGate.arrow_spot(move))

func _place(gateway: RrkGatewayScreen, height: int, position: int) -> void:
	gateway.puzzle.rules.height = height
	gateway.puzzle.rules.position = position

func _cels(puzzle: RrkLadderGate) -> Array:
	return [UP, DOWN, LEFT, RIGHT].map(func(move): return puzzle.arrows[move].current_cel if puzzle.arrows.has(move) else -1)

func _test_entry(runner: Node) -> void:
	for supplies in [0, 9]:
		var harness = _open(runner, "gateway", func(session): session.set_counter(PATH, supplies))
		var gateway = harness.screen()
		var puzzle = gateway.puzzle
		var rules = puzzle.rules
		var ok = gateway.locked and gateway.hotspots.input_locked and gateway.cast.mattie.sequence_name == "Enter"
		ok = ok and rules.two_axis == (supplies == 9) and puzzle.arrows.size() == (4 if supplies == 9 else 2)
		ok = ok and puzzle.ladder.current_cel == rules.height
		var bottom = puzzle.ladder.cel_origin.y + puzzle.ladder.cel_regions[rules.height].size.y
		ok = ok and puzzle.ladder.cel_origin.x == RrkLadderGateRules.ladder_x(rules.position) and bottom == 321
		ok = ok and puzzle.pole.visible and puzzle.pole.placed_position() == Vector2i(461, 277)
		ok = ok and puzzle.trees.map(func(tree): return tree.current_cel) == [0, 1, 2]
		ok = ok and _cels(puzzle) == ([1, 1, 0, 0] if supplies == 9 else [1, 1, -1, -1])
		runner.assert_true(ok, "T3 entry with " + str(supplies) + " supplies shows the ladder and arrows while locked")
		_close(harness)

func _heard(runner: Node, prepare: Callable) -> Array:
	var harness = _open(runner, "gateway", prepare)
	harness.finishes_sounds = false
	var gateway = harness.screen()
	var heard: Array = []
	while harness.play_until(func(): return gateway.cast.handle != TlcSoundPool.NO_HANDLE or not gateway.locked, false) and gateway.locked:
		heard.append([gateway.played_clips.back(), _cels(gateway.puzzle)])
		harness.finish_line()
		harness.play_until(func(): return gateway.cast.handle == TlcSoundPool.NO_HANDLE, false)
		if heard.size() > 4:
			break
	heard.append([not gateway.locked, _cels(gateway.puzzle), harness.module.session.visited(3)])
	_close(harness)
	return heard

func _test_lines(runner: Node) -> void:
	var first = _heard(runner, Callable())
	var expected = [
		[RrkAssets.P4_GATEWAY_MAT_GOAL_SOUND, [1, 1, -1, -1]],
		[RrkAssets.P4_GATEWAY_CROW_FIRST_SOUND, [1, 1, -1, -1]],
		[RrkAssets.P4_GATEWAY_CROW_GOAL_ONE_SOUND, [1, 1, -1, -1]],
		[true, [0, 0, -1, -1], true],
	]
	runner.assert_true(first == expected, "T4 T6 the first visit plays three lines and marks the visit: " + str(first))
	var later = _heard(runner, _visited)
	expected = [[RrkAssets.P4_GATEWAY_CROW_GOAL_ONE_SOUND, [1, 1, -1, -1]], [true, [0, 0, -1, -1], true]]
	runner.assert_true(later == expected, "T5 T6 a later visit plays one goal line: " + str(later))
	for prepare in [_visited_two, func(session): session.set_counter(PATH, 9)]:
		var two = _heard(runner, prepare)
		expected = [
			[RrkAssets.P4_GATEWAY_CROW_GOAL_TWO_SOUND, [1, 1, 0, 0]],
			[RrkAssets.P4_GATEWAY_CROW_GOAL_TWO_B_SOUND, [0, 0, 1, 1]],
			[true, [0, 0, 0, 0], true],
		]
		runner.assert_true(two == expected, "T5 T6 tier two lights the arrows in turn: " + str(two))

func _test_moves(runner: Node) -> void:
	var harness = _open(runner, "gateway", _visited_two)
	harness.settle()
	var gateway = harness.screen()
	var puzzle = gateway.puzzle
	var cases = [
		[0, 1, UP, 1, 1, RrkAssets.P4_GATEWAY_CROW_CLOSER_SOUND],
		[0, 1, DOWN, 0, 1, RrkAssets.P4_GATEWAY_CROW_TOO_LOW_SOUND],
		[3, 5, UP, 3, 5, RrkAssets.P4_GATEWAY_CROW_TOO_HIGH_SOUND],
		[3, 1, DOWN, 2, 1, RrkAssets.P4_GATEWAY_CROW_HEIGHT_RIGHT_SOUND],
		[0, 2, RIGHT, 0, 3, RrkAssets.P4_GATEWAY_CROW_POSITION_RIGHT_SOUND],
		[0, 4, RIGHT, 0, 5, RrkAssets.P4_GATEWAY_CROW_PASSED_SOUND],
		[0, 5, LEFT, 0, 4, RrkAssets.P4_GATEWAY_CROW_CLOSER_SOUND],
	]
	for case in cases:
		_place(gateway, case[0], case[1])
		_press(harness, case[2])
		var size = puzzle.ladder.cel_regions[case[3]].size
		var ok = gateway.locked and puzzle.ladder.current_cel == case[3] and gateway.played_clips.back() == case[5]
		ok = ok and puzzle.ladder.cel_origin == Vector2i(RrkLadderGateRules.ladder_x(case[4]), 321 - size.y)
		_press(harness, UP)
		ok = ok and puzzle.rules.height == case[3]
		harness.settle()
		runner.assert_true(ok and not gateway.locked, "T7 arrow " + str(case[2]) + " from " + str(case.slice(0, 2)) + " moves the ladder and explains")
	_close(harness)

func _test_solve(runner: Node) -> void:
	var harness = _open(runner, "gateway", _visited)
	harness.settle()
	var gateway = harness.screen()
	var puzzle = gateway.puzzle
	var cast = gateway.cast
	var early = not gateway.hotspots.has_spot(RrkGatewayScreen.FORWARD_SPOT)
	_place(gateway, 1, 3)
	harness.finishes_sounds = false
	_press(harness, UP)
	var ok = gateway.locked and puzzle.is_solved and cast.crow.sequence_name == "GetExcited"
	ok = ok and harness.play_until(func(): return cast.handle != TlcSoundPool.NO_HANDLE, false)
	ok = ok and gateway.played_clips.back() == RrkAssets.P4_GATEWAY_CROW_RIGHT_SOUND and cast.crow.sequence_name == "Excited"
	harness.finish_line()
	ok = ok and harness.play_until(func(): return cast.crow.sequence_name == "FlyAway", false)
	ok = ok and not gateway.hotspots.has_spot(RrkGatewayScreen.FORWARD_SPOT)
	ok = ok and harness.play_until(func(): return cast.handle != TlcSoundPool.NO_HANDLE, false)
	ok = ok and gateway.played_clips.back() == RrkAssets.P4_GATEWAY_MAT_AFTER_SOUND and not cast.crow.visible
	ok = ok and gateway.hotspots.has_spot(RrkGatewayScreen.FORWARD_SPOT) and gateway.locked
	harness.finish_line()
	harness.finishes_sounds = true
	harness.settle()
	var spoken = gateway.played_clips.size()
	_press(harness, DOWN)
	ok = ok and puzzle.rules.height == 2 and gateway.played_clips.size() == spoken and not gateway.locked
	runner.assert_true(ok, "T8 the solving move cheers, flies the crow, and ends the arrows")
	harness.press_spot(RrkGatewayScreen.FORWARD_SPOT)
	var walking = gateway.locked and cast.mattie.sequence_name == "GoToCave"
	harness.play_until(func(): return harness.module.current_route.name == "entrance")
	runner.assert_true(early and walking and harness.module.current_route == {"name": "entrance", "path": PATH}, "T9 the cave leads to entrance 4 only after the solve")
	_close(harness)

func _test_depth(runner: Node) -> void:
	var harness = _open(runner, "gateway", _visited)
	var gateway = harness.screen()
	harness.settle()
	var spots = [gateway.hotspots.spot_at(Vector2(125, 320)), gateway.hotspots.spot_at(Vector2(170, 360)), gateway.hotspots.spot_at(Vector2(170, 400))]
	runner.assert_true(spots == ["moose", RrkGatewayScreen.MATTIE_SPOT, RrkGatewayScreen.BACK_SPOT], "the moose stands before Mattie, and the way back lies over her feet " + str(spots))
	_close(harness)
