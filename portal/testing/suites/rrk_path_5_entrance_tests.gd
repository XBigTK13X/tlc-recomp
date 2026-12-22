extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const Arrival = RrkEntranceRules.Arrival

const SAVE_DIRECTORY = "user://test_rrk_lake_entrance/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const FRAME_MILLISECONDS = 125
const FRAME_LIMIT = 900
const IDLE_TICKS = 150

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
	_test_reader(runner)
	_test_campsite_exit(runner)
	_test_site_exit(runner)
	_test_learn(runner)
	_test_props(runner)
	_test_idle(runner)
	_test_exit_routes(runner)

func _open(runner: Node, prepare: Callable = Callable(), arrival: Arrival = Arrival.GATEWAY) -> Harness:
	var harness = _start(runner, prepare)
	harness.module.show_entrance(5, arrival, arrival, true)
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
	session.mark_visited(13)

func _story_due(session) -> void:
	session.mark_visited(13)
	session.set_counter(1, 12)
	session.set_counter(2, 12)

func _test_gateway_arrival(runner: Node) -> void:
	var harness = _start(runner)
	harness.module.replace_screen("entrance", 5)
	harness.step(CHANGE_TICKS)
	var entrance = harness.screen()
	var music = harness.host.music_player
	var ok = entrance != null and entrance.scene is RrkLakeEntrance and harness.module.stage.background_key == RrkAssets.P5_ENTRANCE_MAIN_BACKGROUND
	ok = ok and entrance.scene.canoe_one.visible and entrance.scene.canoe_two.visible
	ok = ok and music.current_key() == RrkAssets.P5_ENTRANCE_MUSIC_SOUND and music.is_looping() and not entrance.allows_pop
	runner.assert_true(ok, "T1 the gateway leads to the lake entrance with canoes, looping music, and no POP")
	_close(harness)
	var quiet = _open(runner, func(session): session.set_music_enabled(false))
	runner.assert_true(quiet.host.music_player.current_key() != RrkAssets.P5_ENTRANCE_MUSIC_SOUND, "T1 no music with Music off")
	_close(quiet)

func _test_first_visit(runner: Node) -> void:
	var harness = _open(runner)
	var entrance = harness.screen()
	var scene: RrkLakeEntrance = entrance.scene
	var stage = harness.module.stage
	var locked = entrance.locked and scene.mattie.playing and scene.mattie.sequence_name == "EnterFromLeft"
	var backgrounds: Array = [stage.background_key]
	var clean = true
	for talker_name in ["reader_cut_one", "mattie_cut", "reader_cut_two"]:
		harness.play_until(func(): return scene.talkers[talker_name].active)
		backgrounds.append(stage.background_key)
		var shown = stage.actor_layer.get_children().filter(func(child): return child.visible)
		clean = clean and shown.size() == 1 and entrance.cursor_hidden
		harness.press(KEY_ESCAPE)
		harness.press_spot(RrkEntranceScreen.CAMPSITE_SPOT)
		harness.press_spot(RrkEntranceScreen.LEARN_SPOT)
		entrance.handle_back()
	harness.play_until(func(): return scene.paddler.playing)
	backgrounds.append(stage.background_key)
	var expected = [RrkAssets.P5_ENTRANCE_MAIN_BACKGROUND, RrkAssets.P5_ENTRANCE_CUT_READER_BACKGROUND, RrkAssets.P5_ENTRANCE_CUT_MAT_BACKGROUND, RrkAssets.P5_ENTRANCE_CUT_READER_BACKGROUND, RrkAssets.P5_ENTRANCE_MAIN_BACKGROUND]
	runner.assert_true(locked and backgrounds == expected and clean and not entrance.cursor_hidden, "T2 three locked cut scenes run without scene sprites")
	runner.assert_true(harness.screen() == entrance and not entrance.leaving, "T3 input during the entry does nothing")
	var hides = {}
	for ii in FRAME_LIMIT:
		if not scene.paddler.playing:
			break
		harness.frame()
		harness.step()
		if not scene.canoe_two.visible and not hides.has("two"):
			hides["two"] = scene.paddler.placement_index
		if not scene.canoe_one.visible and not hides.has("one"):
			hides["one"] = scene.paddler.placement_index
	harness.settle()
	runner.assert_true(hides.get("two", -1) >= 8 and hides.get("one", -1) >= 11 and hides.two < hides.one, "T2 the paddler takes the canoes: " + str(hides))
	var ok = not entrance.locked and not entrance.host_present and scene.mattie.visible
	ok = ok and [scene.canoe_one, scene.canoe_two, scene.paddler, scene.reader_host, scene.reader_arrives, scene.idle_reader].all(func(player): return not player.visible)
	runner.assert_true(ok, "T2 no canoes and no Reader after the first visit")
	_close(harness)

