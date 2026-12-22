extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const Arrival = RrkEntranceRules.Arrival
const Screen = preload("res://game/rrk/action_reaction/rrk_action_reaction_screen.gd")
const State = RrkActionReactionScreen.State
const After = RrkActionReactionRules.After
const Story = RrkActionReactionRules.Story

const SAVE_DIRECTORY = "user://test_rrk_action_reaction/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const STEP_LIMIT = 40
const PICTURE_POINT = Vector2(120, 300)

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrkActionReactionScreen:
		return module.flow.base_screen() as RrkActionReactionScreen

	func press_spot(spot_name: String) -> void:
		var rect = screen().hotspots.spot_rect(spot_name)
		click(Vector2(rect.get_center()))

	func finish_clip() -> void:
		host.sound_pool.stop(screen().handle)

	func settle() -> bool:
		for ii in STEP_LIMIT:
			if screen().state == State.WAITING:
				return true
			if screen().state == State.AUTO_WAIT:
				screen().advance_animation(RrkAssets.P2_REACTION_AUTO_MILLISECONDS)
			else:
				finish_clip()
		return false

	func read_to(after: RrkActionReactionRules.After) -> bool:
		for ii in STEP_LIMIT:
			if not settle():
				return false
			if screen().rules.after() == after:
				return true
			press_spot(RrkActionReactionScreen.PICTURE_SPOT)
		return false

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_entry(runner)
	_test_instructions(runner)
	_test_pages(runner)
	_test_choices(runner)
	_test_exits(runner)
	_test_exit_routes(runner)

func _open(runner: Node, intro_played: bool = true, music: bool = true, learn: bool = true) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrk", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.finishes_sounds = false
	harness.module = RrkModule.new()
	harness.start_module()
	var session = harness.module.session
	session.create_profile(PLAYER_NAME)
	session.set_active_profile(PLAYER_NAME)
	session.set_music_enabled(music)
	if intro_played:
		session.mark_scene_e_intro_played(2)
	if learn:
		harness.module.open_learn(2, Arrival.GATEWAY, true)
		harness.step(CHANGE_TICKS)
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _lights_shown(screen: Screen) -> Array:
	return screen.lights.map(func(light): return light.visible)

func _regions(screen: Screen) -> int:
	var spots = Screen.ENDING_SPOTS + [Screen.SAME_STORY_SPOT, Screen.OTHER_STORY_SPOT]
	return spots.filter(func(spot_name): return screen.hotspots.has_spot(spot_name)).size()

func _test_entry(runner: Node) -> void:
	for music in [true, false]:
		var harness = _open(runner, true, music)
		var screen = harness.screen()
		var ok = screen != null and harness.module.stage.background_key == RrkAssets.P2_REACTION_BACKGROUND
		ok = ok and screen.instructions.current_cel == 0 and screen.picture == null and _lights_shown(screen) == [false, false]
		ok = ok and screen.exit_sprite.current_cel == 0 and not screen.allows_pop
		var player = harness.host.music_player
		var playing = player != null and player.current_key() == RrkAssets.P2_REACTION_MUSIC_SOUND and not player.is_idle()
		ok = ok and playing == music
		runner.assert_true(ok, "T1 the board starts bare, with music " + str(music))
		_close(harness)

func _test_instructions(runner: Node) -> void:
	for first_visit in [true, false]:
		var harness = _open(runner, not first_visit)
		var screen = harness.screen()
		var expected = RrkAssets.P2_REACTION_INTRO_SOUND if first_visit else RrkAssets.P2_REACTION_INTRO_AGAIN_SOUND
		var cels: Array = []
		var before = 0
		for time in RrkAssets.P2_REACTION_FLASH_MILLISECONDS:
			screen.advance_animation(time - before)
			before = time
			cels.append(screen.instructions.current_cel)
		harness.press_spot(Screen.EXIT_SPOT)
		harness.press(KEY_ESCAPE)
		harness.module.handle_back()
		var ok = screen.locked and not screen.leaving and screen.played_clips == [expected]
		ok = ok and cels == ([1, 0, 1, 0] if first_visit else [0, 0, 0, 0])
		runner.assert_true(ok, "T2 locked instructions, first visit " + str(first_visit))
		harness.finish_clip()
		ok = screen.instructions == null and _lights_shown(screen) == [true, true] and screen.picture.visible and screen.picture.current_cel == 0
		ok = ok and screen.played_clips == [expected, screen.rules.sound()] and screen.rules.story() == Story.PIE
		runner.assert_true(ok, "T3 the story follows the instructions without a page sound")
		_close(harness)

