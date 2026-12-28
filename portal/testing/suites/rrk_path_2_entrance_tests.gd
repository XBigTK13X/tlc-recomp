extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const Arrival = RrkEntranceRules.Arrival
const SAVE_DIRECTORY = "user://test_rrk_diner_entrance/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const FRAME_MILLISECONDS = 125
const FRAME_LIMIT = 900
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
	_test_site_exit(runner)

func _open(runner: Node, prepare: Callable = Callable(), arrival: Arrival = Arrival.GATEWAY) -> Harness:
	var harness = _start(runner, prepare)
	harness.module.show_entrance(2, arrival, arrival, true)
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
	session.mark_visited(4)

func _story_due(session) -> void:
	session.mark_visited(4)
	session.set_counter(1, 12)
	session.set_counter(2, 12)

func _test_first_visit(runner: Node) -> void:
	var harness = _open(runner)
	var entrance = harness.screen()
	var scene: RrkDinerEntrance = entrance.scene
	var stage = harness.module.stage
	var locked = entrance.locked and scene.mattie.sequence_name == "EnterFrom2B" and entrance.played_clips == [RrkAssets.P2_ENTRANCE_PIERRE_GREETING_ONE_SOUND]
	var backgrounds: Array = []
	var clean = true
	for background_key in [RrkAssets.P2_ENTRANCE_CUT_ONE_BACKGROUND, RrkAssets.P2_ENTRANCE_CUT_TWO_BACKGROUND]:
		harness.play_until(func(): return stage.background_key == background_key)
		backgrounds.append(stage.background_key == background_key)
		var shown = stage.actor_layer.get_children().filter(func(child): return child.visible)
		clean = clean and shown.size() == 1 and entrance.cursor_hidden
		harness.press(KEY_ESCAPE)
		harness.press_spot(RrkEntranceScreen.CAMPSITE_SPOT)
		harness.press_spot(RrkEntranceProps.CLOCK_SPOT)
		entrance.handle_back()
	runner.assert_true(locked and backgrounds == [true, true] and clean, "T2 two locked cut scenes run without scene sprites")
	runner.assert_true(harness.screen() == entrance and not entrance.leaving, "T3 input during the entry does nothing")
	harness.play_until(func(): return scene.walker.playing)
	var walking = entrance.locked and scene.walker.visible and not scene.greeter.visible and stage.background_key == RrkAssets.P2_ENTRANCE_MAIN_BACKGROUND
	harness.settle()
	var expected = [RrkAssets.P2_ENTRANCE_PIERRE_GREETING_ONE_SOUND, RrkAssets.P2_ENTRANCE_PIERRE_GREETING_TWO_SOUND, RrkAssets.P2_ENTRANCE_MAT_GREETING_SOUND, RrkAssets.P2_ENTRANCE_PIERRE_CUT_SOUND, RrkAssets.P2_ENTRANCE_MAT_CUT_SOUND]
	var ok = walking and not entrance.locked and entrance.played_clips == expected and not entrance.host_present
	ok = ok and not scene.walker.visible and not scene.pierre.visible and not scene.greeter.visible and scene.mattie.visible
	runner.assert_true(ok, "T2 Pierre walks off after the cut scenes and input unlocks")
	_close(harness)

func _test_later_visit(runner: Node) -> void:
	var harness = _open(runner, _visited)
	var entrance = harness.screen()
	var scene: RrkDinerEntrance = entrance.scene
	var locked = entrance.locked and scene.mattie.sequence_name == "EnterFrom2B"
	harness.settle()
	var ok = locked and entrance.played_clips == [RrkAssets.P2_ENTRANCE_PIERRE_WELCOME_SOUND] and scene.pierre.visible and entrance.host_present
	runner.assert_true(ok, "T4 a later visit walks Mattie in while Pierre welcomes")
	entrance.played_clips.clear()
	scene.click("pierre")
	scene.click("pierre")
	var talking = scene.talkers.pierre.active and scene.pierre.sequence_name == "Seq2"
	harness.settle()
	ok = talking and entrance.played_clips == [RrkAssets.P2_ENTRANCE_PIERRE_CLICK_SOUND] and scene.pierre.sequence_name == "Seq3"
	runner.assert_true(ok, "T4 a clicked Pierre says one line at a time")
	_close(harness)

func _test_site_arrival(runner: Node) -> void:
	var harness = _open(runner, _story_due, Arrival.SKILL_SITE)
	var entrance = harness.screen()
	var scene: RrkDinerEntrance = entrance.scene
	var first = entrance.locked and entrance.props.is_lenny_busy() and harness.module.session.story_id() > 0 and not scene.mattie.visible
	harness.settle()
	var ok = first and scene.mattie.sequence_name == "Rest2" and not scene.pierre.visible and not entrance.host_present
	runner.assert_true(ok, "T5 a due story plays before Mattie walks to the site side")
	_close(harness)

func _test_site_exit(runner: Node) -> void:
	var cases = [[Arrival.GATEWAY, true], [Arrival.GATEWAY, false], [Arrival.SKILL_SITE, false]]
	for case in cases:
		var harness = _open(runner, _visited, case[0])
		var entrance = harness.screen()
		var scene: RrkDinerEntrance = entrance.scene
		harness.settle()
		entrance.host_present = case[1]
		harness.press_spot(RrkEntranceScreen.SITE_SPOT)
		var walk = "Goto2D" if case[0] == Arrival.SKILL_SITE else "2Cto2DFrom2B"
		var ok = scene.mattie.sequence_name == walk and scene.site_exit.playing == case[1]
		ok = ok and harness.to_route("skill_site") and harness.module.current_route.path == 2
		harness.module.go_back()
		harness.step(CHANGE_TICKS)
		ok = ok and harness.screen() != null and harness.screen().arrival == Arrival.SKILL_SITE
		runner.assert_true(ok, "T8 the west region walks " + walk + " to the skill site and back")
		_close(harness)
	for arrival in [Arrival.GATEWAY, Arrival.SKILL_SITE]:
		var harness = _open(runner, _visited, arrival)
		var entrance = harness.screen()
		harness.settle()
		_story_due(harness.module.session)
		harness.press_spot(RrkEntranceScreen.SITE_SPOT)
		var told = entrance.props.is_lenny_busy()
		harness.to_route("skill_site")
		var session = RrkSession.load_from(SAVE_DIRECTORY)
		session.set_active_profile(PLAYER_NAME)
		var gateway_side = arrival == Arrival.GATEWAY
		runner.assert_true(told == gateway_side and (session.story_id() > 0) == gateway_side, "T8 a due story plays only from the gateway side: " + str(arrival))
		runner.assert_true(session.visited(4), "T13 leaving saves the visit")
		_close(harness)
