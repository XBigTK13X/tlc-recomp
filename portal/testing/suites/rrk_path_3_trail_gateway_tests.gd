extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const PathOneTests = preload("res://testing/suites/rrk_path_1_trail_gateway_tests.gd")
const SAVE_DIRECTORY = "user://test_rrk_path_3/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const PATH = 3

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_entry(runner)
	_test_visits(runner)
	_test_wrong_pile(runner)
	_test_solve(runner)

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
