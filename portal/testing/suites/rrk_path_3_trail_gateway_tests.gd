extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const PathOneTests = preload("res://testing/suites/rrk_path_1_trail_gateway_tests.gd")
const BridgeRoutes = preload("res://testing/suites/rrk_exit_route_bridge.gd")

const SAVE_DIRECTORY = "user://test_rrk_path_3/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const IDLE_TICKS = 140
const PATH = 3

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_trail(runner)
	_test_entry(runner)
	_test_visits(runner)
	_test_wrong_pile(runner)
	_test_solve(runner)
	_test_leaving(runner)
	_test_clicks(runner)
	_test_props(runner)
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
	session.mark_visited(6)

func _visited_large(session) -> void:
	session.mark_visited(6)
	session.set_counter(PATH, 9)

func _wrong_slot(rules: RrkBridgeGateRules) -> int:
	return (rules.correct_slot + 1) % 3

func _pixel_of(player: RrkAnimationPlayer) -> Vector2:
	var size = player.cel_regions[player.current_cel].size
	for offset_y in range(size.y / 2, size.y):
		for offset_x in size.x:
			var point = Vector2(player.cel_origin + Vector2i(offset_x, offset_y))
			if point.x >= 0 and player.current_cel_pixel(point):
				return point
	return Vector2(-1, -1)

func _test_trail(runner: Node) -> void:
	var harness = _open(runner, "trail")
	var trail = harness.trail()
	var music = harness.host.music_player
	var ok = trail != null and harness.module.stage.background_key == RrkAssets.trail_background(PATH)
	ok = ok and trail.walker.sequence_name == "Away" and trail.walker.sound_pool == null
	ok = ok and music.current_key() == RrkAssets.trail_music(PATH) and not music.is_looping()
	var reached = harness.play_until(func(): return harness.screen() != null)
	runner.assert_true(ok and reached and harness.module.current_route == {"name": "gateway", "path": PATH}, "T1 trail 3 walks with its music to gateway 3")
	harness.module.replace_screen("trail", PATH)
	harness.step(CHANGE_TICKS)
	harness.click(Vector2(100, 100))
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.screen() != null, "T1 a click skips the walk")
	_close(harness)
	var quiet = _open(runner, "trail", func(session): session.set_music_enabled(false))
	var silent = quiet.host.music_player == null or quiet.host.music_player.current_key() != RrkAssets.trail_music(PATH)
	runner.assert_true(silent and quiet.trail().walker.sound_pool == null, "T1 no trail music with music off")
	_close(quiet)

func _test_entry(runner: Node) -> void:
	for supplies in [0, 9]:
		var harness = _open(runner, "gateway", func(session): session.set_counter(PATH, supplies))
		var gateway = harness.screen()
		var puzzle = gateway.puzzle
		var rules = puzzle.rules
		var ok = gateway.locked and gateway.hotspots.input_locked and gateway.cast.mattie.sequence_name == "Enter"
		ok = ok and (rules.missing() >= 4 if supplies == 9 else rules.missing() <= 4)
		for board_cel in 10:
			ok = ok and puzzle.boards[board_cel].visible != rules.missing_boards.has(board_cel)
			ok = ok and puzzle.boards[board_cel].current_cel == board_cel
		ok = ok and puzzle.boards[0].placed_position() == Vector2i(197, 259) and puzzle.boards[9].placed_position() == Vector2i(442, 146)
		for slot in 3:
			ok = ok and puzzle.piles[slot].visible and puzzle.cards[slot].visible
			ok = ok and puzzle.piles[slot].current_cel == 6 - rules.numbers[slot] and puzzle.cards[slot].current_cel == 13 + rules.numbers[slot]
			ok = ok and puzzle.piles[slot].placed_position() == [Vector2i(-20, 240), Vector2i(-40, 310), Vector2i(-60, 380)][slot]
			ok = ok and puzzle.cards[slot].placed_position() == [Vector2i(120, 254), Vector2i(110, 323), Vector2i(100, 390)][slot]
		runner.assert_true(ok, "T2 entry with " + str(supplies) + " supplies shows the broken bridge while locked")
		_close(harness)

