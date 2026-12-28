extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const Arrival = RrkEntranceRules.Arrival
const SAVE_DIRECTORY = "user://test_rrk_paint_entrance/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const FRAME_MILLISECONDS = 125
const FRAME_LIMIT = 900
const LATE = 12
class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrkEntranceScreen:
		return module.flow.base_screen() as RrkEntranceScreen

	func press_spot(spot_name: String) -> void:
		var rect = screen().hotspots.spot_rect(spot_name)
		click(Vector2(rect.get_center()))

	func finish_line() -> void:
		if screen() == null or host.sound_pool == null:
			return
		for handle in host.sound_pool.playing_handles():
			host.sound_pool.stop(handle)

	func frame(finishes: bool = true) -> void:
		var current = screen()
		if current != null:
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
		var done = play_until(func(): return screen() != null and not screen().locked and not screen().queue.is_busy() and not screen().scene.is_talking() and not screen().props.is_lenny_busy())
		for ii in CHANGE_TICKS:
			frame()
		return done

	func to_route(route_name: String) -> bool:
		var reached = play_until(func(): return module.current_route.name == route_name)
		step(CHANGE_TICKS)
		return reached

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_first_visit(runner)
	_test_later_visit(runner)
	_test_site_arrival(runner)
	_test_baby(runner)
	_test_site_exit(runner)

func _open(runner: Node, prepare: Callable = Callable(), arrival: Arrival = Arrival.GATEWAY) -> Harness:
	var harness = _start(runner, prepare)
	harness.module.show_entrance(4, arrival, arrival, true)
	harness.step(CHANGE_TICKS)
	return harness

func _start(runner: Node, prepare: Callable = Callable()) -> Harness:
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
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _visited(session) -> void:
	session.mark_visited(10)

func _story_due(session) -> void:
	session.mark_visited(10)
	session.set_counter(1, 12)
	session.set_counter(2, 12)

func _test_first_visit(runner: Node) -> void:
	var harness = _open(runner)
	var entrance = harness.screen()
	var scene: RrkPaintEntrance = entrance.scene
	var stage = harness.module.stage
	var locked = entrance.locked and scene.mat_greets.playing and scene.baby_greets.visible and not scene.baby_greets.playing
	var backgrounds: Array = []
	var clean = true
	for line_name in ["cut_one", "cut_two", "cut_three"]:
		harness.play_until(func(): return scene.lines[line_name].active)
		backgrounds.append(stage.background_key)
		var shown = stage.actor_layer.get_children().filter(func(child): return child.visible)
		clean = clean and shown.size() == 1 and entrance.cursor_hidden
		harness.press(KEY_ESCAPE)
		harness.press_spot(RrkEntranceScreen.CAMPSITE_SPOT)
		harness.press_spot(RrkEntranceProps.CLOCK_SPOT)
		entrance.handle_back()
	var expected = [RrkAssets.P4_ENTRANCE_CUT_ONE_BACKGROUND, RrkAssets.P4_ENTRANCE_CUT_TWO_BACKGROUND, RrkAssets.P4_ENTRANCE_CUT_ONE_BACKGROUND]
	runner.assert_true(locked and backgrounds == expected and clean, "T2 three locked cut scenes run without scene sprites")
	runner.assert_true(harness.screen() == entrance and not entrance.leaving, "T3 input during the entry does nothing")
	harness.play_until(func(): return scene.lines.baby_goodbye.active)
	var walking = entrance.locked and scene.baby_walks_off.playing and not scene.baby_stands.visible
	walking = walking and stage.background_key == RrkAssets.P4_ENTRANCE_MAIN_BACKGROUND and not entrance.cursor_hidden
	harness.settle()
	var ok = walking and not entrance.locked and not entrance.host_present and scene.mat_after_cuts.visible and not scene.mat_greets.visible
	ok = ok and [scene.baby_greets, scene.baby_stands, scene.baby_walks_off].all(func(player): return not player.visible)
	runner.assert_true(ok, "T2 Baby Bear walks off and input unlocks")
	_close(harness)

