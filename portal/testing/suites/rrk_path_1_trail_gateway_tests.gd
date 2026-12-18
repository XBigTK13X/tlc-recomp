extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrk_path_1/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const FRAME_MILLISECONDS = 125
const FRAME_LIMIT = 600
const IDLE_TICKS = 120

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrkGatewayScreen:
		return module.flow.base_screen() as RrkGatewayScreen

	func trail() -> RrkTrailScreen:
		return module.flow.base_screen() as RrkTrailScreen

	func press_spot(spot_name: String) -> void:
		var rect = module.flow.base_screen().hotspots.spot_rect(spot_name)
		click(Vector2(rect.get_center()))

	func finish_line() -> void:
		var gateway = screen()
		if gateway == null:
			return
		for handle in [gateway.cast.handle, gateway.cast.lenny_handle]:
			if handle != TlcSoundPool.NO_HANDLE:
				host.sound_pool.stop(handle)

	func frame(finishes: bool = true) -> void:
		var current = module.flow.base_screen()
		if current != null and current.has_method("advance_animation"):
			current.advance_animation(FRAME_MILLISECONDS)
		if finishes:
			finish_line()

	func play_until(condition: Callable, finishes: bool = true) -> bool:
		for ii in FRAME_LIMIT:
			if condition.call():
				return true
			frame(finishes)
			step()
		return condition.call()

	func settle() -> bool:
		return play_until(func(): return screen() != null and not screen().locked and not screen().cast.is_anyone_playing())

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_trail(runner)
	_test_entry(runner)
	_test_visits(runner)
	_test_wrong_key(runner)
	_test_solve(runner)
	_test_leaving(runner)
	_test_clicks(runner)
	_test_idle(runner)
	_test_pop(runner)

func _open(runner: Node, screen_name: String = "gateway", prepare: Callable = Callable()) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrk", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = RrkModule.new()
	harness.start_module()
	var session = harness.module.session
	session.create_profile(PLAYER_NAME)
	session.set_active_profile(PLAYER_NAME)
	if prepare.is_valid():
		prepare.call(session)
	harness.module.replace_screen(screen_name, 1)
	harness.step(CHANGE_TICKS)
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _visited(session) -> void:
	session.mark_visited(0)

func _visited_four(session) -> void:
	session.mark_visited(0)
	session.set_counter(1, 6)

func _wrong_key(gateway: RrkGatewayScreen, result: int = -1) -> int:
	var rules = gateway.puzzle.rules
	for ii in rules.key_count:
		if ii != rules.target and (result < 0 or rules.judge(ii) == result):
			return ii
	return -1

func _test_trail(runner: Node) -> void:
	var harness = _open(runner, "trail")
	var trail = harness.trail()
	var music = harness.host.music_player
	var ok = trail != null and harness.module.stage.background_key == RrkAssets.trail_background(1)
	ok = ok and trail.walker.sequence_name == "Away" and music.current_key() == RrkAssets.trail_music(1) and not music.is_looping()
	runner.assert_true(ok, "T1 the trail shows its backdrop, walks, and plays the music once")
	trail.handle_back()
	harness.press(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.trail() == trail and not trail.allows_pop, "T3 the trail ignores back and has no POP")
	var reached = harness.play_until(func(): return harness.screen() != null)
	runner.assert_true(reached, "T2 the trail goes to the gateway when the walk ends")
	harness.module.replace_screen("trail", 1)
	harness.step(CHANGE_TICKS)
	harness.click(Vector2(600, 20))
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.screen() != null, "T2 a click skips the walk")
	_close(harness)
	var quiet = _open(runner, "trail", func(session): session.set_music_enabled(false))
	runner.assert_true(quiet.host.music_player == null or quiet.host.music_player.current_key() != RrkAssets.trail_music(1), "T1 no trail music with music off")
	_close(quiet)