func _test_visits(runner: Node) -> void:
	var harness = _open(runner)
	var gateway = harness.screen()
	var session = harness.module.session
	var music = harness.host.music_player
	runner.assert_true(music.current_key() == RrkAssets.gateway_music(PATH) and music.is_looping(), "gateway 3 music loops")
	harness.play_until(func(): return gateway.cast.current.get("actor", "") == RrkGatewayCast.MATTIE and gateway.cast.current.get("phase", "") == "talk", false)
	var locked_in_lines = gateway.locked
	harness.settle()
	var lines = [RrkAssets.P3_GATEWAY_MAT_GOAL_SOUND, RrkAssets.P3_GATEWAY_CROW_FIRST_SOUND, RrkAssets.P3_GATEWAY_CROW_GOAL_SOUND]
	runner.assert_true(locked_in_lines and not gateway.locked and gateway.played_clips == lines and session.visited(6), "T3 the first visit stays locked through three lines")
	_close(harness)
	var later = _open(runner, "gateway", _visited)
	var screen = later.screen()
	later.play_until(func(): return not screen.played_clips.is_empty(), false)
	var held = screen.locked
	later.settle()
	runner.assert_true(held and not screen.locked and screen.played_clips == [RrkAssets.P3_GATEWAY_CROW_GOAL_SOUND], "T4 a later visit stays locked through one crow line")
	_close(later)

func _test_wrong_pile(runner: Node) -> void:
	var harness = _open(runner, "gateway", _visited_large)
	harness.settle()
	var gateway = harness.screen()
	var puzzle = gateway.puzzle
	var rules = puzzle.rules
	for slot in 3:
		if slot == rules.correct_slot:
			continue
		harness.settle()
		harness.play_until(func(): return not puzzle.dust.visible)
		var piece = puzzle.cards[slot] if slot == _wrong_slot(rules) else puzzle.piles[slot]
		var home = puzzle.piles[slot].placed_position()
		harness.click(_pixel_of(piece))
		var line = RrkAssets.P3_GATEWAY_CROW_TOO_MANY_SOUND if rules.numbers[slot] > rules.missing() else RrkAssets.P3_GATEWAY_CROW_TOO_FEW_SOUND
		var ok = gateway.locked and puzzle.piles[slot].placed_position() == Vector2i(home.x, 150) and gateway.played_clips.back() == line
		ok = ok and gateway.cast.crow.sequence_name == "SayWrong" and not puzzle.dust.visible
		harness.settle()
		ok = ok and not gateway.locked and puzzle.piles[slot].placed_position() == home
		ok = ok and puzzle.dust.visible and puzzle.dust.sequence_name == "Dust2" and puzzle.dust.anchor_origin == Vector2i(0, home.y)
		runner.assert_true(ok, "T5 wrong slot " + str(slot) + " lifts the pile, explains, and drops it")
	_close(harness)

