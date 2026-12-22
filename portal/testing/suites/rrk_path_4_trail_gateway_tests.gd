extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const PathOneTests = preload("res://testing/suites/rrk_path_1_trail_gateway_tests.gd")
const LadderRoutes = preload("res://testing/suites/rrk_exit_route_ladder.gd")

const SAVE_DIRECTORY = "user://test_rrk_path_4/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const IDLE_TICKS = 130
const PATH = 4
const ANIMALS = ["frog", "goat", "moose", "bird", "squirrel"]
const UP = RrkLadderGateRules.Move.UP
const DOWN = RrkLadderGateRules.Move.DOWN
const LEFT = RrkLadderGateRules.Move.LEFT
const RIGHT = RrkLadderGateRules.Move.RIGHT

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_trail(runner)
	_test_entry(runner)
	_test_lines(runner)
	_test_moves(runner)
	_test_solve(runner)
	_test_leaving(runner)
	_test_clicks(runner)
	_test_animals(runner)
	_test_idle(runner)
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
	session.mark_visited(3)

func _visited_two(session) -> void:
	session.mark_visited(3)
	session.set_counter(PATH, 9)

func _press(harness: PathOneTests.Harness, move: RrkLadderGateRules.Move) -> void:
	harness.press_spot(RrkLadderGate.arrow_spot(move))

func _place(gateway: RrkGatewayScreen, height: int, position: int) -> void:
	gateway.puzzle.rules.height = height
	gateway.puzzle.rules.position = position

func _pixel_for(gateway: RrkGatewayScreen, spot_name: String, player: RrkAnimationPlayer) -> Vector2:
	var size = player.cel_regions[player.current_cel].size
	for offset_y in size.y:
		for offset_x in size.x:
			var point = Vector2(player.cel_origin + Vector2i(offset_x, offset_y))
			if player.current_cel_pixel(point) and gateway.hotspots.spot_at(point) == spot_name:
				return point
	return Vector2(-1, -1)

func _back_point(gateway: RrkGatewayScreen) -> Vector2:
	var region = RrkAssets.P4_GATEWAY_BACK_REGION
	for offset_y in range(0, region.size.y, 4):
		for offset_x in range(0, region.size.x, 4):
			var point = Vector2(region.position + Vector2i(offset_x, offset_y))
			if gateway.hotspots.spot_at(point) == RrkGatewayScreen.BACK_SPOT:
				return point
	return Vector2(-1, -1)

func _cels(puzzle: RrkLadderGate) -> Array:
	return [UP, DOWN, LEFT, RIGHT].map(func(move): return puzzle.arrows[move].current_cel if puzzle.arrows.has(move) else -1)

func _test_trail(runner: Node) -> void:
	var harness = _open(runner, "trail")
	var trail = harness.trail()
	var music = harness.host.music_player
	var ok = trail != null and harness.module.stage.background_key == RrkAssets.trail_background(PATH)
	ok = ok and trail.walker.sequence_name == "away"
	ok = ok and music.current_key() == RrkAssets.trail_music(PATH) and not music.is_looping()
	var reached = harness.play_until(func(): return harness.screen() != null)
	runner.assert_true(ok and reached and harness.module.current_route == {"name": "gateway", "path": PATH}, "T1 T2 trail 4 walks with its music to gateway 4")
	harness.module.replace_screen("trail", PATH)
	harness.step(CHANGE_TICKS)
	harness.click(Vector2(100, 100))
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.screen() != null, "T2 a click skips the walk")
	_close(harness)
	var quiet = _open(runner, "trail", func(session): session.set_music_enabled(false))
	var silent = quiet.host.music_player == null or quiet.host.music_player.current_key() != RrkAssets.trail_music(PATH)
	runner.assert_true(silent, "T1 no trail music with music off")
	_close(quiet)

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

func _test_leaving(runner: Node) -> void:
	for way in ["region", "escape", "android"]:
		var harness = _open(runner, "gateway", _visited)
		var gateway = harness.screen()
		gateway.handle_back()
		harness.press(KEY_ESCAPE)
		harness.press_spot(RrkGatewayScreen.BACK_SPOT)
		var ignored = not gateway.leaving
		harness.settle()
		if way == "region":
			harness.click(_back_point(gateway))
		elif way == "escape":
			harness.press(KEY_ESCAPE)
		else:
			harness.module.handle_back()
		var walking = gateway.locked and gateway.cast.mattie.sequence_name == "GoBack"
		harness.play_until(func(): return harness.module.current_route.name == "campsite")
		harness.step(CHANGE_TICKS)
		runner.assert_true(ignored and walking and harness.module.current_route == {"name": "campsite", "path": PATH}, "T10 " + way + " walks back to campsite 4")
		_close(harness)
	var saved = _open(runner)
	saved.settle()
	saved.press_spot(RrkGatewayScreen.LENNY_SPOT)
	saved.screen().handle_back()
	saved.play_until(func(): return saved.module.current_route.name == "campsite")
	saved.step(CHANGE_TICKS)
	var stored = RrkSession.load_from(SAVE_DIRECTORY)
	stored.set_active_profile(PLAYER_NAME)
	runner.assert_true(stored.visited(3) and stored.lenny_position() == 1, "T15 leaving saves the visit and Lenny's position")
	_close(saved)

