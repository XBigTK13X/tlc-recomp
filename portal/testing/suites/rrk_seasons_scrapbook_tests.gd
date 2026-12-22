extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const Arrival = RrkEntranceRules.Arrival
const Screen = preload("res://game/rrk/seasons_scrapbook/rrk_seasons_scrapbook_screen.gd")
const Season = RrkSeasonsScrapbookRules.Season

const SAVE_DIRECTORY = "user://test_rrk_seasons_scrapbook/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const CANVAS_POINT = Vector2i(200, 150)
const TOUCH_POINT = Vector2i(300, 120)
const COLUMN_POINT = Vector2i(560, 40)

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrkSeasonsScrapbookScreen:
		return module.flow.base_screen() as RrkSeasonsScrapbookScreen

	func press_spot(spot_name: String) -> void:
		var rect = screen().hotspots.spot_rect(spot_name)
		click(Vector2(rect.get_center()))

	func finish_intro_clip() -> void:
		host.sound_pool.stop(screen().intro_handle)

	func opaque_point(item: RrkAnimationPlayer) -> Vector2i:
		var region = item.cel_regions[item.current_cel]
		@warning_ignore("integer_division")
		var middle = region.size / 2
		for distance in maxi(region.size.x, region.size.y):
			for offset in [Vector2i(distance, 0), Vector2i(-distance, 0), Vector2i(0, distance), Vector2i(0, -distance)]:
				var point = item.cel_origin + middle + offset
				if screen().board.item_at(point) == item:
					return point
		return Vector2i.ZERO

	func carry(item: RrkAnimationPlayer, target: Vector2i) -> Vector2i:
		var point = opaque_point(item)
		var grab = point - item.placed_position()
		click(Vector2(point))
		click(Vector2(target + grab))
		return target

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_entry(runner)
	_test_intro(runner)
	_test_seasons(runner)
	_test_months(runner)
	_test_placing(runner)
	_test_switch_clears(runner)
	_test_idle(runner)
	_test_print(runner)
	_test_exits(runner)
	_test_touch(runner)
	_test_exit_routes(runner)

func _open(runner: Node, intro_played: bool = true, music: bool = true, printing: bool = true) -> Harness:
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
	session.set_printing_enabled(printing)
	if intro_played:
		session.mark_scene_e_intro_played(3)
	_enter(harness)
	return harness

func _enter(harness: Harness) -> void:
	harness.module.open_learn(3, Arrival.GATEWAY, true)
	harness.step(CHANGE_TICKS)

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _sound(number: int) -> String:
	return RrkAssets.key(RrkAssets.SCRAPBOOK_LIBRARY, number)

func _tray_matches(screen: Screen, season: Season) -> bool:
	var cels = screen.rules.cels(season)
	for ii in screen.board.tray.size():
		var item: RrkAnimationPlayer = screen.board.tray[ii]
		if item.visible != (ii < cels.size()):
			return false
		if item.visible and (item.current_cel != cels[ii] or item.placed_position() != screen.rules.tray_position(season, ii)):
			return false
	return true

func _test_entry(runner: Node) -> void:
	for music in [true, false]:
		var harness = _open(runner, true, music)
		var screen = harness.screen()
		var board = screen.board
		var ok = harness.module.stage.background_key == RrkAssets.SCRAPBOOK_BACKGROUNDS[Season.SUMMER]
		ok = ok and harness.module.stage.palette_key == RrkAssets.SCRAPBOOK_BACKGROUNDS[Season.SUMMER]
		ok = ok and board.sun.playing and board.water.playing and board.animations[Season.SUMMER].visible
		ok = ok and board.reader.placed_position() == Vector2i(32, 95) and board.reader.current_cel == 2
		ok = ok and _tray_matches(screen, Season.SUMMER) and not board.leaves.visible and not board.squirrel.visible
		var player = harness.host.music_player
		var playing = player != null and player.current_key() == RrkAssets.SCRAPBOOK_MUSIC and not player.is_idle()
		ok = ok and playing == music
		runner.assert_true(ok, "E1 summer opens with its picture and tray, music " + str(music))
		_close(harness)