func _test_later_visit(runner: Node) -> void:
	var harness = _open(runner, _visited)
	var entrance = harness.screen()
	var scene: RrkPaintEntrance = entrance.scene
	var together = entrance.locked and scene.lines.mattie_later.active and scene.lines.baby_later.active and not scene.mat_greets.visible
	for ii in FRAME_LIMIT:
		if not (scene.lines.mattie_later.active and scene.lines.baby_later.active):
			break
		harness.frame()
		harness.step()
	var still_locked = entrance.locked == (scene.lines.mattie_later.active or scene.lines.baby_later.active)
	harness.settle()
	var ok = together and still_locked and not entrance.locked and entrance.host_present and scene.baby_stands.visible and scene.mat_stands.visible
	runner.assert_true(ok, "T4 the later greeting plays both lines together")
	_close(harness)

func _test_site_arrival(runner: Node) -> void:
	var harness = _open(runner, _story_due, Arrival.SKILL_SITE)
	var entrance = harness.screen()
	var scene: RrkPaintEntrance = entrance.scene
	var first = entrance.locked and entrance.props.is_lenny_busy() and harness.module.session.story_id() > 0 and not scene.mat_site.visible
	harness.play_until(func(): return scene.mat_site.playing)
	var walking = entrance.locked and scene.mat_site.sequence_name == "EnterFrom4D"
	harness.settle()
	var ok = first and walking and not entrance.locked and not entrance.host_present and not scene.baby_stands.visible
	ok = ok and scene.mat_site.visible and scene.mat_site.cel_origin.distance_to(Vector2(497, 258)) < 80.0
	runner.assert_true(ok, "T5 a due story plays before Mattie walks in")
	_close(harness)

func _test_baby(runner: Node) -> void:
	for supplies in [0, LATE]:
		var harness = _open(runner, func(session):
			session.mark_visited(10)
			session.set_counter(4, supplies))
		var entrance = harness.screen()
		var scene: RrkPaintEntrance = entrance.scene
		harness.settle()
		entrance.played_clips.clear()
		harness.finishes_sounds = false
		scene.click_baby()
		for ii in 12:
			harness.frame(false)
			harness.step()
		var looping = entrance.locked and scene.baby_stands.playing and scene.baby_stands.sequence_name == "Talk"
		harness.settle()
		var ok = looping and not entrance.locked and scene.baby_stands.sequence_name == "Idle"
		ok = ok and entrance.played_clips == [RrkPaintEntranceRules.baby_click_clip(supplies)]
		runner.assert_true(ok, "T7 a clicked Baby Bear talks until the line ends: " + str(supplies))
		_close(harness)

func _test_site_exit(runner: Node) -> void:
	var cases = [[Arrival.GATEWAY, true], [Arrival.GATEWAY, false], [Arrival.SKILL_SITE, false]]
	for case in cases:
		var harness = _open(runner, _visited, case[0])
		var entrance = harness.screen()
		var scene: RrkPaintEntrance = entrance.scene
		harness.settle()
		_story_due(harness.module.session)
		entrance.host_present = case[1]
		harness.click(Vector2(RrkAssets.P4_ENTRANCE_SITE_REGION.position + Vector2i(120, 10)))
		var gateway_side = case[0] == Arrival.GATEWAY
		var ok = entrance.leaving and scene.mat_leaves.playing == gateway_side and scene.baby_leaves_east.playing == case[1]
		if not gateway_side:
			ok = ok and scene.mat_site.sequence_name == "BackTo4D"
		harness.play_until(func(): return harness.module.current_route.name != "entrance" or entrance.props.is_lenny_busy())
		var told = harness.module.current_route.name == "entrance"
		ok = ok and told == gateway_side and harness.to_route("skill_site") and harness.module.current_route.path == 4
		var session = RrkSession.load_from(SAVE_DIRECTORY)
		session.set_active_profile(PLAYER_NAME)
		ok = ok and session.visited(10) and (session.story_id() > 0) == gateway_side
		runner.assert_true(ok, "T9 T14 the east region leaves for the skill site: " + str(case))
		_close(harness)
