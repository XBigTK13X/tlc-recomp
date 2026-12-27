extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrk_campsite/"
const PACK_PATH = "res://retail/rrk.tlczip"
const CHANGE_TICKS = 3
const PLAYER_NAME = "Amy"
const FRAME_MILLISECONDS = 125
const ARRIVAL_FRAME_LIMIT = 120
const EXPECTED_REGIONS = [Rect2i(344, 140, 133, 116), Rect2i(18, 182, 111, 141), Rect2i(94, 311, 168, 148), Rect2i(505, 225, 135, 158), Rect2i(140, 105, 111, 141)]
const EXPECTED_CURSORS = ["arrow_ne", "arrow_w", "arrow_sw", "arrow_se", "arrow_nw"]
const STAGE_CASES = [[0, 0], [2, 0], [3, 1], [5, 1], [6, 2], [9, 3], [11, 3], [12, 4]]
const PLAIN_MODES = [0, 6, 12, 13]
const MATTIE = RrkCampsiteCast.Side.MATTIE
const CHARLIE = RrkCampsiteCast.Side.CHARLIE

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrkCampsiteScreen:
		return module.flow.base_screen() as RrkCampsiteScreen

	func press_spot(spot_name: String) -> void:
		click(Vector2(screen().hotspots.spot_rect(spot_name).get_center()))
		step(CHANGE_TICKS)

	func hover_spot(spot_name: String) -> void:
		var event = InputEventMouseMotion.new()
		event.position = Vector2(screen().hotspots.spot_rect(spot_name).get_center())
		module.flow.handle_input(event)

	func play_until(condition: Callable) -> bool:
		for ii in ARRIVAL_FRAME_LIMIT:
			if condition.call():
				return true
			screen().advance_animation(FRAME_MILLISECONDS)
		return condition.call()

	func finish_sound(handle: int, key: String) -> void:
		host.sound_pool.finished.emit(handle, key)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_layout(runner)
	_test_plain_modes(runner)
	_test_walk_in(runner)
	_test_owl(runner)
	_test_items(runner)
	_test_lenny(runner)
	_test_cast_clicks(runner)
	_test_sign_press(runner)
	_test_radio(runner)
	_test_list_and_music(runner)
	_test_announcements(runner)
	_test_idle_reminder(runner)
	_test_quit_and_pop(runner)
	_test_cursors(runner)
	_test_draw_order(runner)

func _open(runner: Node, mode: int = 0, prepare: Callable = Callable()) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrk", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = RrkModule.new()
	harness.start_module()
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.set_active_profile(PLAYER_NAME)
	if prepare.is_valid():
		prepare.call(harness.module.session)
	harness.module.replace_screen("campsite", mode)
	harness.step(CHANGE_TICKS)
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _sound_keys(player: RrkAnimationPlayer, sequence_name: String) -> Array:
	var keys: Array = []
	for event in player.sequences[sequence_name].events:
		if int(event.type) == RrkAnimationPlayer.EventType.SOUND:
			keys.append(event.sound)
	return keys

