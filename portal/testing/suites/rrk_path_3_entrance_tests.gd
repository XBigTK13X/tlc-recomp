extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const Arrival = RrkEntranceRules.Arrival

const SAVE_DIRECTORY = "user://test_rrk_lumber_entrance/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const FRAME_MILLISECONDS = 125
const FRAME_LIMIT = 900
const IDLE_TICKS = 130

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
	_test_gateway_arrival(runner)
	_test_first_visit(runner)
	_test_later_visit(runner)
	_test_site_arrival(runner)
	_test_mattie(runner)
	_test_babs(runner)
	_test_campsite_exit(runner)
	_test_site_exit(runner)
	_test_learn(runner)
	_test_props_and_idle(runner)
	_test_exit_routes(runner)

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

func _test_gateway_arrival(runner: Node) -> void:
	var harness = _start(runner)
	harness.module.replace_screen("entrance", 3)
	harness.step(CHANGE_TICKS)
	var entrance = harness.screen()
	var music = harness.host.music_player
	var ok = entrance != null and entrance.scene is RrkLumberEntrance and harness.module.stage.background_key == RrkAssets.P3_ENTRANCE_MAIN_BACKGROUND
	ok = ok and music.current_key() == RrkAssets.P3_ENTRANCE_MUSIC_SOUND and music.is_looping() and not entrance.allows_pop
	runner.assert_true(ok, "T1 the gateway leads to the lumber entrance with looping music and no POP")
	_close(harness)
	var quiet = _open(runner, func(session): session.set_music_enabled(false))
	runner.assert_true(quiet.host.music_player.current_key() != RrkAssets.P3_ENTRANCE_MUSIC_SOUND, "T1 no music with Music off")
	_close(quiet)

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

func _test_mattie(runner: Node) -> void:
	for arrival in [Arrival.GATEWAY, Arrival.SKILL_SITE]:
		for supplies in [0, 12]:
			var harness = _open(runner, func(session):
				session.mark_visited(7)
				session.set_counter(3, supplies), arrival)
			var entrance = harness.screen()
			var scene: RrkLumberEntrance = entrance.scene
			harness.settle()
			entrance.played_clips.clear()
			var near = arrival == Arrival.GATEWAY
			scene.click("mattie")
			var talking = entrance.locked and scene.mattie_stands.visible == false and scene.mattie_speaks.visible == near
			harness.settle()
			var ok = talking and not entrance.locked and entrance.played_clips == [RrkLumberEntranceRules.mattie_click_clip(arrival, supplies)]
			ok = ok and scene.standing.visible and not scene.mattie_speaks.visible
			runner.assert_true(ok, "T6 a clicked Mattie says one locked line: " + str(arrival) + " " + str(supplies))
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

func _test_campsite_exit(runner: Node) -> void:
	var cases = [["region", Arrival.GATEWAY], ["escape", Arrival.GATEWAY], ["android", Arrival.SKILL_SITE]]
	for case in cases:
		var harness = _open(runner, _visited, case[1])
		var entrance = harness.screen()
		var scene: RrkLumberEntrance = entrance.scene
		harness.settle()
		if case[0] == "region":
			harness.press_spot(RrkEntranceScreen.CAMPSITE_SPOT)
		elif case[0] == "escape":
			harness.press(KEY_ESCAPE)
		else:
			harness.module.handle_back()
		var walking = not scene.mattie_leaves.playing
		if case[1] == Arrival.SKILL_SITE:
			walking = entrance.locked and scene.mattie.sequence_name == "Goto3B"
		harness.to_route("campsite")
		runner.assert_true(walking and harness.module.current_route == {"name": "campsite", "path": 3}, "T8 " + case[0] + " leaves for the campsite")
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

