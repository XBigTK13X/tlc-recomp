extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const PathOneTests = preload("res://testing/suites/rrk_path_1_trail_gateway_tests.gd")

const SAVE_DIRECTORY = "user://test_rrk_path_2/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const IDLE_TICKS = 150
const BLINK_TICKS = 20
const PATH = 2

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_trail(runner)
	_test_entry(runner)
	_test_visits(runner)
	_test_wrong_block(runner)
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
	session.mark_visited(3)

func _visited_four(session) -> void:
	session.mark_visited(3)
	session.set_counter(PATH, 9)

func _test_trail(runner: Node) -> void:
	var harness = _open(runner, "trail")
	var trail = harness.trail()
	var music = harness.host.music_player
	var ok = trail != null and harness.module.stage.background_key == RrkAssets.trail_background(PATH)
	ok = ok and trail.walker.sequence_name == "AwaySeq2A" and music.current_key() == RrkAssets.trail_music(PATH)
	var reached = harness.play_until(func(): return harness.screen() != null)
	runner.assert_true(ok and reached and harness.module.current_route == {"name": "gateway", "path": PATH}, "T1 trail 2 walks with its music to gateway 2")
	harness.module.replace_screen("trail", PATH)
	harness.step(CHANGE_TICKS)
	harness.click(Vector2(600, 20))
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.screen() != null, "T1 a click skips the walk")
	_close(harness)
	var quiet = _open(runner, "trail", func(session): session.set_music_enabled(false))
	runner.assert_true(quiet.host.music_player == null or quiet.host.music_player.current_key() != RrkAssets.trail_music(PATH), "T1 no trail music with music off")
	_close(quiet)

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
		var walking = gateway.locked and gateway.cast.mattie.sequence_name == "MatExit2B"
		harness.play_until(func(): return harness.module.current_route.name == "campsite")
		harness.step(CHANGE_TICKS)
		runner.assert_true(ignored and walking and harness.module.current_route == {"name": "campsite", "path": PATH}, "T8 " + way + " walks back to campsite 2")
		_close(harness)
	var saved = _open(runner)
	saved.settle()
	saved.press_spot(RrkGatewayScreen.LENNY_SPOT)
	saved.screen().handle_back()
	saved.play_until(func(): return saved.module.current_route.name == "campsite")
	saved.step(CHANGE_TICKS)
	var stored = RrkSession.load_from(SAVE_DIRECTORY)
	stored.set_active_profile(PLAYER_NAME)
	runner.assert_true(stored.visited(3) and stored.lenny_position() == 1, "T13 leaving saves the visit and Lenny's position")
	_close(saved)

func _test_clicks(runner: Node) -> void:
	var harness = _open(runner, "gateway", _visited)
	harness.settle()
	var gateway = harness.screen()
	gateway.on_hotspot(RrkGatewayScreen.CROW_SPOT)
	var ok = gateway.played_clips.back() == RrkAssets.P2_GATEWAY_CROW_HELP_SOUND
	var spoken: Array = []
	for ii in 3:
		harness.settle()
		gateway.on_hotspot(RrkGatewayScreen.MATTIE_SPOT)
		spoken.append(gateway.played_clips.back())
	ok = ok and spoken == [RrkAssets.P2_GATEWAY_MAT_HINT_A_SOUND, RrkAssets.P2_GATEWAY_MAT_HINT_B_SOUND, RrkAssets.P2_GATEWAY_MAT_HINT_A_SOUND]
	harness.settle()
	gateway.puzzle.is_solved = true
	gateway.on_hotspot(RrkGatewayScreen.MATTIE_SPOT)
	ok = ok and gateway.played_clips.back() == RrkAssets.P2_GATEWAY_MAT_AFTER_SOUND
	runner.assert_true(ok, "T9 the crow explains and Mattie alternates hints until the solve")
	harness.settle()
	var session = harness.module.session
	var limit = session.trivia_limit()
	session.record().factoid_id = limit - 1
	var positions: Array = []
	for ii in 2:
		harness.press_spot(RrkGatewayScreen.LENNY_SPOT)
		harness.settle()
		positions.append([session.lenny_position(), gateway.played_clips.back()])
	runner.assert_true(positions == [[limit, RrkAssets.lenny_trivia_sound(limit - 1)], [1, RrkAssets.lenny_trivia_sound(0)]], "T10 Lenny advances and wraps")
	_close(harness)

