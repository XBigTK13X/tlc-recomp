extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const Routes = preload("res://testing/suites/rrk_exit_route_get_your_bearings.gd")

const SAVE_DIRECTORY = "user://test_rrk_get_your_bearings/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrkGetYourBearingsScreen:
		return module.flow.base_screen() as RrkGetYourBearingsScreen

	func play_until(condition: Callable) -> bool:
		return Routes.play(screen(), host.sound_pool, condition)

	func settle() -> bool:
		return play_until(func(): return not screen().locked)

	func clips_after(start: int) -> Array:
		return screen().played_clips.slice(start)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_layout(runner)
	_test_first_clue(runner)
	_test_misses(runner)
	_test_find(runner)
	_test_characters(runner)
	_test_idle(runner)
	_test_exits(runner)
	_test_exit_routes(runner)

func _open(runner: Node, counter: int = 0, music: bool = true, practice_level: int = 0) -> Harness:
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
	session.set_counter(4, counter)
	session.mark_visited(RrkAssets.GET_YOUR_BEARINGS_VISITED_INDEX)
	session.mark_intro_played(4)
	if practice_level > 0:
		session.practice = true
		session.set_practice_level(4, practice_level)
	harness.module.show_screen("skill_site", 4)
	harness.step(CHANGE_TICKS)
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _clue_clip(screen: RrkGetYourBearingsScreen) -> String:
	return RrkAssets.GET_YOUR_BEARINGS_CLUE_SOUND_PREFIX + str(RrkAssets.GET_YOUR_BEARINGS_CLUE_SOUND_BASE + screen.rules.current_clue(screen.current_round).sound)

func _clue_cells(screen: RrkGetYourBearingsScreen) -> Array:
	return RrkGetYourBearingsRules.highlight_cells(screen.current_round.level, screen.rules.current_clue(screen.current_round).kind)

func _same(left: Array, right: Array) -> bool:
	var first = left.duplicate()
	var second = right.duplicate()
	first.sort()
	second.sort()
	return first == second

func _test_layout(runner: Node) -> void:
	for level in range(1, 5):
		var harness = _open(runner, (level - 1) * 3)
		var screen = harness.screen()
		var board = screen.board
		var size = RrkGetYourBearingsRules.grid_size(level)
		runner.assert_eq(screen.stage.background_key, RrkAssets.GET_YOUR_BEARINGS_BACKGROUND, "S1 backdrop at level %d" % level)
		runner.assert_eq(board.tiles.size(), size * size, "S1 cells at level %d" % level)
		var corner = Vector2i(size, size)
		runner.assert_true(board.tiles[corner].cel_origin == RrkGetYourBearingsRules.tile_point(level, corner), "S1 tile position at level %d" % level)
		runner.assert_eq(board.containers[Vector2i.ONE].current_cel, 0, "S1 first container cel at level %d" % level)
		runner.assert_eq(board.containers[corner].current_cel, 4, "S1 last container cel at level %d" % level)
		for number in RrkGetYourBearingsRules.landmarks(level):
			var cell: Vector2i = RrkGetYourBearingsRules.landmarks(level)[number]
			runner.assert_eq(board.containers[cell].current_cel, RrkAssets.GET_YOUR_BEARINGS_LANDMARK_CELS[number], "S1 landmark %d at level %d" % [number, level])
		runner.assert_eq([board.row_labels.size(), board.column_labels.size()], [[0, 0], [5, 0], [6, 6], [6, 6]][level - 1], "S1 labels at level %d" % level)
		runner.assert_eq([screen.baby.sequence_name, screen.mattie.sequence_name], ["PointNoneTalk", "Idle"], "S1 characters at level %d" % level)
		runner.assert_true(screen.papa.current_cel == 0 and screen.list_sign.visible and not screen.special_item.visible, "S1 Papa, sign, and no special item at level %d" % level)
		runner.assert_eq(harness.host.music_player.current_key(), RrkAssets.GET_YOUR_BEARINGS_MUSIC, "S1 music at level %d" % level)
		_close(harness)
	var quiet = _open(runner, 0, false)
	runner.assert_true(quiet.host.music_player.is_idle(), "S1 music stays off when disabled")
	_close(quiet)