func _test_solve(runner: Node) -> void:
	var harness = _open(runner, "gateway", _visited_large)
	harness.settle()
	var gateway = harness.screen()
	var puzzle = gateway.puzzle
	var rules = puzzle.rules
	var cast = gateway.cast
	var nearest = puzzle.boards[0]
	var early = not gateway.hotspots.has_spot(RrkGatewayScreen.FORWARD_SPOT)
	harness.click(_pixel_of(nearest))
	runner.assert_true(early and not gateway.leaving, "T7 neither the across region nor a board works before the solve")
	var slot = rules.correct_slot
	var home_x = puzzle.piles[slot].placed_position().x
	gateway.on_hotspot(RrkBridgeGate.choice_spot(slot))
	var ok = gateway.locked and puzzle.is_solved and puzzle.piles[slot].placed_position() == Vector2i(home_x, 150)
	harness.finishes_sounds = false
	var order = rules.mend_order()
	for step_index in rules.missing():
		ok = ok and not puzzle.boards[order[step_index]].visible
		harness.step(5)
		ok = ok and puzzle.boards[order[step_index]].visible
		var left = rules.missing() - step_index - 1
		if left > 0:
			ok = ok and puzzle.piles[slot].current_cel == 6 - left and puzzle.piles[slot].visible
		else:
			ok = ok and not puzzle.piles[slot].visible
	runner.assert_true(ok, "T6 the boards mend farthest first while the pile counts down")
	harness.play_until(func(): return not gateway.locked)
	ok = gateway.played_clips.slice(-2) == [RrkAssets.P3_GATEWAY_CROW_RIGHT_SOUND, RrkAssets.P3_GATEWAY_MAT_GO_ON_SOUND]
	ok = ok and not cast.crow.visible and (puzzle.piles + puzzle.cards).all(func(piece): return not piece.visible)
	runner.assert_true(ok, "T6 the crow cheers and flies, then Mattie speaks and the piles are gone")
	_close(harness)
	for way in ["region", "board"]:
		var crossing = _open(runner, "gateway", _visited)
		crossing.settle()
		var screen = crossing.screen()
		screen.on_hotspot(RrkBridgeGate.choice_spot(screen.puzzle.rules.correct_slot))
		crossing.play_until(func(): return screen.puzzle.is_crossable and not screen.locked)
		crossing.settle()
		if way == "region":
			crossing.press_spot(RrkGatewayScreen.FORWARD_SPOT)
		else:
			crossing.click(_pixel_of(screen.puzzle.boards[0]))
		var walking = screen.locked and screen.cast.mattie.sequence_name == "GotoP3c"
		crossing.play_until(func(): return crossing.module.current_route.name == "entrance")
		runner.assert_true(walking and crossing.module.current_route == {"name": "entrance", "path": PATH}, "T7 the " + way + " leads to entrance 3")
		_close(crossing)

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
			harness.press_spot(RrkGatewayScreen.BACK_SPOT)
		elif way == "escape":
			harness.press(KEY_ESCAPE)
		else:
			harness.module.handle_back()
		var walking = gateway.locked and gateway.cast.mattie.sequence_name == "GotoP3a"
		harness.play_until(func(): return harness.module.current_route.name == "campsite")
		harness.step(CHANGE_TICKS)
		runner.assert_true(ignored and walking and harness.module.current_route == {"name": "campsite", "path": PATH}, "T8 " + way + " walks back to campsite 3")
		_close(harness)
	var saved = _open(runner)
	saved.settle()
	saved.press_spot(RrkGatewayScreen.LENNY_SPOT)
	saved.screen().handle_back()
	saved.play_until(func(): return saved.module.current_route.name == "campsite")
	saved.step(CHANGE_TICKS)
	var stored = RrkSession.load_from(SAVE_DIRECTORY)
	stored.set_active_profile(PLAYER_NAME)
	runner.assert_true(stored.visited(6) and stored.lenny_position() == 1, "T13 leaving saves the visit and Lenny's position")
	_close(saved)