func _test_props(runner: Node) -> void:
	var harness = _open(runner, "gateway", _visited)
	harness.settle()
	var gateway = harness.screen()
	var props = gateway.cast.props
	var skunk = props.skunk.player
	var ok = not skunk.visible
	var order: Dictionary = {}
	for prop_name in ["hat", "lantern", "pie", "rock", "skunk"]:
		var prop = props[prop_name]
		ok = ok and (prop.still == null or (prop.still.visible and not prop.player.visible))
		order[prop_name] = []
		for ii in 3:
			harness.press_spot(prop_name)
			order[prop_name].append(prop.player.sequence_name)
			ok = ok and prop.player.visible and (prop.still == null or not prop.still.visible)
			var index = prop.player.placement_index
			harness.frame()
			harness.press_spot(prop_name)
			ok = ok and prop.player.placement_index >= index and prop.player.sequence_name == order[prop_name][ii]
			ok = ok and harness.play_until(func(): return not prop.player.playing)
	var expected = {"hat": ["Frisbee", "Frisbee", "Frisbee"], "lantern": ["LanternOn", "LanternOff", "LanternOn"], "pie": ["PieAnim", "PieAnim", "PieAnim"], "rock": ["Rock", "Rock2", "Rock"], "skunk": ["Skunk", "Skunk", "Skunk"]}
	runner.assert_true(ok and order == expected and not skunk.visible and not gateway.locked, "T11 props swap in, ignore presses while playing, alternate, and the skunk hides")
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
	runner.assert_true(quiet_while_locked and early and gateway.last_draw >= 0, "T12 one idle action runs after fifteen unlocked seconds")
	var draws = [0, 1, 2, 3, 4, 5, 6, 7]
	gateway.draw_source = func(): return draws.pop_front()
	var names = ["pie", "skunk", "rock", "hat", "lantern"]
	var ok = true
	for value in 8:
		harness.settle()
		gateway.last_draw = -1
		var clips = gateway.played_clips.size()
		ok = ok and gateway.run_idle() == value
		if value < names.size():
			ok = ok and gateway.cast.props[names[value]].player.playing
		elif value == 5:
			ok = ok and gateway.played_clips.back() in RrkAssets.P2_GATEWAY_MAT_HINT_SOUNDS
		elif value == 6:
			ok = ok and gateway.played_clips.back() == RrkAssets.P2_GATEWAY_CROW_HELP_SOUND
		else:
			ok = ok and gateway.played_clips.size() == clips and gateway.cast.mattie.sequence_name == "Tail"
	harness.settle()
	gateway.puzzle.is_solved = true
	draws.assign([6])
	var before = gateway.played_clips.size()
	gateway.run_idle()
	ok = ok and gateway.played_clips.size() == before
	gateway.on_hotspot(RrkGatewayScreen.CROW_SPOT)
	ok = ok and gateway.run_idle() == -1
	runner.assert_true(ok, "T12 each draw does its action and nothing runs while someone speaks")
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
	runner.assert_true(opened and resumed, "T13 POP pauses, and returning restarts the music")
	_close(harness)

func _test_exit_routes(runner: Node) -> void:
	var exit_routes = preload("res://testing/suites/rrk_exit_routes.gd")
	for route in preload("res://testing/suites/rrk_exit_route_stair_gate.gd").ROUTES:
		var harness = _open(runner)
		var portal_host = Node.new()
		portal_host.set_script(preload("res://testing/suites/rrk_exit_route_host.gd"))
		portal_host.module = harness.module
		portal_host.game_host = harness.host
		runner.assert_true(exit_routes.new().leave(portal_host, route), "T14 exit route " + route + " leaves the game")
		portal_host.free()
		_close(harness)
