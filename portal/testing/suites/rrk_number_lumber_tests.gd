extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const Routes = preload("res://testing/suites/rrk_exit_route_number_lumber.gd")
const Phase = RrkNumberLumberScreen.Phase

const SAVE_DIRECTORY = "user://test_rrk_number_lumber/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrkNumberLumberScreen:
		return module.flow.base_screen() as RrkNumberLumberScreen

	func play_until(condition: Callable) -> bool:
		return Routes.play(screen(), host.sound_pool, condition)

	func settle() -> bool:
		return play_until(func(): return not screen().locked)

	func lay(board: RrkNumberLumberBoard) -> void:
		screen().lay(board)
		settle()

	func clips_after(start: int) -> Array:
		return screen().played_clips.slice(start)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_layout(runner)
	_test_pieces(runner)
	_test_turn(runner)
	_test_jumps(runner)
	_test_transfers(runner)
	_test_crossing(runner)
	_test_characters(runner)
	_test_exits(runner)
	_test_exit_routes(runner)

func _open(runner: Node, practice_level: int = 0, music: bool = true) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrk", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.finishes_sounds = false
	harness.module = RrkModule.new()
	harness.start_module()
	var session = harness.module.session
	session.create_profile(PLAYER_NAME)
	session.set_active_profile(PLAYER_NAME)
	session.set_music_enabled(music)
	if practice_level > 0:
		session.practice = true
		session.set_practice_level(3, practice_level)
	harness.module.show_screen("skill_site", 3)
	harness.step(CHANGE_TICKS)
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_layout(runner: Node) -> void:
	for level in range(1, 5):
		var harness = _open(runner, level)
		var screen = harness.screen()
		runner.assert_eq(screen.stage.background_key, RrkAssets.NUMBER_LUMBER_BACKGROUND, "B1 backdrop at level %d" % level)
		runner.assert_true(screen.mattie.player.sequence_name == "Default", "B1 Mattie waits at level %d" % level)
		runner.assert_true(screen.players.any(func(player): return player.sequence_name == "Position"), "B1 basket at level %d" % level)
		var grids = screen.river.grids.filter(func(grid): return grid.visible).size()
		runner.assert_eq(grids, 3 if level >= 3 else 2, "B1 grids at level %d" % level)
		runner.assert_eq(screen.river.level_sign.current_cel, level - 1, "B1 level sign frame at level %d" % level)
		runner.assert_eq(screen.river.waiting_jetski.sequence_name, "ShowRow4" if level >= 3 else "ShowRow3", "B1 jet ski at level %d" % level)
		runner.assert_eq(screen.river.slices.size(), [4, 6, 4, 3][level - 1], "B1 button count at level %d" % level)
		runner.assert_eq(screen.river.disc.current_cel, [0, 5, 0, 16][level - 1], "B1 disc frame at level %d" % level)
		for count in screen.river.slices:
			var button: Dictionary = RrkAssets.NUMBER_LUMBER_SLICES[level - 1][count]
			var slice: RrkAnimationPlayer = screen.river.slices[count]
			runner.assert_true(slice.current_cel == button.frame and slice.cel_origin == button.position, "B1 slice %d at level %d" % [count, level])
		runner.assert_eq(harness.host.music_player.current_key(), RrkAssets.NUMBER_LUMBER_MUSIC, "B1 music plays when enabled")
		_close(harness)
	var quiet = _open(runner, 0, false)
	runner.assert_true(quiet.host.music_player.is_idle(), "B1 music stays off when disabled")
	_close(quiet)

func _test_pieces(runner: Node) -> void:
	var table: Dictionary = {}
	for level in range(1, 5):
		var harness = _open(runner, level)
		var screen = harness.screen()
		table = screen.words().table(RrkAssets.TABLE_NUMBER_LUMBER)
		var first: Dictionary = table["levels"][level - 1]["layouts"][0]
		var river = screen.river
		var turtle_cells = first["turtles"].map(func(cell): return int(cell))
		var grass_cells = first["grass"].map(func(cell): return int(cell))
		var log_cells = first["logs"].map(func(cell): return int(cell))
		runner.assert_true(_same(river.logs.keys(), log_cells), "B2 logs at level %d" % level)
		runner.assert_true(_same(river.turtles.keys(), turtle_cells), "B2 turtles at level %d" % level)
		runner.assert_true(_same(river.grasses.keys(), grass_cells), "B2 grass at level %d" % level)
		var expected_stones = range(1, screen.board.cells + 1).filter(func(cell): return not turtle_cells.has(cell) and not grass_cells.has(cell))
		runner.assert_true(_same(river.stones.keys(), expected_stones), "B2 stones under rocks and logs at level %d" % level)
		runner.assert_true(river.stones[1].anchor_origin == RrkNumberLumberRules.cell_point(1), "B2 a stone sits at its cell point")
		for index in table["levels"][level - 1]["layouts"].size():
			screen.deal_board()
			var played = river.logs.values().all(func(piece): return piece.sequence_name.ends_with("Up"))
			played = played and river.turtles.values().all(func(piece): return piece.sequence_name.begins_with("Row"))
			played = played and river.grasses.values().all(func(piece): return piece.sequence_name.ends_with("Up"))
			runner.assert_true(played, "B2 layout %d of level %d has a sequence for every piece" % [index, level])
		_close(harness)

