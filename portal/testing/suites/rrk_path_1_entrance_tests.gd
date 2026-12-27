extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const Arrival = RrkEntranceRules.Arrival

const SAVE_DIRECTORY = "user://test_rrk_entrance/"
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
		return play_until(func(): return screen() != null and not screen().locked and not screen().queue.is_busy() and not _talking())

	func _talking() -> bool:
		var current = screen()
		return current.props.is_lenny_busy() or current.scene.near_talker.active or current.scene.far_talker.active

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_first_visit(runner)
	_test_later_visit(runner)
	_test_site_arrival(runner)
	_test_depth(runner)
	_test_mattie(runner)
	_test_campsite_exit(runner)
	_test_site_exit(runner)
	_test_learn(runner)
	_test_props_and_idle(runner)

func _open(runner: Node, prepare: Callable = Callable(), arrival: Arrival = Arrival.GATEWAY) -> Harness:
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
	harness.module.show_entrance(1, arrival, arrival, true)
	harness.step(CHANGE_TICKS)
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _visited(session) -> void:
	session.mark_visited(1)

func _story_due(session) -> void:
	session.mark_visited(1)
	session.set_counter(1, 12)
	session.set_counter(2, 12)

func _test_first_visit(runner: Node) -> void:
	var harness = _open(runner)
	var entrance = harness.screen()
	var scene = entrance.scene
	var music = harness.host.music_player
	var stage = harness.module.stage
	var ok = stage.background_key == RrkAssets.P1_ENTRANCE_MAIN_BACKGROUND and music.current_key() == RrkAssets.P1_ENTRANCE_MUSIC_SOUND
	runner.assert_true(ok and music.is_looping() and not entrance.allows_pop, "T1 the entrance shows its backdrop, loops music, and has no POP")
	runner.assert_true(entrance.locked and entrance.hotspots.input_locked and scene.matties[0].sequence_name == "Enter", "T2 the first visit is locked through Enter")
	var together = harness.play_until(func(): return scene.readers[1].playing and scene.matties[1].playing)
	runner.assert_true(together and harness.module.session.visited(1), "T2 both conversation sheets play together and the visit is marked")
	var backgrounds: Array = []
	var clean = true
	for background_key in [RrkAssets.P1_ENTRANCE_CUT_ONE_BACKGROUND, RrkAssets.P1_ENTRANCE_CUT_TWO_BACKGROUND, RrkAssets.P1_ENTRANCE_CUT_THREE_BACKGROUND]:
		harness.play_until(func(): return stage.background_key == background_key)
		backgrounds.append(stage.background_key == background_key)
		var shown = stage.actor_layer.get_children().filter(func(child): return child.visible)
		clean = clean and shown.size() == 1 and entrance.cursor_hidden
		harness.press(KEY_ESCAPE)
		harness.press_spot(RrkEntranceScreen.CAMPSITE_SPOT)
		harness.press_spot(RrkEntranceProps.CLOCK_SPOT)
		entrance.handle_back()
	runner.assert_true(backgrounds == [true, true, true] and clean, "T2 three cut scenes run in order without scene sprites")
	runner.assert_true(harness.screen() == entrance and not entrance.leaving, "T3 input during the cut scenes does nothing")
	harness.play_until(func(): return scene.near_talker.active and scene.readers[2].playing, false)
	var back = stage.background_key == RrkAssets.P1_ENTRANCE_MAIN_BACKGROUND and not entrance.cursor_hidden
	harness.settle()
	ok = back and not entrance.locked and entrance.played_clips == [RrkAssets.P1_ENTRANCE_MAT_BACK_SOUND]
	ok = ok and not entrance.host_present and scene.readers.values().all(func(player): return not player.visible)
	runner.assert_true(ok, "T2 Mattie talks, the reader walks off, and input unlocks")
	_close(harness)
	var quiet = _open(runner, func(session): session.set_music_enabled(false))
	runner.assert_true(quiet.host.music_player.current_key() != RrkAssets.P1_ENTRANCE_MUSIC_SOUND, "T1 no music with Music off")
	_close(quiet)

func _test_later_visit(runner: Node) -> void:
	var harness = _open(runner, _visited)
	var scene = harness.screen().scene
	var played = harness.play_until(func(): return scene.readers[3].playing)
	harness.settle()
	var ok = played and scene.reader_number == 0 and scene.readers[0].visible and harness.module.stage.background_key == RrkAssets.P1_ENTRANCE_MAIN_BACKGROUND
	runner.assert_true(ok, "T4 a later visit plays Movie3 and leaves the idle reader")
	scene.click("reader")
	var clicked = scene.readers[4].playing and scene.reader_number == 4
	harness.play_until(func(): return scene.reader_number == 0)
	runner.assert_true(clicked and scene.reader_number == 0, "T4 a clicked reader plays Movie6 and returns to idle")
	_close(harness)