func _test_later_visit(runner: Node) -> void:
	var harness = _open(runner, _visited)
	var entrance = harness.screen()
	var scene: RrkLakeEntrance = entrance.scene
	var walking = entrance.locked and scene.mattie.playing and scene.reader_host.visible
	harness.play_until(func(): return not entrance.played_clips.is_empty(), false)
	var greeting = entrance.locked and entrance.played_clips == [RrkAssets.P5_ENTRANCE_READER_GREETING_SOUND]
	harness.settle()
	var ok = walking and greeting and not entrance.locked and entrance.host_present and scene.idle_reader.visible and scene.idle_reader.playing
	runner.assert_true(ok and not scene.reader_host.visible and scene.canoe_one.visible, "T4 Mattie walks, Reader greets, and the idle sprite shows")
	_close(harness)

func _test_site_arrival(runner: Node) -> void:
	var harness = _open(runner, _story_due, Arrival.SKILL_SITE)
	var entrance = harness.screen()
	var scene: RrkLakeEntrance = entrance.scene
	var first = entrance.locked and entrance.props.is_lenny_busy() and harness.module.session.story_id() > 0 and not scene.mattie.visible
	harness.play_until(func(): return scene.mattie.playing)
	var walking = entrance.locked and scene.mattie.sequence_name == "EnterFromRight"
	harness.settle()
	var ok = first and walking and not entrance.locked and not entrance.host_present and scene.far
	ok = ok and not scene.canoe_one.visible and not scene.idle_reader.visible and not scene.reader_host.visible
	runner.assert_true(ok, "T5 a due story plays before Mattie walks to the far spot")
	_close(harness)

func _test_mattie(runner: Node) -> void:
	var cases = [[false, Arrival.GATEWAY, RrkAssets.P5_ENTRANCE_MAT_CLICK_FIRST_SOUND], [true, Arrival.GATEWAY, RrkAssets.P5_ENTRANCE_MAT_CLICK_SOUND], [true, Arrival.SKILL_SITE, RrkAssets.P5_ENTRANCE_MAT_CLICK_FAR_SOUND]]
	for case in cases:
		var harness = _open(runner, func(session):
			if case[0]:
				session.mark_visited(13), case[1])
		var entrance = harness.screen()
		var scene: RrkLakeEntrance = entrance.scene
		harness.settle()
		entrance.played_clips.clear()
		entrance.on_hotspot(RrkLakeEntrance.MATTIE_SPOT)
		var talking = not entrance.locked and scene.is_talking()
		harness.settle()
		runner.assert_true(talking and entrance.played_clips == [case[2]], "T6 the Mattie click clip: " + str(case))
		_close(harness)
	var returned = _open(runner)
	returned.settle()
	returned.press_spot(RrkEntranceScreen.LEARN_SPOT)
	returned.to_route("play_and_learn")
	returned.module.go_back()
	returned.step(CHANGE_TICKS)
	returned.settle()
	returned.screen().played_clips.clear()
	returned.screen().scene.click_mattie()
	returned.settle()
	runner.assert_true(returned.screen().played_clips == [RrkAssets.P5_ENTRANCE_MAT_CLICK_SOUND], "T6 the clip after a library trip")
	_close(returned)

func _test_reader(runner: Node) -> void:
	var harness = _open(runner, _visited)
	var entrance = harness.screen()
	var scene: RrkLakeEntrance = entrance.scene
	harness.settle()
	entrance.played_clips.clear()
	harness.finishes_sounds = false
	entrance.on_hotspot(RrkLakeEntrance.READER_SPOT)
	for ii in 16:
		harness.frame(false)
		harness.step()
	var looping = not entrance.locked and not scene.idle_reader.visible and scene.reader_clicked.playing and scene.reader_clicked.sequence_name == "Talk"
	harness.settle()
	var ok = looping and scene.idle_reader.visible and not scene.reader_clicked.visible
	runner.assert_true(ok and entrance.played_clips == [RrkAssets.P5_ENTRANCE_READER_CLICK_SOUND], "T7 a clicked Reader talks until the line ends")
	scene.click_reader()
	scene.click_mattie()
	runner.assert_true(scene.idle_reader.visible and not scene.talkers.reader_clicked.active, "T7 clicking Mattie stops Reader's line")
	_close(harness)