func _test_layout(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	var regions_ok = true
	for path in range(1, 6):
		regions_ok = regions_ok and screen.hotspots.spot_rect(RrkCampsiteScreen.sign_spot(path)) == EXPECTED_REGIONS[path - 1]
	runner.assert_true(regions_ok and RrkAssets.CAMPSITE_SIGN_REGIONS == EXPECTED_REGIONS and RrkAssets.CAMPSITE_SIGN_CURSORS == EXPECTED_CURSORS, "the five sign regions and cursors match the spec and the id is the path number")
	runner.assert_true(harness.module.stage.background_key == RrkAssets.CAMPSITE_BACKGROUND and screen.sign_players.size() == 5 and not screen.sign_players.has(null), "the campsite shows its backdrop and five signs")
	runner.assert_true(screen.hotspots.spot_rect("speaker").position == Vector2i(3, 14) and screen.hotspots.spot_rect("list").position == Vector2i(2, 103) and screen.hotspots.spot_rect("jukebox").position == Vector2i(330, 345) and screen.hotspots.spot_rect("little_pop").position == Vector2i(299, 417), "Lenny, the list, the radio, and the little pop sit at their positions")
	_close(harness)

func _test_plain_modes(runner: Node) -> void:
	for mode in PLAIN_MODES:
		var harness = _open(runner, mode)
		var screen = harness.screen()
		var idle_shown = screen.cast.mattie[0].visible and screen.cast.charlie[0].visible
		runner.assert_true(not screen.locked and idle_shown and not screen.cast.is_busy(MATTIE) and not screen.cast.is_busy(CHARLIE), "mode " + str(mode) + " arrives unlocked with Mattie idle and no announcement")
		_close(harness)

func _test_walk_in(runner: Node) -> void:
	for mode in range(1, 6):
		var harness = _open(runner, mode)
		var screen = harness.screen()
		var clip = screen.cast.current_clip(MATTIE)
		runner.assert_true(screen.locked and clip.get("sequence", "") == "FromP" + str(mode), "mode " + str(mode) + " locks and plays FromP" + str(mode))
		var finished = harness.play_until(func(): return not screen.locked)
		runner.assert_true(finished and screen.cast.current_clip(MATTIE).get("sequence", "") == "NoNew", "mode " + str(mode) + " unlocks when the walk-in ends and announces nothing new")
		_close(harness)

func _test_owl(runner: Node) -> void:
	for mode in range(7, 12):
		var harness = _open(runner, mode)
		var screen = harness.screen()
		var keys = _sound_keys(screen.owl, "FromOwl")
		runner.assert_true(screen.locked and screen.owl.sequence_name == "FromOwl" and keys.size() == 2, "mode " + str(mode) + " locks and plays FromOwl with its two sounds")
		var finished = harness.play_until(func(): return not screen.locked)
		runner.assert_true(finished and not screen.owl.visible and not screen.leaving, "mode " + str(mode) + " ends the ride, hides the owl, and unlocks")
		_close(harness)

func _test_items(runner: Node) -> void:
	var stages_ok = true
	for stage_case in STAGE_CASES:
		stages_ok = stages_ok and RrkCampsiteItems.stage_for(stage_case[0]) == stage_case[1]
	runner.assert_true(stages_ok, "counts 0 to 12 map to the camp item stages")
	var harness = _open(runner, 0, func(session): session.set_counter(4, 12))
	var items = harness.screen().items
	runner.assert_true(items.visible_indexes(4).size() == 6 and items.visible_indexes(1).is_empty(), "path 4 shows all six items at 12 and an empty site shows none")
	_close(harness)
	for count in [3, 6, 9]:
		harness = _open(runner, 0, func(session): session.set_counter(4, count))
		runner.assert_true(harness.screen().items.visible_indexes(4).size() == count / 3 + 2, "path 4 at " + str(count) + " accumulates items")
		_close(harness)
	for path in [1, 2, 5]:
		harness = _open(runner, 0, func(session): session.set_counter(path, 9))
		items = harness.screen().items
		var shown: Array = []
		for ii in 4:
			items.click(path, 0)
			shown.append(items.visible_indexes(path))
		runner.assert_true(shown == [[2], [1], [0], [2]], "path " + str(path) + " item clicks walk down through the stages and wrap")
		_close(harness)
	harness = _open(runner, 0, func(session): session.set_counter(3, 12))
	items = harness.screen().items
	runner.assert_true(items.visible_indexes(3).size() == 2 and not items.click(3, 0) and items.click(3, 2), "path 3 shows two items at 12 and only the clickable one plays")
	_close(harness)

func _test_lenny(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	for ii in 42:
		screen.click_lenny()
	var expected: Array = []
	for ii in 41:
		expected.append(RrkAssets.lenny_trivia_sound(ii))
	expected.append(RrkAssets.lenny_trivia_sound(0))
	runner.assert_true(screen.played_clips == expected and screen.cast.lenny_talking(), "Lenny plays clips 1 to 41 in order and wraps to 1")
	screen.cast.on_sound_finished(screen.cast.lenny_handle)
	runner.assert_true(not screen.cast.lenny_talking(), "Lenny rests when the clip ends")
	_close(harness)

func _test_cast_clicks(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	for ii in 4:
		screen.click_mattie()
	var goals = RrkAssets.CAMPSITE_MATTIE_GOAL_SOUNDS
	runner.assert_true(screen.played_clips == [goals[0], goals[1], goals[2], goals[0]], "Mattie's goal clips cycle in order")
	runner.assert_true(screen.cast.current_clip(MATTIE).sequence == "Talk", "Mattie talks while the clip plays")
	screen.cast.on_sound_finished(screen.cast.talk_handles[MATTIE])
	runner.assert_true(not screen.cast.is_busy(MATTIE) and screen.cast.mattie[0].visible, "Mattie returns to idle when the clip ends")
	screen.played_clips.clear()
	screen.click_charlie()
	runner.assert_true(screen.played_clips == [RrkAssets.CAMPSITE_CHARLIE_SOUND] and screen.cast.current_clip(CHARLIE).sequence == "Talk", "Charlie's first click plays his instruction line")
	screen.click_charlie()
	runner.assert_true(screen.cast.current_clip(CHARLIE).sequence == "Movie13" and screen.cast.current_clip(MATTIE).sequence == "Movie13", "Charlie's second click plays Movie13 on both")
	screen.click_charlie()
	runner.assert_true(screen.cast.current_clip(MATTIE).sequence == "Movie13", "Charlie is ignored while Mattie plays")
	_close(harness)

func _test_sign_press(runner: Node) -> void:
	for path in range(1, 6):
		var harness = _open(runner)
		var screen = harness.screen()
		harness.press_spot(RrkCampsiteScreen.sign_spot(path))
		var clip = screen.cast.current_clip(MATTIE)
		var keys = _sound_keys(screen.cast.mattie[8], "ToP" + str(path))
		runner.assert_true(screen.locked and clip.get("sequence", "") == "ToP" + str(path) and keys.size() == 1 and keys[0].begins_with(RrkAssets.LIBRARY_CAMPSITE), "sign " + str(path) + " locks input and plays ToP" + str(path) + " with the zip sound")
		runner.assert_true(screen.cast.mattie[8].z_index == screen.layer_base + RrkAssets.CAMPSITE_WALK_Z[path - 1], "sign " + str(path) + " walks Mattie at the path depth")
		harness.play_until(func(): return not screen.cast.is_busy(MATTIE) or screen.cast.current_clip(MATTIE).sequence != "ToP" + str(path))
		harness.step(CHANGE_TICKS)
		var route = harness.module.current_route
		runner.assert_true(route == {"name": "trail", "path": path} and harness.module.session.snapshot.path == path, "sign " + str(path) + " records the snapshot and replaces with trail " + str(path))
		_close(harness)

func _test_radio(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	harness.press_spot("jukebox")
	runner.assert_true(screen.locked and screen.played_clips == [RrkAssets.CAMPSITE_RADIO_SOUND] and harness.module.current_route.name == "campsite", "the radio locks input and plays its clip")
	harness.finish_sound(screen.radio_handle, RrkAssets.CAMPSITE_RADIO_SOUND)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_route == {"name": "dance_hall", "path": 0}, "the radio opens the dance hall when its clip ends")
	_close(harness)

func _test_list_and_music(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	var music = harness.host.music_player
	runner.assert_true(music != null and music.current_key() == RrkAssets.CAMPSITE_MUSIC, "the campsite music starts when Music is on")
	harness.press_spot("list")
	var top = harness.module.flow.top_screen()
	runner.assert_true(top is RrkSuppliesListScreen, "the list pushes supplies_list")
	harness.module.session.set_music_enabled(false)
	harness.module.go_back()
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.flow.top_screen() == screen and music.is_idle(), "resuming re-checks Music and stops the clip when it is off")
	harness.module.session.set_music_enabled(true)
	screen.refresh_music()
	runner.assert_true(music.current_key() == RrkAssets.CAMPSITE_MUSIC and not music.is_idle(), "turning Music on starts the clip")
	_close(harness)

func _test_announcements(runner: Node) -> void:
	var cases = [
		["gain on path 1", 1, "P1Stuff", func(session): session.award_supply(1)],
		["gain on path 2", 2, "P2Stuff", func(session): session.award_supply(2)],
		["gain on path 3", 3, "P3Stuff", func(session): session.award_supply(3)],
		["gain on path 4", 4, "P4Stuff", func(session): session.award_supply(4)],
		["gain on path 5", 5, "P3Stuff", func(session): session.award_supply(5)],
		["bonus change", 2, "Special", func(session): session.award_bonus(2)],
		["site already full", 3, "Extra", func(session): pass],
		["nothing new", 1, "NoNew", func(session): pass],
	]
	for case in cases:
		var path: int = case[1]
		var full = case[0] == "site already full"
		var bonus = case[0] == "bonus change"
		var prepare = func(session):
			if full:
				session.set_counter(path, RrkProgress.SUPPLY_MAX)
			if bonus:
				session.set_counter(path, RrkProgress.BONUS_TRIGGER_COUNT)
			session.take_departure_snapshot(path)
			case[3].call(session)
		var harness = _open(runner, 1, prepare)
		var screen = harness.screen()
		harness.play_until(func(): return not screen.locked)
		var mattie_clip = screen.cast.current_clip(MATTIE)
		var charlie_clip = screen.cast.current_clip(CHARLIE)
		runner.assert_true(mattie_clip.get("sequence", "") == case[2] and charlie_clip.get("sequence", "") == case[2], "announcement: " + case[0] + " plays " + case[2] + " on both")
		harness.play_until(func(): return not screen.cast.is_busy(MATTIE) and not screen.cast.is_busy(CHARLIE))
		runner.assert_true(screen.cast.mattie[0].visible and screen.cast.charlie[0].visible, "announcement: " + case[0] + " returns both to idle")
		_close(harness)

func _test_idle_reminder(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	screen.click_lenny()
	runner.assert_true(screen.run_idle_reminder() == -1, "the idle reminder never fires while Lenny talks")
	screen.cast.stop_lenny()
	screen.reminder_source = func(): return 1
	var first = screen.run_idle_reminder()
	var second = screen.run_idle_reminder()
	var third = screen.run_idle_reminder()
	runner.assert_true(first == 1 and second != first and third != second, "the idle reminder never repeats the last value")
	screen.reminder_source = Callable()
	var repeats = false
	var previous = -1
	for ii in 40:
		var value = screen.run_idle_reminder()
		repeats = repeats or value == previous or value < 0 or value > 2
		previous = value
	runner.assert_true(not repeats, "random reminders stay in 0 to 2 without repeating")
	_close(harness)

func _test_quit_and_pop(runner: Node) -> void:
	var harness = _open(runner)
	harness.press(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	var top = harness.module.flow.top_screen()
	runner.assert_true(top is RrkQuitScreen, "Escape pushes quit_box")
	_close(harness)
	harness = _open(runner, 1)
	harness.press(KEY_ESCAPE)
	harness.module.handle_back()
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.flow.top_screen() == harness.screen(), "Escape and back are ignored while input is locked")
	_close(harness)
	harness = _open(runner)
	var event = EngineTestSupport.key_press(KEY_P)
	event.ctrl_pressed = true
	harness.module.flow.handle_input(event)
	harness.step(CHANGE_TICKS)
	top = harness.module.flow.top_screen()
	runner.assert_true(top is RrkPopScreen, "Ctrl+P opens pop")
	_close(harness)
	harness = _open(runner, 0, func(session): session.practice = true)
	harness.module.flow.handle_input(event)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.flow.top_screen() == harness.screen(), "Ctrl+P does nothing in practice")
	_close(harness)

func _cursor_over(harness: Harness, spot_name: String) -> String:
	var hotspots = harness.module.flow.top_screen().hotspots
	var rect = hotspots.spot_rect(spot_name)
	for row in range(rect.position.y, rect.end.y, 4):
		for column in range(rect.position.x, rect.end.x, 4):
			if hotspots.spot_at(Vector2(column, row)) == spot_name:
				return _cursor_at(harness, Vector2(column, row))
	return "unreachable"

func _cursor_at(harness: Harness, point: Vector2) -> String:
	var event = InputEventMouseMotion.new()
	event.position = point
	harness.module.flow.handle_input(event)
	harness.module.update_cursor()
	return harness.host.cursors.current_name

func _test_cursors(runner: Node) -> void:
	var harness = _open(runner)
	var shown: Array = []
	for path in range(1, RrkAssets.PATH_COUNT + 1):
		shown.append(_cursor_over(harness, RrkCampsiteScreen.sign_spot(path)))
	runner.assert_true(shown == EXPECTED_CURSORS, "each campsite sign shows its arrow: " + str(shown))
	var over_speaker = _cursor_over(harness, RrkCampsiteScreen.SPEAKER_SPOT)
	var off_speaker = _cursor_at(harness, Vector2.ZERO)
	runner.assert_true(over_speaker == "hand" and off_speaker == "arrow", "the hand shows over the speaker and the arrow returns off it: " + over_speaker + " then " + off_speaker)
	harness.module.show_screen("supplies_list")
	harness.step(CHANGE_TICKS)
	var edges: Array = []
	for edge in RrkAssets.ITEMS_EDGE_REGIONS.size():
		edges.append(_cursor_over(harness, RrkSuppliesListScreen.edge_spot(edge)))
	runner.assert_true(edges == ["arrow_w", "arrow_n", "arrow_e", "arrow_s"], "each supplies list edge shows its arrow: " + str(edges))
	var missing = RrkAssets.CURSOR_NAMES.filter(func(cursor_name): return not harness.host.cursors.has_cursor(cursor_name))
	runner.assert_true(missing.is_empty(), "every cursor loads from the pack: " + str(missing))
	harness.module.show_screen("owl_ride", 1)
	harness.step(CHANGE_TICKS)
	harness.module.update_cursor()
	runner.assert_true(harness.host.cursors.is_hidden, "the cursor hides during the owl ride")
	_close(harness)

func _test_draw_order(runner: Node) -> void:
	var harness = _open(runner, 0, func(session):
		for path in range(1, RrkAssets.PATH_COUNT + 1):
			session.set_counter(path, RrkProgress.SUPPLY_MAX))
	var screen = harness.module.flow.base_screen()
	var charlie = screen.hotspots.spot_rect(RrkCampsiteScreen.CHARLIE_SPOT)
	var hidden = 0
	for row in range(charlie.position.y, charlie.end.y, 4):
		for column in range(charlie.position.x, charlie.end.x, 4):
			hidden += int(screen.hotspots.spot_at(Vector2(column, row)).begins_with("item_1"))
	runner.assert_true(hidden == 0, "a full camp behind Charlie does not take his clicks")
	screen.show_bubble()
	var above = 0
	for player in screen._players:
		above += int(player != screen.bubble and player.z_index >= screen.bubble.z_index)
	runner.assert_true(above == 0, "the speech bubble is drawn in front of the whole camp")
	_close(harness)