func _test_clicks(runner: Node) -> void:
	var harness = _open(runner, "gateway", _visited)
	harness.settle()
	var gateway = harness.screen()
	var spoken: Array = []
	var locked: Array = []
	for spot_name in [RrkGatewayScreen.CROW_SPOT, RrkGatewayScreen.MATTIE_SPOT]:
		gateway.on_hotspot(spot_name)
		harness.play_until(func(): return gateway.cast.handle != TlcSoundPool.NO_HANDLE, false)
		spoken.append(gateway.played_clips.back())
		locked.append(gateway.locked)
		harness.settle()
		locked.append(gateway.locked)
	gateway.puzzle.is_solved = true
	gateway.on_hotspot(RrkGatewayScreen.MATTIE_SPOT)
	harness.play_until(func(): return gateway.cast.handle != TlcSoundPool.NO_HANDLE, false)
	spoken.append(gateway.played_clips.back())
	var ok = spoken == [RrkAssets.P3_GATEWAY_CROW_HELP_SOUND, RrkAssets.P3_GATEWAY_MAT_HINT_SOUND, RrkAssets.P3_GATEWAY_MAT_AFTER_SOUND]
	runner.assert_true(ok and locked == [true, false, true, false] and gateway.locked, "T9 crow and Mattie click lines lock input")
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
	runner.assert_true(unlocked and positions == [[limit, RrkAssets.lenny_trivia_sound(limit - 1)], [1, RrkAssets.lenny_trivia_sound(0)]], "T10 Lenny advances and wraps without locking")
	_close(harness)

func _test_props(runner: Node) -> void:
	var harness = _open(runner, "gateway", _visited)
	harness.settle()
	var gateway = harness.screen()
	var order: Array = []
	var ok = true
	for prop_name in ["frog", "turtle", "rope", "squirrel", "squirrel", "squirrel", "squirrel"]:
		var player = gateway.cast.props[prop_name].player
		harness.click(_pixel_of(player))
		order.append(player.sequence_name)
		ok = ok and player.playing and not gateway.locked
		ok = ok and harness.play_until(func(): return not player.playing)
	runner.assert_true(ok and order == ["Animate", "Animate", "Animate", "Click1", "Click2", "Click3", "Click1"], "T11 props play and the squirrel takes turns")
	_close(harness)

func _test_idle(runner: Node) -> void:
	var harness = _open(runner, "gateway", _visited)
	var gateway = harness.screen()
	harness.finishes_sounds = false
	harness.step(IDLE_TICKS + 2)
	var quiet_while_locked = gateway.last_draw == -1
	harness.settle()
	gateway.idle_count = 0
	harness.step(IDLE_TICKS - 1)
	var early = gateway.last_draw == -1
	harness.step(1)
	runner.assert_true(quiet_while_locked and early and gateway.last_draw >= 0 and gateway.last_draw < 4, "T12 one idle action runs after fourteen unlocked seconds")
	var draws = [0, 1, 2, 3]
	gateway.draw_source = func(): return draws.pop_front()
	var names = ["turtle", "rope", "frog", "squirrel"]
	var ok = true
	for value in 4:
		harness.play_until(func(): return not gateway.cast.props[names[value]].player.playing)
		gateway.last_draw = -1
		ok = ok and gateway.run_idle() == value and gateway.cast.props[names[value]].player.playing
	harness.play_until(func(): return not gateway.cast.props.rope.player.playing)
	draws.assign([3, 3, 1])
	ok = ok and gateway.run_idle() == 1
	gateway.on_hotspot(RrkGatewayScreen.CROW_SPOT)
	ok = ok and gateway.run_idle() == -1
	runner.assert_true(ok, "T12 draws press props, never repeat, and nothing runs while someone speaks")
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
	var resumed = not gateway.cast.paused and music.current_key() == RrkAssets.gateway_music(PATH)
	harness.settle()
	runner.assert_true(opened and resumed and not gateway.locked, "T13 POP pauses, and returning restarts the music and finishes the line")
	_close(harness)

func _test_exit_routes(runner: Node) -> void:
	var exit_routes = preload("res://testing/suites/rrk_exit_routes.gd")
	for route in BridgeRoutes.ROUTES:
		var harness = _open(runner)
		var portal_host = Node.new()
		portal_host.set_script(preload("res://testing/suites/rrk_exit_route_host.gd"))
		portal_host.module = harness.module
		portal_host.game_host = harness.host
		runner.assert_true(exit_routes.new().leave(portal_host, route), "T14 exit route " + route + " leaves the game")
		portal_host.free()
		_close(harness)