func _test_entry(runner: Node) -> void:
	for supplies in [0, 6]:
		var harness = _open(runner, "gateway", func(session): session.set_counter(1, supplies))
		var gateway = harness.screen()
		var puzzle = gateway.puzzle
		var count = 3 if supplies == 0 else 4
		var ok = gateway.locked and gateway.hotspots.input_locked and gateway.cast.mattie.sequence_name == "Enter"
		ok = ok and puzzle.rules.key_count == count and puzzle.lock.current_cel == puzzle.rules.target_shape() and puzzle.lock.visible
		ok = ok and puzzle.lock.placed_position() == RrkAssets.P1_GATEWAY_LOCK_POSITION
		for ii in 4:
			ok = ok and puzzle.keys[ii].visible == (ii < count)
			ok = ok and puzzle.keys[ii].placed_position() == RrkAssets.P1_GATEWAY_KEY_POSITIONS[ii]
		var shown = harness.module.stage.palette_material.get_shader_parameter("palette_texture").get_image()
		var expected = RrkKeyGateRules.lock_palette(harness.pack.palette_bytes(RrkAssets.gateway_background(1)), puzzle.rules.target_color())
		ok = ok and shown.get_data() == expected
		runner.assert_true(ok, "T4 entry with " + str(count) + " keys shows the lock and keys while locked")
		_close(harness)

func _test_visits(runner: Node) -> void:
	var harness = _open(runner)
	var gateway = harness.screen()
	var session = harness.module.session
	var music = harness.host.music_player
	runner.assert_true(music.current_key() == RrkAssets.gateway_music(1) and music.is_looping(), "gateway music loops")
	harness.play_until(func(): return gateway.cast.current.get("actor", "") == RrkGatewayCast.MATTIE and gateway.cast.current.get("phase", "") == "talk", false)
	var locked_in_lines = gateway.locked
	harness.settle()
	var lines = [RrkAssets.P1_GATEWAY_MAT_GOAL_SOUND, RrkAssets.P1_GATEWAY_CROW_FIRST_A_SOUND, RrkAssets.P1_GATEWAY_CROW_FIRST_B_SOUND]
	runner.assert_true(locked_in_lines and not gateway.locked and gateway.played_clips == lines and session.visited(0), "T5 the first visit stays locked through three lines and marks the visit")
	_close(harness)
	for prepare in [_visited, _visited_four]:
		var later = _open(runner, "gateway", prepare)
		var screen = later.screen()
		later.play_until(func(): return not screen.locked, false)
		var line = RrkAssets.P1_GATEWAY_CROW_FOUR_KEYS_SOUND if screen.puzzle.rules.key_count == 4 else RrkAssets.P1_GATEWAY_CROW_FIRST_B_SOUND
		runner.assert_true(screen.played_clips == [line], "T6 a later visit unlocks after Enter and the crow says the key count line")
		_close(later)

func _test_wrong_key(runner: Node) -> void:
	var results = {
		RrkKeyGateRules.Result.SHAPE_ONLY: RrkAssets.P1_GATEWAY_CROW_COLOR_WRONG_SOUND,
		RrkKeyGateRules.Result.COLOR_ONLY: RrkAssets.P1_GATEWAY_CROW_SHAPE_WRONG_SOUND,
		RrkKeyGateRules.Result.NEITHER: RrkAssets.P1_GATEWAY_CROW_BOTH_WRONG_SOUND,
	}
	var harness = _open(runner, "gateway", _visited_four)
	var gateway = harness.screen()
	for result in results:
		harness.settle()
		var index = _wrong_key(gateway, result)
		var spot = RrkKeyGate.key_spot(index)
		harness.press_spot(spot)
		var ok = gateway.puzzle.keys[index].placed_position() == RrkAssets.P1_GATEWAY_KEY_POSITIONS[index] - Vector2i(0, 75)
		ok = ok and not gateway.hotspots.is_enabled(spot) and not gateway.locked
		harness.settle()
		ok = ok and gateway.played_clips.back() == results[result] and gateway.hotspots.is_enabled(spot)
		ok = ok and gateway.puzzle.keys[index].placed_position() == RrkAssets.P1_GATEWAY_KEY_POSITIONS[index]
		runner.assert_true(ok, "T7 a wrong key lifts, is refused with its line, and returns: " + str(result))
	_close(harness)

