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
	_test_baby(runner)
	_test_campsite_exit(runner)
	_test_site_exit(runner)
	_test_learn(runner)
	_test_props(runner)
	_test_idle(runner)
	_test_exit_routes(runner)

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

func _test_gateway_arrival(runner: Node) -> void:
	var harness = _start(runner)
	harness.module.replace_screen("entrance", 4)
	harness.step(CHANGE_TICKS)
	var entrance = harness.screen()
	var music = harness.host.music_player
	var ok = entrance != null and entrance.scene is RrkPaintEntrance and harness.module.stage.background_key == RrkAssets.P4_ENTRANCE_MAIN_BACKGROUND
	ok = ok and music.current_key() == RrkAssets.P4_ENTRANCE_MUSIC_SOUND and music.is_looping() and not entrance.allows_pop
	runner.assert_true(ok, "T1 the gateway leads to the paint entrance with looping music and no POP")
	_close(harness)
	var quiet = _open(runner, func(session): session.set_music_enabled(false))
	runner.assert_true(quiet.host.music_player.current_key() != RrkAssets.P4_ENTRANCE_MUSIC_SOUND, "T1 no music with Music off")
	_close(quiet)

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

func _test_mattie(runner: Node) -> void:
	for visit in [[false, Arrival.GATEWAY, LATE], [true, Arrival.GATEWAY, 0], [true, Arrival.GATEWAY, LATE], [true, Arrival.SKILL_SITE, LATE]]:
		var harness = _open(runner, func(session):
			if visit[0]:
				session.mark_visited(10)
			session.set_counter(4, visit[2]), visit[1])
		var entrance = harness.screen()
		var scene: RrkPaintEntrance = entrance.scene
		harness.settle()
		var previous = scene.standing
		entrance.played_clips.clear()
		scene.click_mattie()
		var speaker = scene.mat_stands if visit[1] == Arrival.GATEWAY else scene.mat_site
		var talking = entrance.locked and speaker.visible and (previous == speaker or not previous.visible)
		harness.settle()
		var ok = talking and not entrance.locked and entrance.played_clips == [RrkPaintEntranceRules.mattie_click_clip(visit[1], not visit[0], visit[2])]
		ok = ok and previous.visible and (previous == speaker or not speaker.visible)
		runner.assert_true(ok, "T6 a clicked Mattie says one locked line: " + str(visit))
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

func _test_campsite_exit(runner: Node) -> void:
	var cases = [["region", Arrival.GATEWAY], ["escape", Arrival.GATEWAY], ["android", Arrival.SKILL_SITE]]
	for case in cases:
		var harness = _open(runner, _visited, case[1])
		var entrance = harness.screen()
		var scene: RrkPaintEntrance = entrance.scene
		harness.settle()
		if case[0] == "region":
			harness.click(Vector2(RrkAssets.P4_ENTRANCE_CAMPSITE_REGION.position + Vector2i(10, 10)))
		elif case[0] == "escape":
			harness.press(KEY_ESCAPE)
		else:
			harness.module.handle_back()
		var walking = not scene.mat_leaves.playing
		if case[1] == Arrival.SKILL_SITE:
			walking = entrance.locked and scene.mat_site.sequence_name == "Goto4B"
		harness.to_route("campsite")
		runner.assert_true(walking and harness.module.current_route == {"name": "campsite", "path": 4}, "T8 " + case[0] + " leaves for the campsite")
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

func _test_learn(runner: Node) -> void:
	for arrival in [Arrival.GATEWAY, Arrival.SKILL_SITE]:
		var harness = _open(runner, _story_due, arrival)
		harness.settle()
		var story = harness.module.session.story_id()
		var present = arrival == Arrival.GATEWAY
		var ok = true
		for ii in 2:
			harness.press_spot(RrkEntranceProps.CLOCK_SPOT)
			harness.step(CHANGE_TICKS)
			var route = harness.module.current_route
			ok = ok and route.name == "play_and_learn" and route.path == 4 and route.arrival == arrival and route.host_present == present
			harness.module.go_back()
			harness.step(CHANGE_TICKS)
			var entrance = harness.screen()
			ok = ok and entrance != null and not entrance.locked and entrance.arrival == arrival and entrance.played_clips.is_empty()
			var scene: RrkPaintEntrance = entrance.scene
			ok = ok and (scene.mat_stands if present else scene.mat_site).visible and scene.baby_stands.visible == present
		ok = ok and harness.module.session.story_id() == story
		runner.assert_true(ok, "T10 the easel opens play and learn and returns: " + str(arrival))
		var screen = harness.screen()
		screen.idle_count = 0
		harness.step(IDLE_TICKS)
		runner.assert_true(screen.last_draw >= 0, "T13 the reminder stays armed after a learn return")
		_close(harness)