func _test_site_arrival(runner: Node) -> void:
	var harness = _open(runner, _story_due, Arrival.SKILL_SITE)
	var entrance = harness.screen()
	var session = harness.module.session
	var first = entrance.locked and entrance.props.is_lenny_busy() and session.story_id() > 0 and not entrance.scene.matties[0].playing
	harness.play_until(func(): return entrance.scene.matties[0].sequence_name == "EnterD")
	var entered = entrance.scene.matties[0].sequence_name == "EnterD"
	harness.settle()
	var no_reader = entrance.scene.readers.values().all(func(player): return not player.visible)
	runner.assert_true(first and entered and no_reader, "T5 a due story plays before EnterD with no reader")
	_close(harness)

func _test_depth(runner: Node) -> void:
	var harness = _open(runner, _visited, Arrival.SKILL_SITE)
	var screen = harness.screen()
	var mattie: RrkAnimationPlayer = screen.scene.matties[RrkCampEntrance.MATTIE_WALKER]
	var tree: RrkAnimationPlayer = screen.props.props.tree.player
	var hidden_by = screen.props.props.values().filter(func(prop): return prop.player.z_index >= mattie.z_index)
	runner.assert_true(hidden_by.is_empty() and tree.z_index < screen.props.props.rock.player.z_index, "Mattie walks in front of the camp's things, and the tree stands behind them")
	var trunk = Vector2(70, 216)
	var tree_covers = Rect2i(tree.cel_origin, tree.cel_regions[tree.current_cel].size).has_point(Vector2i(trunk))
	runner.assert_true(tree_covers and screen.hotspots.spot_at(trunk) == RrkEntranceScreen.CAMPSITE_SPOT, "the way to the campsite lies over the tree")
	_close(harness)

func _test_mattie(runner: Node) -> void:
	for arrival in [Arrival.GATEWAY, Arrival.SKILL_SITE]:
		for supplies in [0, 12]:
			var harness = _open(runner, func(session):
				session.mark_visited(1)
				session.set_counter(1, supplies), arrival)
			var entrance = harness.screen()
			harness.settle()
			entrance.played_clips.clear()
			entrance.scene.click("mattie")
			harness.frame(false)
			entrance.scene.click_mattie()
			harness.settle()
			var rest = "Rest2" if arrival == Arrival.GATEWAY else "Rest"
			var ok = entrance.played_clips == [RrkEntranceRules.mattie_click_clip(arrival, supplies)] and entrance.scene.matties[0].sequence_name == rest
			runner.assert_true(ok, "T6 Mattie says one line per click: " + str(arrival) + " " + str(supplies))
			_close(harness)

func _test_campsite_exit(runner: Node) -> void:
	for way in ["region", "escape", "android"]:
		for arrival in [Arrival.GATEWAY, Arrival.SKILL_SITE]:
			var harness = _open(runner, _visited, arrival)
			var entrance = harness.screen()
			entrance.handle_back()
			harness.press(KEY_ESCAPE)
			var ignored = not entrance.leaving
			harness.settle()
			if way == "region":
				harness.press_spot(RrkEntranceScreen.CAMPSITE_SPOT)
			elif way == "escape":
				harness.press(KEY_ESCAPE)
			else:
				harness.module.handle_back()
			var sequence = "Leave" if arrival == Arrival.GATEWAY else "LeaveLong"
			var walking = entrance.locked and entrance.scene.matties[0].sequence_name == sequence
			harness.play_until(func(): return harness.module.current_route.name == "campsite")
			harness.step(CHANGE_TICKS)
			runner.assert_true(ignored and walking and harness.module.current_route == {"name": "campsite", "path": 1}, "T7 " + way + " leaves with " + sequence)
			_close(harness)