func _test_intro(runner: Node) -> void:
	var harness = _open(runner, false)
	var screen = harness.screen()
	var sequences: Array = []
	var dead = true
	for ii in RrkAssets.SCRAPBOOK_INTRO_SOUNDS.size():
		sequences.append(screen.highlights.sequence_name)
		harness.press_spot("winter")
		dead = dead and screen.rules.season == Season.SUMMER
		harness.finish_intro_clip()
	runner.assert_true(screen.played_clips == RrkAssets.SCRAPBOOK_INTRO_SOUNDS and sequences == RrkAssets.SCRAPBOOK_INTRO_SEQUENCES, "E2 the four intro lines run with their highlights")
	harness.press_spot("winter")
	runner.assert_true(dead and screen.rules.season == Season.WINTER and not screen.highlights.visible, "E2 season regions wake after the intro")
	runner.assert_true(harness.module.session.scene_e_intro_played(3), "E2 the intro flag is set")
	screen.on_hotspot(Screen.EXIT_SPOT)
	harness.step(CHANGE_TICKS)
	_enter(harness)
	var again = harness.screen()
	var replayed = again.played_clips == [RrkAssets.SCRAPBOOK_SEASON_SOUNDS[Season.SUMMER]] and again.intro_step == Screen.NOT_IN_INTRO
	harness.press_spot("spring")
	runner.assert_true(replayed and again.rules.season == Season.SPRING, "E2 a second visit only names summer")
	_close(harness)