func _test_learn(runner: Node) -> void:
	for arrival in [Arrival.GATEWAY, Arrival.SKILL_SITE]:
		var harness = _open(runner, _story_due, arrival)
		harness.settle()
		var position = harness.module.session.story_id()
		var present = arrival == Arrival.GATEWAY
		var ok = true
		for ii in 2:
			harness.press_spot(RrkEntranceProps.CLOCK_SPOT)
			harness.step(CHANGE_TICKS)
			var route = harness.module.current_route
			ok = ok and route.name == "play_and_learn" and route.path == 3 and route.arrival == arrival and route.host_present == present
			harness.module.go_back()
			harness.step(CHANGE_TICKS)
			var entrance = harness.screen()
			ok = ok and entrance != null and not entrance.locked and entrance.arrival == arrival and entrance.played_clips.is_empty()
			var scene: RrkLumberEntrance = entrance.scene
			ok = ok and (scene.mattie_stands if present else scene.mattie).visible and scene.babs_stands.visible == present and scene.basket.visible == present
		ok = ok and harness.module.session.story_id() == position
		runner.assert_true(ok, "T10 the book opens play and learn and returns: " + str(arrival))
		var screen = harness.screen()
		screen.idle_count = 0
		harness.step(IDLE_TICKS)
		runner.assert_true(screen.last_draw >= 0, "T13 the reminder stays armed after a learn return")
		_close(harness)

func _test_props_and_idle(runner: Node) -> void:
	var harness = _open(runner, _visited)
	var entrance = harness.screen()
	var scene: RrkLumberEntrance = entrance.scene
	harness.finishes_sounds = false
	harness.step(IDLE_TICKS + 2)
	var quiet = entrance.last_draw == -1
	harness.settle()
	var book_rect = entrance.hotspots.spot_rect(RrkEntranceProps.CLOCK_SPOT)
	entrance.played_clips.clear()
	entrance.hotspots.update_hover(Vector2(book_rect.get_center()))
	runner.assert_true(entrance.played_clips == [RrkAssets.P3_ENTRANCE_MAT_BOOK_SOUND], "T11 pointing at the book plays Mattie's line")
	var restarted = true
	for prop_name in ["frog", "ants", "beetles", "mushroom", "nest"]:
		entrance.on_hotspot(prop_name)
		var player: RrkAnimationPlayer = entrance.props.props[prop_name].player
		player.advance(500)
		var index = player.placement_index
		entrance.on_hotspot(prop_name)
		restarted = restarted and index > 0 and player.placement_index == 0
	runner.assert_true(restarted, "T12 the props restart on every press")
	var session = harness.module.session
	var limit = session.trivia_limit()
	session.record().factoid_id = limit - 1
	var positions: Array = []
	var unlocked = true
	for ii in 2:
		harness.press_spot(RrkEntranceProps.LENNY_SPOT)
		positions.append(session.lenny_position())
		unlocked = unlocked and not entrance.locked
		harness.settle()
	runner.assert_true(positions == [limit, 1] and unlocked, "T12 Lenny advances and wraps without locking")
	entrance.idle_count = 0
	entrance.last_draw = -1
	harness.step(IDLE_TICKS - 1)
	var early = entrance.last_draw == -1
	harness.step(1)
	runner.assert_true(quiet and early and entrance.last_draw >= 0, "T13 one idle action after thirteen unlocked seconds")
	harness.settle()
	var draws: Array = []
	for ii in 40:
		draws.append(entrance.run_idle())
		entrance.queue.clear()
		scene.stop_cast()
		entrance.run_locked(func(): pass)
	runner.assert_true(draws.min() >= 0 and draws.max() < RrkLumberEntranceRules.IDLE_DRAWS, "T13 draws stay in range")
	scene.idle(RrkLumberEntrance.IDLE_BOOK)
	runner.assert_true(entrance.props.clock.playing and harness.module.current_route.name == "entrance", "T13 the book draw animates without opening")
	entrance.host_present = false
	entrance.played_clips.clear()
	scene.idle(RrkLumberEntrance.IDLE_BABS)
	runner.assert_true(entrance.played_clips.is_empty() and not entrance.locked, "T13 the Babs draw needs Babs")
	harness.press_spot(RrkEntranceProps.LENNY_SPOT)
	runner.assert_true(entrance.run_idle() == -1, "T13 no idle action while Lenny talks")
	_close(harness)

func _test_exit_routes(runner: Node) -> void:
	var exit_routes = preload("res://testing/suites/rrk_exit_routes.gd")
	for route in preload("res://testing/suites/rrk_exit_route_lumber_entrance.gd").ROUTES:
		var harness = _start(runner)
		var portal_host = Node.new()
		portal_host.set_script(preload("res://testing/suites/rrk_exit_route_host.gd"))
		portal_host.module = harness.module
		portal_host.game_host = harness.host
		runner.assert_true(exit_routes.new().leave(portal_host, route), "T15 exit route " + route + " leaves the game")
		portal_host.free()
		_close(harness)