func _test_site_exit(runner: Node) -> void:
	var cases = [[Arrival.GATEWAY, true, "Movie8"], [Arrival.GATEWAY, false, "Movie8B"], [Arrival.SKILL_SITE, true, "GoPath1D"]]
	for case in cases:
		var harness = _open(runner, _visited, case[0])
		var entrance = harness.screen()
		harness.settle()
		entrance.host_present = case[1]
		harness.press_spot(RrkEntranceScreen.SITE_SPOT)
		var ok = entrance.scene.matties[0].sequence_name == case[2] and entrance.scene.readers[6].playing == (case[2] == "Movie8")
		harness.play_until(func(): return harness.module.current_route.name == "skill_site")
		ok = ok and harness.module.current_route.name == "skill_site"
		harness.step(CHANGE_TICKS)
		harness.module.go_back()
		harness.step(CHANGE_TICKS)
		ok = ok and harness.screen() != null and harness.screen().arrival == Arrival.SKILL_SITE
		runner.assert_true(ok, "T8 southeast walks " + case[2] + " to the skill site and back")
		_close(harness)
	var harness = _open(runner, _visited)
	var entrance = harness.screen()
	harness.settle()
	_story_due(harness.module.session)
	harness.press_spot(RrkEntranceScreen.SITE_SPOT)
	var told = harness.play_until(func(): return entrance.props.is_lenny_busy(), false)
	var stayed = harness.module.current_route.name == "entrance"
	harness.play_until(func(): return harness.module.current_route.name == "skill_site")
	harness.step(CHANGE_TICKS)
	var stored = RrkSession.load_from(SAVE_DIRECTORY)
	stored.set_active_profile(PLAYER_NAME)
	runner.assert_true(told and stayed and harness.module.current_route.name == "skill_site", "T8 a due story plays before leaving")
	runner.assert_true(stored.visited(1) and stored.story_id() > 0, "T13 leaving saves the visit and the story position")
	_close(harness)

func _test_learn(runner: Node) -> void:
	for arrival in [Arrival.GATEWAY, Arrival.SKILL_SITE]:
		var harness = _open(runner, _story_due, arrival)
		harness.settle()
		var position = harness.module.session.story_id()
		harness.press_spot(RrkEntranceProps.CLOCK_SPOT)
		harness.step(CHANGE_TICKS)
		var route = harness.module.current_route
		var ok = route.name == "play_and_learn" and route.arrival == arrival and route.host_present
		harness.module.go_back()
		harness.step(CHANGE_TICKS)
		var entrance = harness.screen()
		var rest = "Rest2" if arrival == Arrival.GATEWAY else "Rest"
		ok = ok and entrance != null and not entrance.locked and entrance.arrival == arrival and entrance.played_clips.is_empty()
		ok = ok and entrance.scene.matties[0].sequence_name == rest and entrance.scene.readers[0].visible == (arrival == Arrival.GATEWAY)
		ok = ok and harness.module.session.story_id() == position
		runner.assert_true(ok, "T9 the clock opens play and learn and returns: " + str(arrival))
		_close(harness)

func _test_props_and_idle(runner: Node) -> void:
	var harness = _open(runner, _visited)
	var entrance = harness.screen()
	harness.finishes_sounds = false
	harness.step(IDLE_TICKS + 2)
	var quiet = entrance.last_draw == -1
	harness.settle()
	var clock_rect = entrance.hotspots.spot_rect(RrkEntranceProps.CLOCK_SPOT)
	entrance.played_clips.clear()
	entrance.hotspots.update_hover(Vector2(clock_rect.get_center()))
	runner.assert_true(entrance.played_clips == [RrkAssets.P1_ENTRANCE_MAT_CLOCK_SOUND], "T10 pointing at the clock plays Mattie's line")
	var replayed = true
	for prop_name in entrance.props.props:
		var player: RrkAnimationPlayer = entrance.props.props[prop_name].player
		for ii in 2:
			harness.press_spot(prop_name)
			replayed = replayed and player.playing and player.placement_index == 0
			player.advance(500)
	runner.assert_true(replayed, "T11 every prop restarts on each click")
	var session = harness.module.session
	var limit = session.trivia_limit()
	session.record().factoid_id = limit - 1
	var positions: Array = []
	for ii in 2:
		harness.press_spot(RrkEntranceProps.LENNY_SPOT)
		positions.append(session.lenny_position())
		harness.settle()
	runner.assert_true(positions == [limit, 1], "T11 Lenny advances and wraps at the limit")
	harness.settle()
	entrance.idle_count = 0
	harness.step(IDLE_TICKS - 1)
	var early = entrance.last_draw == -1
	harness.step(1)
	runner.assert_true(quiet and early and entrance.last_draw >= 0, "T12 one idle action after thirteen unlocked seconds")
	harness.settle()
	harness.press_spot(RrkEntranceProps.LENNY_SPOT)
	runner.assert_true(entrance.run_idle() == -1, "T12 no idle action while Lenny plays")
	_close(harness)