func _test_campsite_exit(runner: Node) -> void:
	var cases = [["region", Arrival.GATEWAY, true, "SayBye"], ["escape", Arrival.GATEWAY, false, "ExitToLeft"], ["android", Arrival.SKILL_SITE, false, "ExitToLeftPos2"]]
	for case in cases:
		var harness = _open(runner, _visited, case[1])
		var entrance = harness.screen()
		var scene: RrkLakeEntrance = entrance.scene
		harness.settle()
		entrance.host_present = case[2]
		if case[0] == "region":
			harness.click(Vector2(RrkAssets.P5_ENTRANCE_CAMPSITE_REGION.position + Vector2i(10, 100)))
		elif case[0] == "escape":
			harness.press(KEY_ESCAPE)
		else:
			harness.module.handle_back()
		var walking = entrance.locked and scene.mattie.sequence_name == case[3]
		var waved = not case[2]
		for ii in FRAME_LIMIT:
			if harness.module.current_route.name != "entrance":
				break
			waved = waved or scene.waver.playing
			harness.frame()
			harness.step()
		harness.to_route("campsite")
		runner.assert_true(walking and waved and harness.module.current_route == {"name": "campsite", "path": 5}, "T8 " + case[0] + " leaves for the campsite")
		_close(harness)

func _test_site_exit(runner: Node) -> void:
	var cases = [[Arrival.GATEWAY, true], [Arrival.GATEWAY, false], [Arrival.SKILL_SITE, false]]
	for case in cases:
		var harness = _open(runner, _visited, case[0])
		var entrance = harness.screen()
		var scene: RrkLakeEntrance = entrance.scene
		harness.settle()
		_story_due(harness.module.session)
		entrance.host_present = case[1]
		harness.click(Vector2(RrkAssets.P5_ENTRANCE_SITE_REGION.position + Vector2i(120, 100)))
		var near = case[0] == Arrival.GATEWAY
		var ok = entrance.leaving and not scene.idle_reader.visible
		var paddled = false
		var walk = ""
		var told = false
		for ii in FRAME_LIMIT:
			if harness.module.current_route.name != "entrance":
				break
			paddled = paddled or scene.paddler.playing
			if scene.mattie.playing:
				walk = scene.mattie.sequence_name
			told = told or entrance.props.is_lenny_busy()
			harness.frame()
			harness.step()
		ok = ok and paddled == case[1] and told == near and walk == ("ExitToRight" if near else "ExitToRightPos2")
		ok = ok and harness.to_route("skill_site") and harness.module.current_route.path == 5
		var session = RrkSession.load_from(SAVE_DIRECTORY)
		session.set_active_profile(PLAYER_NAME)
		ok = ok and session.visited(13) and (session.story_id() > 0) == near
		runner.assert_true(ok, "T9 T13 the southeast region leaves for the skill site: " + str(case))
		_close(harness)

func _test_learn(runner: Node) -> void:
	var cases = [[Arrival.GATEWAY, true, "GotoLibrary"], [Arrival.GATEWAY, false, "GotoLibrary"], [Arrival.SKILL_SITE, false, "GotoLibraryPos2"]]
	for case in cases:
		var harness = _open(runner, _story_due, case[0])
		harness.settle()
		harness.screen().host_present = case[1]
		var story = harness.module.session.story_id()
		var ok = true
		var walk_name: String = case[2]
		for ii in 2:
			var entrance = harness.screen()
			var scene: RrkLakeEntrance = entrance.scene
			entrance.played_clips.clear()
			var clips: Array = entrance.played_clips
			harness.press_spot(RrkEntranceScreen.LEARN_SPOT)
			ok = ok and entrance.locked and entrance.leaving
			var walk = ""
			for jj in FRAME_LIMIT:
				if harness.module.current_route.name != "entrance":
					break
				if scene.mattie.playing:
					walk = scene.mattie.sequence_name
				harness.frame()
				harness.step()
			ok = ok and walk == walk_name and clips.has(RrkAssets.P5_ENTRANCE_MAT_LIBRARY_SOUND) == case[1]
			harness.step(CHANGE_TICKS)
			var route = harness.module.current_route
			ok = ok and route.name == "play_and_learn" and route.path == 5 and route.arrival == case[0] and route.host_present == case[1]
			harness.module.go_back()
			harness.step(CHANGE_TICKS)
			var back = harness.screen()
			ok = ok and back != null and back.locked and back.scene.mattie.sequence_name == "FromLibrary" and not back.scene.far
			harness.settle()
			ok = ok and not back.locked and back.scene.idle_reader.visible == case[1] and back.scene.canoe_one.visible == case[1]
			walk_name = "GotoLibrary"
		ok = ok and harness.module.session.story_id() == story
		runner.assert_true(ok, "T10 the north region walks to the library and returns twice: " + str(case))
		var screen = harness.screen()
		screen.idle_count = 0
		screen.last_draw = -1
		harness.step(IDLE_TICKS)
		runner.assert_true(screen.last_draw >= 0, "T12 the reminder stays armed after a library return")
		_close(harness)