func _test_props(runner: Node) -> void:
	var harness = _open(runner, _visited)
	var entrance = harness.screen()
	var scene: RrkPaintEntrance = entrance.scene
	harness.settle()
	var easel_rect = entrance.hotspots.spot_rect(RrkEntranceProps.CLOCK_SPOT)
	entrance.played_clips.clear()
	entrance.hotspots.update_hover(Vector2(easel_rect.get_center()))
	runner.assert_true(entrance.played_clips == [RrkAssets.P4_ENTRANCE_MAT_EASEL_SOUND], "T11 pointing at the easel plays Mattie's line")
	var alternates = true
	for prop_name in ["bee", "flowers"]:
		var seen: Array = []
		for ii in 2:
			entrance.on_hotspot(prop_name)
			var player: RrkAnimationPlayer = entrance.props.props[prop_name].player
			seen.append(player)
			alternates = alternates and player.playing and player.visible
			for jj in 60:
				player.advance(FRAME_MILLISECONDS)
		alternates = alternates and seen[0] != seen[1] and not seen[0].visible
	entrance.on_hotspot("egg")
	runner.assert_true(alternates and entrance.props.props.egg.player.playing, "T12 bees and flowers alternate and the egg plays")
	var flag_point = Vector2(Rect2i(scene.mailbox.cel_origin, scene.mailbox.cel_regions[scene.mailbox.current_cel].size).get_center())
	var found = entrance.hotspots.spot_at(flag_point) == RrkPaintEntrance.MAILBOX_SPOT
	harness.click(flag_point)
	runner.assert_true(found and scene.mailbox.visible and scene.mailbox_flag.visible and scene.mailbox_flag.playing, "T12 the mailbox shows and plays the flag")
	for ii in 60:
		scene.mailbox_flag.advance(FRAME_MILLISECONDS)
	runner.assert_true(not scene.mailbox_flag.playing and scene.mailbox_flag.cel_origin.x > 500, "T12 the flag rests by the mailbox: " + str(scene.mailbox_flag.cel_origin))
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
	_close(harness)

func _test_idle(runner: Node) -> void:
	var harness = _open(runner, _visited)
	var entrance = harness.screen()
	var scene: RrkPaintEntrance = entrance.scene
	harness.finishes_sounds = false
	harness.step(IDLE_TICKS + 2)
	var quiet = entrance.last_draw == -1
	harness.settle()
	entrance.idle_count = 0
	entrance.last_draw = -1
	harness.step(IDLE_TICKS - 1)
	var early = entrance.last_draw == -1
	harness.step(1)
	runner.assert_true(quiet and early and entrance.last_draw >= 0, "T13 one idle action after thirteen unlocked seconds")
	harness.settle()
	var previous = entrance.last_draw
	var repeats = false
	for ii in 40:
		var draw = entrance.run_idle()
		repeats = repeats or draw == previous or draw < 0 or draw >= RrkPaintEntranceRules.IDLE_DRAWS
		previous = draw
		entrance.queue.clear()
		scene.stop_cast()
		entrance.run_locked(func(): pass)
	runner.assert_true(not repeats, "T13 draws stay in range and never repeat")
	scene.idle(3)
	runner.assert_true(entrance.props.clock.playing and harness.module.current_route.name == "entrance", "T13 the easel draw animates without opening")
	harness.settle()
	entrance.host_present = false
	entrance.played_clips.clear()
	scene.idle(5)
	runner.assert_true(entrance.played_clips.is_empty() and not entrance.locked, "T13 the Baby Bear draw needs Baby Bear")
	harness.press_spot(RrkEntranceProps.LENNY_SPOT)
	runner.assert_true(entrance.run_idle() == -1, "T13 no idle action while Lenny talks")
	_close(harness)

func _test_exit_routes(runner: Node) -> void:
	var exit_routes = preload("res://testing/suites/rrk_exit_routes.gd")
	for route in preload("res://testing/suites/rrk_exit_route_paint_entrance.gd").ROUTES:
		var harness = _start(runner)
		var portal_host = Node.new()
		portal_host.set_script(preload("res://testing/suites/rrk_exit_route_host.gd"))
		portal_host.module = harness.module
		portal_host.game_host = harness.host
		runner.assert_true(exit_routes.new().leave(portal_host, route), "T15 exit route " + route + " leaves the game")
		portal_host.free()
		_close(harness)