func _test_seasons(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	var board = screen.board
	var reader_cels = [2, 3, 0, 1]
	for spot_name in ["winter", "spring", "autumn", "summer"]:
		var season = Screen.SEASON_SPOTS.find(spot_name)
		var previous = screen.season_handle
		harness.press_spot(spot_name)
		var ok = harness.module.stage.background_key == RrkAssets.SCRAPBOOK_BACKGROUNDS[season]
		ok = ok and board.sun.visible == (season == Season.SUMMER) and board.water.visible == (season != Season.WINTER)
		for ii in board.animations.size():
			ok = ok and board.animations[ii].visible == (ii == season)
		ok = ok and _tray_matches(screen, season) and board.reader.current_cel == reader_cels[season]
		ok = ok and screen.played_clips.back() == RrkAssets.SCRAPBOOK_SEASON_SOUNDS[season]
		ok = ok and not screen.pool.is_active(previous) and screen.pool.is_active(screen.season_handle)
		runner.assert_true(ok, "E3 " + spot_name + " changes the picture, tray, and line")
	var count = screen.played_clips.size()
	harness.press_spot("summer")
	runner.assert_true(screen.played_clips.size() == count, "E3 the current season does nothing")
	_close(harness)

func _test_months(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	screen.played_clips.clear()
	for ii in 4:
		harness.press_spot(Screen.READER_SPOT)
	runner.assert_true(screen.played_clips == [_sound(100014), _sound(100015), _sound(100016), _sound(100014)], "E4 summer month lines wrap")
	harness.press_spot("autumn")
	harness.press_spot("summer")
	screen.played_clips.clear()
	harness.press_spot(Screen.READER_SPOT)
	runner.assert_true(screen.played_clips == [_sound(100014)], "E4 a season switch restarts the months")
	var missing: Array = []
	var numbers = range(100011, 100023)
	for cel in 39:
		numbers.append(RrkAssets.SCRAPBOOK_DROP_SOUND_BASE + RrkSeasonsScrapbookRules.drop_sound_number(cel))
	for number in numbers:
		if harness.module.host.pack.sound(_sound(number)) == null:
			missing.append(number)
	runner.assert_true(missing.is_empty(), "E4 every month and drop clip is in the pack " + str(missing))
	_close(harness)

func _test_placing(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	var board = screen.board
	var item: RrkAnimationPlayer = board.tray[0]
	var home = item.placed_position()
	harness.carry(item, CANVAS_POINT)
	var ok = board.held == null and board.placed.size() == 1 and item.placed_position() == home
	ok = ok and board.placed[0].placed_position() == CANVAS_POINT and board.placed[0].current_cel == 20
	runner.assert_true(ok and screen.played_clips.back() == _sound(100055), "E5 a tray item leaves a copy where it is put down")
	harness.click(Vector2(harness.opaque_point(board.tray[1])))
	harness.press_spot("winter")
	runner.assert_true(screen.rules.season == Season.SUMMER and board.held == null, "E5 the click that drops does nothing else")
	var count = board.placed.size()
	var drops = screen.played_clips.size()
	harness.carry(board.tray[2], COLUMN_POINT)
	runner.assert_true(board.placed.size() == count and screen.played_clips.size() == drops + 1, "E6 a drop past the canvas is removed but sounds")
	var wide: RrkAnimationPlayer = board.tray[0]
	var size = wide.cel_regions[wide.current_cel].size
	harness.carry(wide, Vector2i(490, 300))
	runner.assert_true(board.placed.back().placed_position() == Vector2i(496, 310) - size, "E6 an overhang is pulled back")
	while not board.placed.is_empty():
		harness.carry(board.placed.back(), COLUMN_POINT)
	harness.carry(board.tray[0], CANVAS_POINT)
	harness.carry(board.tray[0], CANVAS_POINT)
	var lower: RrkAnimationPlayer = board.placed[0]
	var upper: RrkAnimationPlayer = board.placed[1]
	var topmost = board.item_at(harness.opaque_point(upper)) == upper
	harness.carry(upper, Vector2i(20, 20))
	harness.carry(lower, Vector2i(30, 30))
	runner.assert_true(topmost and lower.placed_position() == Vector2i(30, 30) and lower.get_index() > upper.get_index(), "E7 the newest handled item is on top")
	harness.carry(lower, COLUMN_POINT)
	runner.assert_true(board.placed == [upper], "E7 a placed item can be removed")
	_close(harness)

func _test_switch_clears(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	harness.carry(screen.board.tray[0], CANVAS_POINT)
	var players = screen.players.size()
	harness.press_spot("winter")
	var hidden = screen.board.placed.is_empty()
	harness.press_spot("summer")
	runner.assert_true(hidden and screen.board.placed.is_empty() and screen.players.size() == players - 1, "E8 switching season empties the picture for good")
	_close(harness)

func _test_idle(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	var board = screen.board
	for spot_name in ["summer", "spring", "autumn", "winter"]:
		harness.press_spot(spot_name)
		var shown: Array = []
		for ii in 2:
			board.leaves.visible = false
			board.squirrel.visible = false
			screen.idle_elapsed = 0
			screen.advance_animation(RrkAssets.SCRAPBOOK_IDLE_MILLISECONDS)
			shown.append([board.leaves.visible, board.squirrel.visible])
		var expected = [spot_name == "autumn", spot_name == "winter"]
		runner.assert_true(shown == [expected, expected], "E9 idle in " + spot_name)
	_close(harness)

func _test_print(runner: Node) -> void:
	var off = _open(runner, true, true, false)
	runner.assert_true(not off.screen().print_sprite.visible and not off.screen().hotspots.has_spot(Screen.PRINT_SPOT), "E10 printing off hides the button")
	_close(off)
	var harness = _open(runner)
	var screen = harness.screen()
	harness.carry(screen.board.tray[0], CANVAS_POINT)
	harness.press_spot(Screen.PRINT_SPOT)
	var job = screen.print_job
	runner.assert_true(job.is_open() and job.page.get_size() == RrkPrintPage.page_size(RrkAssets.SCRAPBOOK_PRINT_RECT), "E10 print opens a preview of the canvas")
	harness.click(Vector2(RrkAssets.PRINT_PREVIEW_CANCEL_RECT.get_center()))
	var directory = TlcPageExport.directory_for(harness.module.host.save_directory, RrkAssets.PRINT_DIRECTORY, PLAYER_NAME)
	var file = directory.path_join("scrapbook.png")
	runner.assert_true(not job.is_open() and not FileAccess.file_exists(file), "E10 cancel writes nothing")
	harness.press_spot(Screen.PRINT_SPOT)
	harness.click(Vector2(RrkAssets.PRINT_PREVIEW_SAVE_RECT.get_center()))
	runner.assert_true(job.saved and FileAccess.file_exists(file), "E10 save writes the scrapbook page")
	screen.handle_back()
	runner.assert_true(not job.is_open() and harness.screen() == screen, "E10 back closes the preview only")
	_close(harness)

func _test_exits(runner: Node) -> void:
	for way in ["exit", "escape", "back", "intro"]:
		var harness = _open(runner, way != "intro")
		var screen = harness.screen()
		if way == "escape":
			harness.press(KEY_ESCAPE)
		elif way == "back":
			harness.module.handle_back()
		else:
			harness.press_spot(Screen.EXIT_SPOT)
		var clips = screen.played_clips.size()
		harness.step(CHANGE_TICKS)
		var route = harness.module.current_route
		var ok = route.name == "entrance" and route.arrival == Arrival.LEARN and clips == 1
		runner.assert_true(ok, "E11 " + way + " returns to the entrance")
		_close(harness)
	var carrying = _open(runner)
	var screen = carrying.screen()
	var item: RrkAnimationPlayer = screen.board.tray[0]
	var home = item.placed_position()
	carrying.click(Vector2(carrying.opaque_point(item)))
	carrying.press(KEY_ESCAPE)
	carrying.step(CHANGE_TICKS)
	var returned = carrying.screen() == screen and screen.board.held == null and item.placed_position() == home
	runner.assert_true(returned and screen.board.placed.is_empty(), "E11 escape while carrying only returns the item")
	var key = InputEventKey.new()
	key.keycode = KEY_P
	key.ctrl_pressed = true
	key.pressed = true
	runner.assert_true(not screen.on_key_event(key) and not screen.allows_pop, "E12 no parent pad here")
	_close(carrying)

func _touch(screen: Screen, point: Vector2i, pressed: bool) -> void:
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.device = InputEvent.DEVICE_ID_EMULATION
	event.position = Vector2(point)
	event.pressed = pressed
	if not screen.on_pointer(event):
		screen.hotspots.handle_input(event)

func _test_touch(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	var start = harness.opaque_point(screen.board.tray[0])
	_touch(screen, start, true)
	_touch(screen, start, false)
	var carried = screen.board.held != null
	_touch(screen, TOUCH_POINT, true)
	_touch(screen, TOUCH_POINT, false)
	runner.assert_true(carried and screen.board.held == null and screen.board.placed.size() == 1, "E12 tap, tap places an item")
	start = harness.opaque_point(screen.board.tray[1])
	_touch(screen, start, true)
	_touch(screen, CANVAS_POINT, false)
	runner.assert_true(screen.board.held == null and screen.board.placed.size() == 2, "E12 drag and release places an item")
	_close(harness)

func _test_exit_routes(runner: Node) -> void:
	for route in preload("res://testing/suites/rrk_exit_route_seasons_scrapbook.gd").ROUTES:
		var harness = _open(runner)
		var routes = preload("res://testing/suites/rrk_exit_routes.gd").new()
		var portal_host = Node.new()
		portal_host.set_script(preload("res://testing/suites/rrk_exit_route_host.gd"))
		portal_host.module = harness.module
		portal_host.game_host = harness.host
		runner.assert_true(routes.leave(portal_host, route), "exit route " + route + " leaves the game")
		portal_host.free()
		_close(harness)