func _test_props(runner: Node) -> void:
	var harness = _open(runner, _visited)
	var entrance = harness.screen()
	var scene: RrkLakeEntrance = entrance.scene
	harness.settle()
	for spot_name in ["sneeze", "yawn", "plant", RrkLakeEntrance.BARREL_SPOT, RrkLakeEntrance.SQUIRREL_SPOT]:
		var found = entrance.hotspots.spot_at(Vector2(entrance.hotspots.spot_rect(spot_name).get_center())) == spot_name
		harness.press_spot(spot_name)
		var player: RrkAnimationPlayer = scene.barrel if spot_name == RrkLakeEntrance.BARREL_SPOT else scene.squirrel
		if entrance.props.props.has(spot_name):
			player = entrance.props.props[spot_name].player
		player.advance(FRAME_MILLISECONDS * 2)
		var index = player.placement_index
		entrance.on_hotspot(spot_name)
		var ignored = player.playing and index > 0 and player.placement_index == index
		for ii in 100:
			player.advance(FRAME_MILLISECONDS)
		runner.assert_true(found and ignored and not player.playing and not entrance.locked, "T11 " + spot_name + " plays once and ignores clicks while playing")
	runner.assert_true(not scene.squirrel.visible, "T11 the squirrel hides at its end")
	var session = harness.module.session
	session.record().factoid_id = RrkLakeEntranceRules.LENNY_LIMIT - 1
	var positions: Array = []
	var unlocked = true
	for ii in 2:
		harness.press_spot(RrkEntranceProps.LENNY_SPOT)
		positions.append(session.lenny_position())
		unlocked = unlocked and not entrance.locked
		harness.settle()
	runner.assert_true(positions == [RrkLakeEntranceRules.LENNY_LIMIT, 1] and unlocked, "T11 T13 Lenny advances and wraps above 41 without locking")
	harness.stop()
	var saved = RrkSession.load_from(SAVE_DIRECTORY)
	saved.set_active_profile(PLAYER_NAME)
	runner.assert_true(saved.visited(13) and saved.lenny_position() == 1, "T13 leaving saves the visit and Lenny's position")
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_idle(runner: Node) -> void:
	var harness = _open(runner, _visited)
	var entrance = harness.screen()
	var scene: RrkLakeEntrance = entrance.scene
	harness.finishes_sounds = false
	harness.step(IDLE_TICKS + 2)
	var quiet = entrance.last_draw == -1
	harness.settle()
	entrance.idle_count = 0
	entrance.last_draw = -1
	harness.step(IDLE_TICKS - 1)
	var early = entrance.last_draw == -1
	harness.step(1)
	runner.assert_true(quiet and early and entrance.last_draw >= 0, "T12 one idle action after fifteen unlocked seconds")
	harness.settle()
	var in_range = true
	for ii in 40:
		var draw = entrance.run_idle()
		in_range = in_range and draw >= 0 and draw < RrkLakeEntranceRules.IDLE_DRAWS
		scene.stop_cast()
	runner.assert_true(in_range and not entrance.locked, "T12 draws stay in range and never lock")
	harness.settle()
	scene.idle(2)
	runner.assert_true(scene.talkers.reader_clicked.active, "T12 the Reader draw clicks the idle sprite")
	harness.settle()
	harness.press_spot(RrkEntranceProps.LENNY_SPOT)
	runner.assert_true(entrance.run_idle() == -1, "T12 no idle action while Lenny talks")
	_close(harness)

func _test_exit_routes(runner: Node) -> void:
	var exit_routes = preload("res://testing/suites/rrk_exit_routes.gd")
	for route in preload("res://testing/suites/rrk_exit_route_lake_entrance.gd").ROUTES:
		var harness = _start(runner)
		var portal_host = Node.new()
		portal_host.set_script(preload("res://testing/suites/rrk_exit_route_host.gd"))
		portal_host.module = harness.module
		portal_host.game_host = harness.host
		runner.assert_true(exit_routes.new().leave(portal_host, route), "T14 exit route " + route + " leaves the game")
		portal_host.free()
		_close(harness)