func _test_first_clue(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	runner.assert_true(screen.locked, "S2 input is locked during the entry line")
	runner.assert_eq(screen.played_clips, [RrkAssets.GET_YOUR_BEARINGS_BABY_SOUNDS["03"]], "S2 the entry line plays first")
	runner.assert_true(harness.play_until(func(): return screen.played_clips.size() > 1), "S2 the clue follows")
	runner.assert_eq(screen.played_clips[1], _clue_clip(screen), "S2 clue clip")
	var clue = screen.rules.current_clue(screen.current_round)
	var pose = "Point" + RrkGetYourBearingsRules.pose_for(1, clue.letter)
	runner.assert_eq([screen.talker.current.gesture, screen.baby.sequence_name], [pose, pose + "Talk"], "S2 gesture then talk")
	for ii in 6:
		screen.advance_animation(Routes.FRAME_MILLISECONDS)
	runner.assert_eq(screen.baby.sequence_name, pose + "Talk", "S2 the talk loops while the clip plays")
	runner.assert_true(_same(screen.board.highlighted_cells(), _clue_cells(screen)), "S2 clue highlight")
	harness.settle()
	runner.assert_eq(screen.baby.sequence_name, "Idle", "S2 Baby Bear rests")
	_close(harness)

func _test_misses(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	harness.settle()
	var cell = Routes.wrong_cell(screen)
	var start = screen.played_clips.size()
	harness.click(Vector2(screen.board.containers[cell].cel_origin + screen.board.containers[cell].cel_regions[screen.board.containers[cell].current_cel].size / 2))
	runner.assert_true(not screen.board.containers[cell].visible, "S3 the wrong container disappears")
	runner.assert_eq(screen.current_round.clue_index, 1, "S3 next clue")
	runner.assert_true(screen.locked, "S3 input locks")
	harness.click(Vector2(screen.mattie.cel_origin) + Vector2(50, 80))
	runner.assert_true(harness.play_until(func(): return screen.played_clips.size() > start), "S3 the clue clip follows the gesture")
	runner.assert_eq(harness.clips_after(start), [_clue_clip(screen)], "S3 clicks are ignored while the clue plays")
	harness.settle()
	runner.assert_true(not screen.locked, "S3 input unlocks when the queue ends")
	screen.current_round.misses = 0
	var landmark: Vector2i = RrkGetYourBearingsRules.landmarks(1)[2]
	start = screen.played_clips.size()
	screen.choose(landmark)
	runner.assert_eq(harness.clips_after(start), [RrkAssets.GET_YOUR_BEARINGS_BABY_SOUNDS["11"]], "S4 landmark line")
	runner.assert_true(screen.board.highlighted_cells().has(landmark), "S4 the landmark highlights")
	harness.settle()
	screen.current_round.hiding = Vector2i(1, 5)
	screen.current_round.clues.assign([RrkGetYourBearingsClue.new(1, 1, "u")])
	screen.current_round.clue_index = 0
	screen.current_round.misses = 1
	start = screen.played_clips.size()
	screen.choose(Vector2i(3, 5))
	runner.assert_eq(harness.clips_after(start), [RrkAssets.GET_YOUR_BEARINGS_HIGHLIGHT_SOUND], "S4 narrowing sound")
	runner.assert_true(screen.board.highlighted_cells().has(Vector2i(5, 1)), "S4 rows above light")
	harness.settle()
	screen.choose(Vector2i(4, 5))
	runner.assert_true(not screen.board.highlighted_cells().has(Vector2i(5, 1)), "S4 the next cell click clears the hint")
	_close(harness)

func _test_find(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	harness.settle()
	var first_round = screen.current_round
	var start = screen.played_clips.size()
	screen.choose(first_round.hiding)
	runner.assert_true(screen.locked and screen.board.clock.current_cel >= 0, "S5 the find locks and shows the clock")
	runner.assert_true(screen.board.clock.placed_position() == RrkGetYourBearingsRules.clock_point(1, first_round.hiding), "S5 clock at the cell")
	runner.assert_true(harness.play_until(func(): return screen.papa.sequence_name == "Yawn2"), "S5 Papa yawns")
	runner.assert_true(harness.play_until(func(): return screen.current_round != first_round), "S5 a new board")
	runner.assert_eq(harness.clips_after(start).slice(0, 2), [RrkAssets.GET_YOUR_BEARINGS_CLOCK_SOUND, RrkAssets.GET_YOUR_BEARINGS_BABY_SOUNDS["29"]], "S5 no-reward sounds")
	runner.assert_true(screen.board.clock.current_cel < 0 and screen.board.tiles.size() == 25, "S5 the board is rebuilt")
	harness.settle()
	runner.assert_eq(screen.played_clips.back(), _clue_clip(screen), "S5 the new clue is spoken")
	runner.assert_eq(screen.session().counter(4), 0, "S5 nothing is earned")
	_close(harness)

func _test_characters(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	harness.settle()
	var expected = [RrkAssets.GET_YOUR_BEARINGS_BABY_SOUNDS["09"], _clue_clip(screen), RrkAssets.GET_YOUR_BEARINGS_BABY_SOUNDS["09"]]
	var start = screen.played_clips.size()
	for ii in expected.size():
		screen.click_baby()
		harness.settle()
	runner.assert_eq(harness.clips_after(start), expected, "S6 Baby Bear alternates offer and clue")
	start = screen.played_clips.size()
	screen.click_mattie()
	runner.assert_true(harness.play_until(func(): return screen.played_clips.size() > start), "S6 Mattie starts to talk")
	runner.assert_eq(harness.clips_after(start), [RrkAssets.GET_YOUR_BEARINGS_MATTIE_SOUNDS["01"]], "S6 Mattie line")
	harness.settle()
	start = screen.played_clips.size()
	harness.click(Vector2(RrkAssets.GET_YOUR_BEARINGS_GIGGLE_REGION.get_center()))
	runner.assert_true(harness.clips_after(start).size() == 1 and RrkAssets.CAMP_COMMON_GIGGLE_SOUNDS.has(screen.played_clips.back()), "S6 giggle")
	_close(harness)

func _test_idle(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	var waiting = int(RrkAssets.GET_YOUR_BEARINGS_IDLE_MILLISECONDS / TlcSequence.MILLISECONDS_PER_TICK) + 1
	for ii in waiting:
		screen.on_tick()
	runner.assert_eq(screen.last_idle, 0, "S7 no idle reminder while locked")
	harness.settle()
	var previous = 0
	var repeated = false
	for ii in 40:
		screen.idle(screen._draw_idle())
		repeated = repeated or screen.last_idle == previous
		previous = screen.last_idle
		harness.settle()
	runner.assert_true(not repeated, "S7 the idle choice never repeats")
	for ii in waiting:
		screen.on_tick()
	runner.assert_true(screen.last_idle != previous, "S7 the reminder fires after the wait")
	_close(harness)

func _test_exits(runner: Node) -> void:
	for way in ["edge", "escape", "back"]:
		var harness = _open(runner)
		var screen = harness.screen()
		_leave_by(harness, way)
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.screen() == screen, "S8 %s does nothing while locked" % way)
		harness.settle()
		_leave_by(harness, way)
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.module.flow.base_screen() is RrkEntranceScreen, "S8 %s goes to the entrance" % way)
		_close(harness)
	var listed = _open(runner)
	listed.settle()
	var sign_screen = listed.screen()
	listed.click(Vector2(sign_screen.list_sign.cel_origin + sign_screen.list_sign.cel_regions[0].size / 2))
	listed.step(CHANGE_TICKS)
	runner.assert_true(listed.module.flow.top_screen() is RrkSuppliesListScreen, "S8 the list sign pushes the supplies list")
	_close(listed)
	var practiced = _open(runner, 0, true, 2)
	practiced.settle()
	practiced.screen().handle_back()
	practiced.step(CHANGE_TICKS)
	runner.assert_true(practiced.module.flow.base_screen() is RrkPracticeScreen, "S8 practice leaves to practice")
	_close(practiced)

func _leave_by(harness: Harness, way: String) -> void:
	if way == "edge":
		harness.click(Vector2(10, 100))
	elif way == "escape":
		harness.press(KEY_ESCAPE)
	else:
		harness.module.handle_back()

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