func _test_clicks(runner: Node) -> void:
	for tier_two in [false, true]:
		var harness = _open(runner, "gateway", _visited_two if tier_two else _visited)
		harness.settle()
		var gateway = harness.screen()
		var spoken: Array = []
		for spot_name in [RrkGatewayScreen.CROW_SPOT, RrkGatewayScreen.MATTIE_SPOT]:
			gateway.on_hotspot(spot_name)
			harness.play_until(func(): return gateway.cast.handle != TlcSoundPool.NO_HANDLE, false)
			spoken.append(gateway.played_clips.back())
			harness.finish_line()
			if spot_name == RrkGatewayScreen.MATTIE_SPOT:
				harness.play_until(func(): return gateway.cast.mattie.sequence_name == "TailWag", false)
				spoken.append(gateway.cast.mattie.sequence_name)
			harness.settle()
		gateway.puzzle.is_solved = true
		gateway.on_hotspot(RrkGatewayScreen.MATTIE_SPOT)
		harness.play_until(func(): return gateway.cast.handle != TlcSoundPool.NO_HANDLE, false)
		spoken.append(gateway.played_clips.back())
		var help = RrkAssets.P4_GATEWAY_CROW_HELP_TWO_SOUND if tier_two else RrkAssets.P4_GATEWAY_CROW_HELP_ONE_SOUND
		var ok = spoken == [help, RrkAssets.P4_GATEWAY_MAT_HINT_SOUND, "TailWag", RrkAssets.P4_GATEWAY_MAT_AFTER_SOUND]
		runner.assert_true(ok and gateway.locked, "T11 crow and Mattie click lines, tier two " + str(tier_two) + ": " + str(spoken))
		harness.settle()
		var session = harness.module.session
		var limit = session.trivia_limit()
		session.record().factoid_id = limit - 1
		var positions: Array = []
		var unlocked = true
		for ii in 2:
			harness.press_spot(RrkGatewayScreen.LENNY_SPOT)
			unlocked = unlocked and not gateway.locked
			harness.settle()
			positions.append([session.lenny_position(), gateway.played_clips.back()])
		runner.assert_true(unlocked and positions == [[limit, RrkAssets.lenny_trivia_sound(limit - 1)], [1, RrkAssets.lenny_trivia_sound(0)]], "T13 Lenny advances and wraps without locking")
		_close(harness)

func _test_animals(runner: Node) -> void:
	var harness = _open(runner, "gateway", _visited)
	harness.settle()
	var gateway = harness.screen()
	for animal in ANIMALS:
		var player = gateway.cast.props[animal].player
		if animal in ["bird", "squirrel"]:
			harness.press_spot(animal)
		else:
			harness.click(_pixel_for(gateway, animal, player))
		var ok = player.playing and player.sequence_name == ("bird" if animal == "bird" else "Animate") and not gateway.locked
		var height = gateway.puzzle.rules.height
		_press(harness, DOWN if height > 0 else UP)
		ok = ok and gateway.puzzle.rules.height == height
		ok = ok and harness.play_until(func(): return not player.playing) and player.placement_index == 0
		runner.assert_true(ok, "T12 the " + animal + " plays once while the arrows wait")
	_close(harness)

func _test_idle(runner: Node) -> void:
	var harness = _open(runner, "gateway", _visited)
	var gateway = harness.screen()
	harness.finishes_sounds = false
	harness.step(IDLE_TICKS + 2)
	var quiet_while_locked = gateway.last_draw == -1
	harness.finishes_sounds = true
	harness.settle()
	harness.finishes_sounds = false
	gateway.idle_count = 0
	harness.step(IDLE_TICKS - 1)
	var early = gateway.last_draw == -1
	harness.step(1)
	runner.assert_true(quiet_while_locked and early and gateway.last_draw >= 0 and gateway.last_draw < 5, "T14 one animal plays after thirteen quiet seconds")
	var draws = [0, 1, 2, 3, 4]
	gateway.draw_source = func(): return draws.pop_front()
	var ok = true
	for value in 5:
		harness.play_until(func(): return not gateway.puzzle.is_animal_playing())
		gateway.idle_count = 0
		gateway.last_draw = -1
		ok = ok and gateway.run_idle() == value and gateway.cast.props[ANIMALS[value]].player.playing
	draws.assign([4, 4, 1])
	ok = ok and gateway.run_idle() == 1
	gateway.on_hotspot(RrkGatewayScreen.CROW_SPOT)
	ok = ok and gateway.run_idle() == -1
	runner.assert_true(ok, "T14 draws play each animal, never repeat, and wait while the crow speaks")
	_close(harness)

func _test_pop(runner: Node) -> void:
	var harness = _open(runner, "gateway", _visited)
	var gateway = harness.screen()
	harness.settle()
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
	runner.assert_true(opened and resumed and not gateway.locked, "T15 POP pauses, and returning restarts the music and finishes the line")
	_close(harness)

func _test_exit_routes(runner: Node) -> void:
	var exit_routes = preload("res://testing/suites/rrk_exit_routes.gd")
	for route in LadderRoutes.ROUTES:
		var harness = _open(runner)
		var portal_host = Node.new()
		portal_host.set_script(preload("res://testing/suites/rrk_exit_route_host.gd"))
		portal_host.module = harness.module
		portal_host.game_host = harness.host
		runner.assert_true(exit_routes.new().leave(portal_host, route), "T16 exit route " + route + " leaves the game")
		portal_host.free()
		_close(harness)
