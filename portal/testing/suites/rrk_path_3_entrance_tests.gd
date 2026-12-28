extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const Arrival = RrkEntranceRules.Arrival
const SAVE_DIRECTORY = "user://test_rrk_lumber_entrance/"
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
	_test_babs(runner)
	_test_site_exit(runner)

func _open(runner: Node, prepare: Callable = Callable(), arrival: Arrival = Arrival.GATEWAY) -> Harness:
	var harness = _start(runner, prepare)
	harness.module.show_entrance(3, arrival, arrival, true)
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
	session.mark_visited(7)

func _story_due(session) -> void:
	session.mark_visited(7)
	session.set_counter(1, 12)
	session.set_counter(2, 12)

func _shown(entrance: RrkEntranceScreen) -> Array:
	var scene: RrkLumberEntrance = entrance.scene
	return [scene.babs_intro, scene.babs_talks, scene.babs_stands, scene.babs_walks_off].filter(func(player): return player.visible)

func _test_first_visit(runner: Node) -> void:
	var harness = _open(runner)
	var entrance = harness.screen()
	var scene: RrkLumberEntrance = entrance.scene
	var stage = harness.module.stage
	var locked = entrance.locked and scene.mattie.sequence_name == "Enter" and scene.basket.visible
	var heard: Array = []
	harness.host.sound_pool.finished.connect(func(_handle, key): heard.append(key))
	var backgrounds: Array = []
	var clean = true
	for background_key in [RrkAssets.P3_ENTRANCE_CUT_ONE_BACKGROUND, RrkAssets.P3_ENTRANCE_CUT_TWO_BACKGROUND]:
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
	harness.play_until(func(): return scene.babs_walks_off.playing)
	var walking = entrance.locked and _shown(entrance) == [scene.babs_walks_off] and stage.background_key == RrkAssets.P3_ENTRANCE_MAIN_BACKGROUND
	harness.settle()
	var expected = [RrkAssets.P3_ENTRANCE_BABS_GREETING_SOUND, RrkAssets.P3_ENTRANCE_MAT_GREETING_SOUND, RrkAssets.P3_ENTRANCE_BABS_CUT_SOUND, RrkAssets.P3_ENTRANCE_MAT_CUT_SOUND, RrkAssets.P3_ENTRANCE_BABS_GOODBYE_SOUND]
	var ok = walking and heard.filter(func(key): return expected.has(key)) == expected
	ok = ok and not entrance.locked and not entrance.host_present and _shown(entrance).is_empty()
	ok = ok and not scene.basket.visible and scene.mattie.visible and not scene.mattie_speaks.visible
	runner.assert_true(ok, "T2 Babs walks off with the basket and input unlocks")
	_close(harness)

func _test_later_visit(runner: Node) -> void:
	for supplies in [0, 12]:
		var harness = _open(runner, func(session):
			session.mark_visited(7)
			session.set_counter(3, supplies))
		var entrance = harness.screen()
		var scene: RrkLumberEntrance = entrance.scene
		var order: Array = []
		for ii in FRAME_LIMIT:
			if not entrance.locked:
				break
			for line_name in scene.lines:
				if scene.lines[line_name].active and not order.has(line_name):
					order.append(line_name)
			harness.frame()
			harness.step()
		var expected = ["mattie_welcome"] if supplies == 12 else ["mattie_welcome", "babs_welcome", "mattie_yup"]
		var clips = [RrkAssets.P3_ENTRANCE_BABS_LATE_SOUND] if supplies == 12 else []
		var ok = order == expected and entrance.played_clips == clips and not entrance.locked and entrance.host_present
		ok = ok and _shown(entrance) == [scene.babs_stands] and scene.basket.visible and scene.mattie_stands.visible and not scene.mattie.visible
		runner.assert_true(ok, "T4 the later greeting order with " + str(supplies) + " supplies: " + str(order))
		_close(harness)

func _test_site_arrival(runner: Node) -> void:
	var harness = _open(runner, _story_due, Arrival.SKILL_SITE)
	var entrance = harness.screen()
	var scene: RrkLumberEntrance = entrance.scene
	var first = entrance.locked and entrance.props.is_lenny_busy() and harness.module.session.story_id() > 0
	first = first and scene.mattie.visible and not scene.mattie.playing
	harness.settle()
	var ok = first and not entrance.locked and _shown(entrance).is_empty() and not scene.basket.visible and not entrance.host_present
	runner.assert_true(ok, "T5 a due story plays with Mattie already at the site side")
	_close(harness)

func _test_babs(runner: Node) -> void:
	var harness = _open(runner, _visited)
	var entrance = harness.screen()
	var scene: RrkLumberEntrance = entrance.scene
	harness.settle()
	entrance.played_clips.clear()
	scene.click("babs")
	var talking = entrance.locked and _shown(entrance) == [scene.babs_talks]
	harness.settle()
	var ok = talking and not entrance.locked and entrance.played_clips == [RrkAssets.P3_ENTRANCE_BABS_CLICK_SOUND] and _shown(entrance) == [scene.babs_stands]
	runner.assert_true(ok, "T7 a clicked Babs is drawn once and locks to the end of the line")
	_close(harness)

func _test_site_exit(runner: Node) -> void:
	var cases = [[Arrival.GATEWAY, true], [Arrival.GATEWAY, false], [Arrival.SKILL_SITE, false]]
	for case in cases:
		var harness = _open(runner, _visited, case[0])
		var entrance = harness.screen()
		var scene: RrkLumberEntrance = entrance.scene
		harness.settle()
		_story_due(harness.module.session)
		entrance.host_present = case[1]
		harness.click(Vector2(RrkAssets.P3_ENTRANCE_SITE_REGION.position + Vector2i(10, 90)))
		var gateway_side = case[0] == Arrival.GATEWAY
		var ok = scene.mattie_leaves.playing == gateway_side and scene.babs_stands.playing == case[1]
		if not gateway_side:
			ok = ok and scene.mattie.sequence_name == "BackTo3D"
		if case[1]:
			ok = ok and harness.play_until(func(): return not scene.basket.visible) and scene.babs_stands.playing
		harness.play_until(func(): return harness.module.current_route.name != "entrance" or entrance.props.is_lenny_busy())
		var told = harness.module.current_route.name == "entrance"
		ok = ok and told == gateway_side and harness.to_route("skill_site") and harness.module.current_route.path == 3
		var session = RrkSession.load_from(SAVE_DIRECTORY)
		session.set_active_profile(PLAYER_NAME)
		ok = ok and session.visited(7) and (session.story_id() > 0) == gateway_side
		harness.module.go_back()
		harness.step(CHANGE_TICKS)
		ok = ok and harness.screen() != null and harness.screen().arrival == Arrival.SKILL_SITE
		runner.assert_true(ok, "T9 T14 the east region leaves for the skill site: " + str(case))
		_close(harness)