func _test_solve(runner: Node) -> void:
	var harness = _open(runner, "gateway", _visited)
	harness.settle()
	var gateway = harness.screen()
	var puzzle = gateway.puzzle
	runner.assert_true(not gateway.hotspots.has_spot(RrkGatewayScreen.FORWARD_SPOT), "T9 no gate region before the solve")
	harness.press_spot(RrkKeyGate.key_spot(puzzle.rules.target))
	var seen: Array = []
	harness.play_until(func():
		for player in [puzzle.lock, puzzle.gate, gateway.cast.crow]:
			if player.playing and not seen.has(player.sequence_name) and player.sequence_name in ["Diamond", "Triangle", "Square", "Circle", "Open", "FlyAway"]:
				seen.append(player.sequence_name)
		return puzzle.gate_line_done)
	var expected = [RrkAssets.P1_GATEWAY_LOCK_SEQUENCES[puzzle.rules.target_shape()], "Open", "FlyAway"]
	var clips = gateway.played_clips.slice(-2)
	var ok = seen == expected and clips == [RrkAssets.P1_GATEWAY_CROW_RIGHT_SOUND, RrkAssets.P1_GATEWAY_MAT_GO_ON_SOUND]
	ok = ok and not puzzle.lock.visible and puzzle.keys.all(func(key): return not key.visible)
	runner.assert_true(ok, "T8 the right key cheers, turns, opens the gate, sends the crow off, and Mattie speaks")
	harness.settle()
	runner.assert_true(not gateway.cast.crow.visible and gateway.puzzle.mattie_line() in RrkAssets.P1_GATEWAY_MAT_AFTER_SOUNDS, "T11 after the gate line the crow is gone and Mattie uses the go-on lines")
	harness.press_spot(RrkGatewayScreen.FORWARD_SPOT)
	var walking = gateway.locked and gateway.cast.mattie.sequence_name == "GoPath1C"
	harness.play_until(func(): return harness.module.current_route.name == "entrance")
	runner.assert_true(walking and harness.module.current_route == {"name": "entrance", "path": 1}, "T9 the gate region leads to the entrance through GoPath1C")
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
		var walking = gateway.locked and gateway.cast.mattie.sequence_name == "GoPath1A"
		harness.play_until(func(): return harness.module.current_route.name == "campsite")
		harness.step(CHANGE_TICKS)
		runner.assert_true(ignored and walking and harness.module.current_route == {"name": "campsite", "path": 1}, "T10 " + way + " walks back to the campsite and is ignored while locked")
		_close(harness)
	var saved = _open(runner)
	saved.settle()
	saved.press_spot(RrkGatewayScreen.LENNY_SPOT)
	saved.screen().handle_back()
	saved.play_until(func(): return saved.module.current_route.name == "campsite")
	saved.step(CHANGE_TICKS)
	var stored = RrkSession.load_from(SAVE_DIRECTORY)
	stored.set_active_profile(PLAYER_NAME)
	runner.assert_true(stored.visited(0) and stored.lenny_position() == 1, "T15 leaving saves the visit and Lenny's position")
	_close(saved)