func _test_pages(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	harness.finish_clip()
	harness.click(PICTURE_POINT)
	var ok = screen.locked and screen.state == State.NARRATING and screen.reader.sequence_name == "Talk"
	harness.finish_clip()
	ok = ok and not screen.locked and screen.state == State.WAITING
	screen.played_clips.clear()
	harness.press_spot(Screen.PICTURE_SPOT)
	ok = ok and screen.locked and screen.state == State.TURNING and screen.played_clips == [RrkAssets.P2_REACTION_PAGE_SOUND]
	harness.finish_clip()
	ok = ok and screen.played_clips == [RrkAssets.P2_REACTION_PAGE_SOUND, screen.rules.sound()]
	runner.assert_true(ok, "T4 a click turns a CLICK page with the effect before the clip")
	harness.settle()
	screen.played_clips.clear()
	harness.press_spot(Screen.PICTURE_SPOT)
	ok = screen.rules.cel() == -1 and not screen.picture.visible and screen.played_clips == [screen.rules.sound()]
	harness.finish_clip()
	screen.played_clips.clear()
	harness.click(PICTURE_POINT)
	harness.press(KEY_ESCAPE)
	harness.press_spot(Screen.EXIT_SPOT)
	screen.advance_animation(RrkAssets.P2_REACTION_AUTO_MILLISECONDS - 1)
	ok = ok and screen.state == State.AUTO_WAIT and screen.locked and not screen.leaving and screen.played_clips.is_empty()
	screen.advance_animation(1)
	ok = ok and screen.state == State.TURNING and screen.picture.visible and screen.picture.current_cel == screen.rules.cel()
	runner.assert_true(ok, "T5 an AUTO page turns itself 500 ms after its clip")
	_close(harness)

func _test_choices(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	harness.finish_clip()
	for story in [Story.PIE, Story.BUBBLES]:
		for ending in 3:
			var reached = harness.read_to(After.ENDINGS)
			var played = screen.played_clips.size()
			harness.click(PICTURE_POINT)
			var ok = reached and _regions(screen) == 3 and not screen.hotspots.has_spot(Screen.PICTURE_SPOT) and screen.played_clips.size() == played
			runner.assert_true(ok, "T6 three regions wait and the picture does not turn")
			screen.played_clips.clear()
			harness.press_spot(Screen.ENDING_SPOTS[ending])
			var chain_start: Array = RrkAssets.reaction_stories()[story][ending + 1][0]
			ok = screen.played_clips == [chain_start[1]] and screen.picture.current_cel == chain_start[0] and _regions(screen) == 0
			runner.assert_true(ok, "T6 ending %d of story %d starts at once" % [ending, story])
			ok = harness.read_to(After.NEXT) and _regions(screen) == 2 and screen.picture.visible
			runner.assert_true(ok, "T7 the ending leads to the two what next pictures")
			if ending < 2:
				screen.played_clips.clear()
				harness.press_spot(Screen.SAME_STORY_SPOT)
				ok = screen.rules.story() == story and not screen.picture.visible and _regions(screen) == 0
				ok = ok and screen.played_clips == [RrkAssets.key(RrkAssets.P2_REACTION_LIBRARY, 100009)]
				ok = ok and harness.read_to(After.ENDINGS)
				runner.assert_true(ok, "T8 the same story offers its endings again")
				harness.press_spot(Screen.ENDING_SPOTS[0])
				harness.read_to(After.NEXT)
				harness.press_spot(Screen.SAME_STORY_SPOT)
		screen.played_clips.clear()
		harness.press_spot(Screen.OTHER_STORY_SPOT)
		var other = Story.BUBBLES if story == Story.PIE else Story.PIE
		var start: Array = RrkAssets.reaction_stories()[other][0][0]
		var ok = screen.rules.story() == other and screen.played_clips == [start[1]] and screen.picture.visible and screen.picture.current_cel == 0
		runner.assert_true(ok, "T9 the other story starts at its first page")
	_close(harness)

func _test_exits(runner: Node) -> void:
	for way in ["sprite", "escape", "android"]:
		var harness = _open(runner, false)
		var screen = harness.screen()
		harness.finish_clip()
		harness.read_to(After.ENDINGS)
		harness.press_spot(Screen.ENDING_SPOTS[0])
		harness.read_to(After.NEXT)
		harness.press_spot(Screen.OTHER_STORY_SPOT)
		harness.settle()
		var rect = screen.hotspots.spot_rect(Screen.EXIT_SPOT)
		screen.hotspots.update_hover(Vector2(rect.get_center()))
		var ok = screen.exit_sprite.current_cel == 1
		screen.hotspots.update_hover(PICTURE_POINT)
		ok = ok and screen.exit_sprite.current_cel == 0
		runner.assert_true(ok, "T10 the exit highlights under the pointer")
		if way == "sprite":
			harness.press_spot(Screen.EXIT_SPOT)
		elif way == "escape":
			harness.press(KEY_ESCAPE)
		else:
			harness.module.handle_back()
		ok = screen.leaving
		harness.step(CHANGE_TICKS)
		var entrance = harness.module.flow.base_screen() as RrkEntranceScreen
		var route: Dictionary = harness.module.current_route
		ok = ok and entrance != null and entrance.path == 2 and route.arrival == Arrival.LEARN and entrance.arrival == Arrival.GATEWAY
		runner.assert_true(ok, "T10 " + way + " returns to the entrance")
		var stored = RrkSession.load_from(SAVE_DIRECTORY)
		stored.set_active_profile(PLAYER_NAME)
		ok = stored.scene_e_intro_played(2)
		harness.module.open_learn(2, Arrival.GATEWAY, true)
		harness.step(CHANGE_TICKS)
		ok = ok and harness.screen().rules.story() == Story.PIE and harness.screen().played_clips == [RrkAssets.P2_REACTION_INTRO_AGAIN_SOUND]
		runner.assert_true(ok, "T11 leaving saves the intro flag and re-entry starts at pie")
		_close(harness)

func _test_exit_routes(runner: Node) -> void:
	for route in preload("res://testing/suites/rrk_exit_route_action_reaction.gd").ROUTES:
		var harness = _open(runner, true, true, false)
		var routes = preload("res://testing/suites/rrk_exit_routes.gd").new()
		var portal_host = Node.new()
		portal_host.set_script(preload("res://testing/suites/rrk_exit_route_host.gd"))
		portal_host.module = harness.module
		portal_host.game_host = harness.host
		runner.assert_true(routes.leave(portal_host, route), "T12 exit route " + route + " leaves the game")
		portal_host.free()
		_close(harness)