func _same(left: Array, right: Array) -> bool:
	var first = left.duplicate()
	var second = right.duplicate()
	first.sort()
	second.sort()
	return first == second

func _test_turn(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	runner.assert_true(screen.locked and not screen.babs.jumper.visible, "B3 input is locked while Babs wades in")
	harness.settle()
	runner.assert_true(screen.babs.jumper.visible and screen.babs.position == 0, "B3 Babs waits at the start")
	harness.lay(Routes.board_of([], [], []))
	harness.click(Vector2(RrkAssets.NUMBER_LUMBER_DISC_POSITION) + Vector2(1, 1))
	harness.click(Vector2(screen.river.slices[4].cel_origin))
	runner.assert_true(not screen.locked, "B3 the disc and transparent pixels do nothing")
	var start = screen.played_clips.size()
	var point = _opaque_point(screen.river.slices[3])
	harness.click(point)
	runner.assert_true(screen.locked and screen.mattie.active, "B3 a slice click locks and Mattie speaks")
	harness.settle()
	var expected = [RrkAssets.NUMBER_LUMBER_NUMBER_SOUNDS[2]] + RrkAssets.NUMBER_LUMBER_COUNT_SOUNDS.slice(0, 3)
	runner.assert_eq(harness.clips_after(start), expected, "B3 Mattie says the number and Babs counts")
	runner.assert_true(screen.babs.position == 3 and not screen.locked, "B3 Babs rests after three jumps")
	_close(harness)

func _opaque_point(player: RrkAnimationPlayer) -> Vector2:
	var size = player.cel_regions[player.current_cel].size
	var center = Vector2(player.cel_origin) + Vector2(size) / 2.0
	var best = center
	var best_distance = INF
	for yy in size.y:
		for xx in size.x:
			var point = Vector2(player.cel_origin + Vector2i(xx, yy))
			var distance = point.distance_squared_to(center)
			if distance < best_distance and player.current_cel_pixel(point):
				best = point
				best_distance = distance
	return best

func _test_jumps(runner: Node) -> void:
	var names: Array = []
	var origins: Array = []
	for position in [0, 5, 6, 7, 8, 14, 15, 16, 23, 24, 25]:
		var plan = RrkNumberLumberBabs.jump_plan(position)
		names.append(plan.jump)
		origins.append(plan.origin.x)
	runner.assert_eq(names, ["Jump1", "Jump1", "JumpTrans1", "JumpTrans1b", "Jump2", "JumpTrans2", "Jump2bTrans", "Jump3", "Trans3Jump", "Trans3bJump", "Jump4"], "B4 jump sequence by position")
	runner.assert_eq(origins, [147, 527, 603, 0, 519, 159, 0, 168, 504, 0, 455], "B4 jump origin by position")
	var harness = _open(runner, 3)
	var screen = harness.screen()
	harness.settle()
	harness.lay(Routes.board_of([], [], [], 3))
	for case in [[5, "Trans1Start"], [7, "Trans1Turn2"], [22, "Trans3Start"]]:
		screen.babs.position = case[0]
		screen.choose(1)
		harness.settle()
		runner.assert_eq(screen.babs.jumper.sequence_name, case[1], "B4 turning pose at position %d" % (case[0] + 1))
	for case in [[14, "Trans2Stop"], [15, "Trans2bStop"], [24, ""], [26, "End4"]]:
		screen.babs.position = case[0]
		screen.choose(1)
		harness.settle()
		var shown = screen.babs.jumper.sequence_name
		runner.assert_eq(shown, case[1] if case[1] != "" else "Trans3bJump", "B4 landing from position %d" % case[0])
	_close(harness)

func _test_transfers(runner: Node) -> void:
	var harness = _open(runner, 4)
	var screen = harness.screen()
	harness.settle()
	harness.lay(Routes.board_of([2], [], []))
	screen.choose(1)
	runner.assert_true(harness.play_until(func(): return screen.babs.runner.playing), "B5 a log starts the run")
	runner.assert_true(not screen.babs.jumper.visible and screen.babs.runner.sequence_name == "RunRow1", "B5 the running Babs replaces the jumping one")
	harness.settle()
	runner.assert_eq(screen.babs.position, 13, "B5 the log carries Babs forward a row")
	runner.assert_true(screen.babs.runner.position == Vector2.ZERO and not screen.babs.runner.visible, "B5 the carry offset is undone")
	for case in [[9, 1], [17, 8], [26, 17]]:
		var position: int = case[0] + 4 if case[0] == 9 else case[0]
		harness.lay(Routes.board_of([], [position + 1], [], 3))
		screen.babs.position = position - 1
		screen.choose(1)
		harness.settle()
		runner.assert_eq(screen.babs.position, RrkNumberLumberRules.turtle_target(position), "B5 the turtle at %d takes Babs back" % position)
		runner.assert_true(screen.river.turtles[position + 1].visible and not screen.babs.carrier.visible, "B5 the turtle returns after the ride")
	harness.lay(Routes.board_of([], [], [3, 11, 20], 3))
	screen.choose(2)
	harness.settle()
	runner.assert_true(screen.babs.position in [10, 19], "B5 grass flings Babs to another grass")
	runner.assert_true(screen.babs.jumper.visible and not screen.locked, "B5 Babs rests on the grass")
	harness.lay(Routes.board_of([6, 10], [], [], 4))
	screen.babs.position = 4
	screen.choose(1)
	harness.settle()
	runner.assert_eq(screen.babs.position, 21, "B5 a log onto a log carries Babs twice")
	_close(harness)

func _test_crossing(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	harness.settle()
	var first = screen.board
	screen.babs.position = RrkNumberLumberRules.SHORT_FINISH - 1
	screen.choose(4)
	runner.assert_true(harness.play_until(func(): return screen.phase == Phase.CROSSING), "B6 reaching the last place ends the crossing")
	runner.assert_true(screen.babs.jumps_left > 0 and not screen.river.waiting_jetski.visible, "B6 the waiting jet ski hides with jumps left over")
	runner.assert_true(harness.play_until(func(): return screen.talking_babs.player.sequence_name == "FarShore"), "B6 Babs plays on the far shore")
	runner.assert_true(screen.river.stones[1].sequence_name == "Row1Down", "B6 the board sinks")
	runner.assert_true(harness.play_until(func(): return screen.board != first), "B6 the next board is dealt")
	var layouts: Array = screen.words().table(RrkAssets.TABLE_NUMBER_LUMBER)["levels"][0]["layouts"]
	runner.assert_true(_same(screen.board.log_cells, layouts[1]["logs"].map(func(cell): return int(cell))), "B6 the next board takes the next layout")
	harness.settle()
	runner.assert_true(screen.babs.position == 0 and screen.babs.jumper.visible, "B6 Babs is back at the start")
	_close(harness)

func _test_characters(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	harness.settle()
	var start = screen.played_clips.size()
	harness.click(_opaque_point(screen.mattie.player))
	runner.assert_true(screen.locked, "B7 Mattie locks while speaking")
	harness.settle()
	runner.assert_eq(harness.clips_after(start), [RrkAssets.NUMBER_LUMBER_MATTIE_CLICK_SOUND], "B7 Mattie click line")
	start = screen.played_clips.size()
	harness.click(Vector2(RrkAssets.NUMBER_LUMBER_GIGGLE_REGION.get_center()))
	runner.assert_true(not screen.locked and harness.clips_after(start)[0] in RrkAssets.CAMP_COMMON_GIGGLE_SOUNDS, "B7 giggle without a lock")
	_close(harness)

func _test_exits(runner: Node) -> void:
	for practice_level in [0, 1]:
		var harness = _open(runner, practice_level)
		harness.press(KEY_ESCAPE)
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.screen() != null and not harness.screen().leaving, "B8 Escape is ignored while locked")
		harness.settle()
		harness.press(KEY_ESCAPE)
		harness.step(CHANGE_TICKS)
		var expected = "practice" if practice_level > 0 else "entrance"
		runner.assert_eq(harness.module.current_route.name, expected, "B8 Escape leaves to " + expected)
		_close(harness)
	var harness = _open(runner)
	harness.settle()
	harness.click(Vector2(RrkAssets.NUMBER_LUMBER_BACK_REGION.get_center()))
	harness.step(CHANGE_TICKS)
	runner.assert_eq(harness.module.current_route.name, "entrance", "B8 the back region leaves to the entrance")
	_close(harness)

func _test_exit_routes(runner: Node) -> void:
	for route in Routes.ROUTES:
		var harness = _open(runner)
		var routes = preload("res://testing/suites/rrk_exit_routes.gd").new()
		var portal_host = Node.new()
		portal_host.set_script(preload("res://testing/suites/rrk_exit_route_host.gd"))
		portal_host.module = harness.module
		portal_host.game_host = harness.host
		runner.assert_true(routes.leave(portal_host, route), "exit route " + route + " leaves the game")
		portal_host.free()
		_close(harness)
