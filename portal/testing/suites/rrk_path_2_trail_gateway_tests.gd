extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const PathOneTests = preload("res://testing/suites/rrk_path_1_trail_gateway_tests.gd")
const SAVE_DIRECTORY = "user://test_rrk_path_2/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const BLINK_TICKS = 20
const PATH = 2

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_entry(runner)
	_test_visits(runner)
	_test_wrong_block(runner)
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
	session.mark_visited(3)

func _visited_four(session) -> void:
	session.mark_visited(3)
	session.set_counter(PATH, 9)

func _test_entry(runner: Node) -> void:
	for supplies in [0, 9]:
		var harness = _open(runner, "gateway", func(session): session.set_counter(PATH, supplies))
		var gateway = harness.screen()
		var puzzle = gateway.puzzle
		var count = 2 if supplies == 0 else 4
		var ok = gateway.locked and gateway.hotspots.input_locked and gateway.cast.mattie.sequence_name == "MatEnterFrom2A"
		ok = ok and puzzle.choices.size() == count and puzzle.stairs.size() == 5 and not puzzle.preview.visible
		for height_id in 5:
			ok = ok and puzzle.stairs[height_id].visible == (height_id != puzzle.rules.missing)
			ok = ok and puzzle.stairs[height_id].current_cel == height_id
		ok = ok and puzzle.stairs[0].placed_position() == Vector2i(98, 225) and puzzle.stairs[4].placed_position() == Vector2i(0, 194)
		for slot in count:
			var height_id = puzzle.rules.choices[slot]
			ok = ok and puzzle.choices[slot].current_cel == height_id
			ok = ok and puzzle.choices[slot].placed_position() == Vector2i(325 + 50 * slot, 150 + [31, 58, 83, 109, 1][height_id])
		runner.assert_true(ok, "T2 entry with " + str(count) + " choices shows four stairs while locked")
		_close(harness)

func _test_visits(runner: Node) -> void:
	var harness = _open(runner)
	var gateway = harness.screen()
	var session = harness.module.session
	var music = harness.host.music_player
	runner.assert_true(music.current_key() == RrkAssets.gateway_music(PATH) and music.is_looping(), "gateway music loops")
	harness.play_until(func(): return gateway.cast.current.get("actor", "") == RrkGatewayCast.MATTIE and gateway.cast.current.get("phase", "") == "talk", false)
	var locked_in_lines = gateway.locked
	harness.settle()
	var lines = [RrkAssets.P2_GATEWAY_MAT_GOAL_SOUND, RrkAssets.P2_GATEWAY_CROW_FIRST_SOUND]
	runner.assert_true(locked_in_lines and not gateway.locked and gateway.played_clips == lines and session.visited(3), "T3 the first visit stays locked through two lines and marks the visit")
	_close(harness)
	var later = _open(runner, "gateway", _visited)
	var screen = later.screen()
	later.play_until(func(): return not screen.locked, false)
	runner.assert_true(screen.played_clips == [RrkAssets.P2_GATEWAY_CROW_AGAIN_SOUND], "T4 a later visit unlocks after the entry and the crow speaks")
	_close(later)

func _test_wrong_block(runner: Node) -> void:
	var harness = _open(runner, "gateway", _visited_four)
	harness.settle()
	var gateway = harness.screen()
	var puzzle = gateway.puzzle
	var rules = puzzle.rules
	harness.finishes_sounds = false
	for slot in rules.choices.size():
		if slot == rules.target:
			continue
		harness.settle()
		var picked = rules.choices[slot]
		gateway.on_hotspot(RrkStairGate.choice_spot(slot))
		var expected_position = puzzle.stairs[rules.missing].placed_position() + Vector2i(0, RrkAssets.P2_GATEWAY_PREVIEW_OFFSET[rules.missing][picked])
		var line = RrkAssets.P2_GATEWAY_CROW_TOO_TALL_SOUND if RrkStairGateRules.height_rank(picked) < RrkStairGateRules.height_rank(rules.missing) else RrkAssets.P2_GATEWAY_CROW_TOO_SHORT_SOUND
		var ok = gateway.locked and not puzzle.choices[slot].visible and puzzle.preview.visible and puzzle.preview.current_cel == picked
		ok = ok and puzzle.preview.placed_position() == expected_position and gateway.played_clips.back() == line
		harness.step(5)
		ok = ok and not puzzle.preview.visible
		harness.step(5)
		ok = ok and puzzle.preview.visible
		harness.step(BLINK_TICKS - 11)
		ok = ok and gateway.locked
		harness.step(1)
		ok = ok and not gateway.locked and not puzzle.preview.visible and puzzle.choices[slot].visible
		runner.assert_true(ok, "T5 wrong choice " + str(slot) + " blinks in the gap and returns")
	_close(harness)

func _test_solve(runner: Node) -> void:
	var harness = _open(runner, "gateway", _visited)
	harness.settle()
	var gateway = harness.screen()
	var puzzle = gateway.puzzle
	var cast = gateway.cast
	runner.assert_true(not gateway.hotspots.has_spot(RrkGatewayScreen.FORWARD_SPOT), "T7 no through region before the solve")
	var slot = puzzle.rules.target
	var choice = puzzle.choices[slot]
	harness.click(Vector2(choice.cel_origin + Vector2i(12, choice.cel_regions[choice.current_cel].size.y / 2)))
	var ok = gateway.locked and puzzle.is_solved and puzzle.stairs[puzzle.rules.missing].visible and not choice.visible
	var seen: Array = []
	harness.play_until(func():
		if cast.crow.playing and cast.crow.sequence_name == "CrowFlyAway2B" and seen.is_empty():
			seen.append(gateway.locked)
		return not gateway.locked)
	ok = ok and seen == [true] and not cast.crow.visible
	harness.settle()
	ok = ok and gateway.played_clips.slice(-2) == [RrkAssets.P2_GATEWAY_CROW_RIGHT_SOUND, RrkAssets.P2_GATEWAY_MAT_GO_ON_SOUND]
	runner.assert_true(ok, "T6 the right block fills the gap, the crow cheers and flies, and Mattie speaks")
	harness.press_spot(RrkGatewayScreen.FORWARD_SPOT)
	var walking = gateway.locked and cast.mattie.sequence_name == "Mat2Bto2C"
	harness.play_until(func(): return harness.module.current_route.name == "entrance")
	runner.assert_true(walking and harness.module.current_route == {"name": "entrance", "path": PATH}, "T7 the through region leads to entrance 2")
	_close(harness)