func _test_clicks(runner: Node) -> void:
	var harness = _open(runner, "gateway", _visited)
	harness.settle()
	var gateway = harness.screen()
	var cast = gateway.cast
	gateway.on_hotspot(RrkGatewayScreen.CROW_SPOT)
	var crow_line = gateway.played_clips.back()
	harness.settle()
	runner.assert_true(crow_line == RrkAssets.P1_GATEWAY_CROW_HELP_THREE_SOUND, "T11 the crow explains three keys")
	gateway.on_hotspot(RrkGatewayScreen.MATTIE_SPOT)
	harness.play_until(func(): return not cast.is_busy() and not cast.mattie.playing)
	runner.assert_true(gateway.played_clips.back() in RrkAssets.P1_GATEWAY_MAT_BEFORE_SOUNDS, "T11 Mattie hints before the gate opens")
	var session = harness.module.session
	var limit = session.trivia_limit()
	session.record().factoid_id = limit - 1
	var positions: Array = []
	for ii in 2:
		harness.press_spot(RrkGatewayScreen.LENNY_SPOT)
		harness.settle()
		positions.append([session.lenny_position(), gateway.played_clips.back()])
	runner.assert_true(positions == [[limit, RrkAssets.lenny_trivia_sound(limit - 1)], [1, RrkAssets.lenny_trivia_sound(0)]], "T12 Lenny advances and wraps at the limit")
	var order: Dictionary = {}
	for prop_name in ["spider", "post", "wood"]:
		order[prop_name] = []
		for ii in 3:
			harness.press_spot(prop_name)
			order[prop_name].append(cast.props[prop_name].player.sequence_name)
	runner.assert_true(order == {"spider": ["One", "Two", "One"], "post": ["Grow", "Shrink", "Grow"], "wood": ["One", "Two", "Two"]}, "T13 spider and post alternate and the woodpecker stays on Two")
	_close(harness)
	var four = _open(runner, "gateway", _visited_four)
	four.settle()
	four.screen().on_hotspot(RrkGatewayScreen.CROW_SPOT)
	runner.assert_true(four.screen().played_clips.back() == RrkAssets.P1_GATEWAY_CROW_HELP_FOUR_SOUND, "T11 the crow explains four keys")
	_close(four)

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
	runner.assert_true(quiet_while_locked and early and gateway.last_draw >= 0, "T14 one idle action runs after twelve unlocked seconds")
	var repeats = false
	for ii in 40:
		harness.settle()
		var previous = gateway.last_draw
		var drawn = gateway.run_idle()
		repeats = repeats or drawn == previous or drawn < 0
	runner.assert_true(not repeats, "T14 the same idle draw never runs twice running")
	harness.settle()
	gateway.on_hotspot(RrkGatewayScreen.CROW_SPOT)
	runner.assert_true(gateway.run_idle() == -1, "T14 nothing runs while the crow speaks")
	_close(harness)

func _test_pop(runner: Node) -> void:
	var harness = _open(runner, "gateway", _visited)
	var gateway = harness.screen()
	harness.settle()
	gateway.on_hotspot(RrkGatewayScreen.CROW_SPOT)
	var music = harness.host.music_player
	var control = InputEventKey.new()
	control.keycode = KEY_P
	control.ctrl_pressed = true
	control.pressed = true
	harness.module.flow.handle_input(control)
	harness.step(CHANGE_TICKS)
	var opened = harness.module.flow.top_screen() is RrkPopScreen and gateway.cast.paused and gateway.cast.handle == TlcSoundPool.NO_HANDLE
	music.stop()
	harness.module.close_overlay()
	harness.step(CHANGE_TICKS)
	var resumed = not gateway.cast.paused and gateway.cast.handle != TlcSoundPool.NO_HANDLE and music.current_key() == RrkAssets.gateway_music(1)
	var shown = harness.module.stage.palette_material.get_shader_parameter("palette_texture").get_image()
	var expected = RrkKeyGateRules.lock_palette(harness.pack.palette_bytes(RrkAssets.gateway_background(1)), gateway.puzzle.rules.target_color())
	runner.assert_true(opened and resumed and shown.get_data() == expected, "T16 POP pauses the line, and returning resumes it with the music and lock color")
	_close(harness)
