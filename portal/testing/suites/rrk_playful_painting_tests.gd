extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const Arrival = RrkEntranceRules.Arrival
const Screen = preload("res://game/rrk/playful_painting/rrk_playful_painting_screen.gd")

const SAVE_DIRECTORY = "user://test_rrk_playful_painting/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const OTHER_NAME = "Ben"
const CHANGE_TICKS = 3
const PAPER = 10
const LINE = 255
const ARROW_CORNER = Vector2i(30, 400)

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrkPlayfulPaintingScreen:
		return module.flow.base_screen() as RrkPlayfulPaintingScreen

	func press_spot(spot_name: String) -> void:
		var rect = screen().hotspots.spot_rect(spot_name)
		click(Vector2(rect.get_center()))

	func press_color(number: int) -> void:
		press_spot(Screen.COLOR_SPOT_PREFIX + str(number))

	func paint(local: Vector2i) -> void:
		click(Vector2(local + RrkAssets.PAINT_PICTURE_POSITION))

	func finish_intro_clip() -> void:
		host.sound_pool.stop(screen().intro_handle)

	func sample(local: Vector2i) -> int:
		return screen().board.canvas().sample(local)

	func find_paper(skip: Array = []) -> Vector2i:
		var canvas = screen().board.canvas()
		var blocked = screen().board.picture_rect().position
		for row in range(2, canvas.canvas_size.y - 2, 3):
			for column in range(2, canvas.canvas_size.x - 2, 3):
				var point = Vector2i(column, row)
				if canvas.sample(point) == PAPER and not skip.has(point) and screen().hotspots.spot_at(Vector2(point + blocked)) == Screen.PICTURE_SPOT:
					return point
		return Vector2i(-1, -1)

	func line_point() -> Vector2i:
		var canvas = screen().board.canvas()
		for offset in canvas.canvas_size.x:
			var point = Vector2i(offset, offset)
			if canvas.sample(point) == LINE:
				return point
		return Vector2i(-1, -1)

	func second_region() -> Vector2i:
		var canvas = screen().board.canvas()
		var probe = TlcIndexedCanvas.new()
		probe.restore(canvas.serialize())
		var first = find_paper()
		probe.fill(first, RrkAssets.PAINT_COLOR_INDICES[0], LINE)
		var found = Vector2i(-1, -1)
		for row in range(2, canvas.canvas_size.y - 2, 3):
			for column in range(2, canvas.canvas_size.x - 2, 3):
				var point = Vector2i(column, row)
				var clear = screen().hotspots.spot_at(Vector2(point + RrkAssets.PAINT_PICTURE_POSITION)) == Screen.PICTURE_SPOT
				if found.x < 0 and clear and probe.sample(point) == PAPER:
					found = point
		probe.free()
		return found

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_entry(runner)
	_test_intro(runner)
	_test_colors(runner)
	_test_fill(runner)
	_test_arrows_and_eraser(runner)
	_test_persistence(runner)
	_test_print(runner)
	_test_exits(runner)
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
		session.mark_scene_e_intro_played(4)
	_enter(harness)
	return harness

func _enter(harness: Harness) -> void:
	harness.module.open_learn(4, Arrival.GATEWAY, true)
	harness.step(CHANGE_TICKS)

func _leave_and_return(harness: Harness) -> void:
	harness.press_spot(Screen.EXIT_SPOT)
	harness.step(CHANGE_TICKS)
	_enter(harness)

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _effects() -> Array:
	return range(1, 6).map(func(number): return RrkAssets.paint_key(RrkAssets.PAINT_EFFECT_SOUND_BASE + number))

func _intro_sounds() -> Array:
	return RrkAssets.PAINT_INTRO_SOUND_NUMBERS.map(func(number): return RrkAssets.paint_key(number))

func _cels(screen: Screen) -> Array:
	var board = screen.board
	var colors = board.colors.map(func(button): return button.current_cel)
	return [board.left_arrow.current_cel, board.right_arrow.current_cel, colors.count(1), board.eraser.current_cel, board.exit_sign.current_cel]

func _test_entry(runner: Node) -> void:
	for music in [true, false]:
		var harness = _open(runner, true, music)
		var screen = harness.screen()
		var board = screen.board
		var ok = harness.module.stage.background_key == RrkAssets.PAINT_BACKGROUND and harness.module.stage.palette_key == RrkAssets.PAINT_PALETTE
		ok = ok and screen.rules.picture == 0 and screen.rules.color == 0
		ok = ok and board.canvas().position == Vector2(11, 7) and board.canvas().canvas_size == Vector2i(424, 426)
		for ii in board.colors.size():
			var button: RrkAnimationPlayer = board.colors[ii]
			ok = ok and button.current_cel == 0 and button.cel_origin == RrkPlayfulPaintingBoard.color_position(ii + 1)
		ok = ok and board.colors[0].cel_origin == Vector2i(450, 16) and board.colors[17].cel_origin == Vector2i(568, 246)
		ok = ok and board.eraser.cel_origin == Vector2i(490, 315) and board.exit_sign.cel_origin == Vector2i(538, 389)
		ok = ok and board.print_button.cel_origin == Vector2i(445, 389) and board.print_button.visible
		ok = ok and board.left_arrow.cel_origin == Vector2i(11, 385) and board.right_arrow.cel_origin == Vector2i(392, 385)
		board.highlight(board.exit_sign, true)
		ok = ok and board.exit_sign.cel_origin == Vector2i(538, 389)
		var player = harness.host.music_player
		var playing = player != null and player.current_key() == RrkAssets.PAINT_MUSIC and not player.is_idle()
		ok = ok and playing == music and screen.played_clips.is_empty()
		runner.assert_true(ok, "P1 entry layout, music " + str(music))
		_close(harness)

func _test_intro(runner: Node) -> void:
	var harness = _open(runner, false)
	var screen = harness.screen()
	var highlights: Array = []
	for ii in RrkAssets.PAINT_INTRO_SOUND_NUMBERS.size():
		highlights.append(_cels(screen))
		harness.press_color(2)
		harness.press_spot(Screen.RIGHT_SPOT)
		harness.press_spot(Screen.EXIT_SPOT)
		harness.finish_intro_clip()
	var expected = [[0, 0, 0, 0, 0], [1, 1, 0, 0, 0], [0, 0, 18, 0, 0], [0, 0, 0, 1, 0], [0, 0, 0, 0, 1], [0, 0, 0, 0, 0]]
	runner.assert_true(screen.played_clips == _intro_sounds() and highlights == expected, "P2 the six intro lines run with their highlights")
	runner.assert_true(screen.rules.color == 0 and screen.rules.picture == 0 and harness.screen() == screen and _cels(screen) == expected[0], "P2 clicks are ignored during the intro")
	harness.press_color(2)
	runner.assert_true(screen.rules.color == 2 and harness.module.session.scene_e_intro_played(4), "P2 input wakes and the flag is set")
	_leave_and_return(harness)
	var again = harness.screen()
	harness.press_color(3)
	runner.assert_true(again.played_clips.is_empty() and again.intro_step == Screen.NOT_IN_INTRO and again.rules.color == 3, "P2 a second visit plays no line")
	_close(harness)

func _test_colors(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	var point = harness.find_paper()
	harness.paint(point)
	runner.assert_true(harness.sample(point) == PAPER and screen.played_clips.is_empty() and screen.rules.fills.is_empty(), "P3 a picture click with no color does nothing")
	harness.press_color(1)
	harness.press_color(5)
	var colors = screen.board.colors
	var ok = colors[0].current_cel == 0 and colors[4].current_cel == 1 and screen.played_clips.is_empty()
	harness.press_color(5)
	runner.assert_true(ok and colors[4].current_cel == 1, "P3 one color shows selected, silently")
	_close(harness)

func _test_fill(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	var point = harness.find_paper()
	var other = harness.second_region()
	var line = harness.line_point()
	runner.assert_true(point.x >= 0 and other.x >= 0 and line.x >= 0, "P4 the picture has two regions and lines")
	harness.press_color(1)
	harness.paint(point)
	var ok = harness.sample(point) == 215 and harness.sample(other) == PAPER and harness.sample(line) == LINE
	runner.assert_true(ok and screen.played_clips.size() == 1 and _effects().has(screen.played_clips[0]), "P4 a fill colors its region and sounds")
	harness.paint(line)
	runner.assert_true(harness.sample(line) == LINE and screen.rules.fills.size() == 1, "P4 a line click changes nothing")
	harness.press_color(2)
	harness.paint(point)
	runner.assert_true(harness.sample(point) == 216 and screen.rules.fills.size() == 1, "P4 a second color replaces the first")
	harness.press_color(16)
	harness.paint(point)
	runner.assert_true(harness.sample(point) == PAPER, "P4 color 16 restores the paper")
	harness.press_color(18)
	harness.paint(point)
	var dark = harness.sample(point) == 214
	harness.press_color(3)
	harness.paint(point)
	runner.assert_true(dark and harness.sample(point) == 217, "P4 color 18 can be recolored")
	var missing = (_effects() + _intro_sounds()).filter(func(key): return harness.module.host.pack.sound(key) == null)
	runner.assert_true(missing.is_empty(), "P4 every clip is in the pack " + str(missing))
	_close(harness)

func _test_arrows_and_eraser(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	var first = harness.find_paper()
	harness.press_color(1)
	harness.paint(first)
	harness.press_spot(Screen.LEFT_SPOT)
	var ok = screen.rules.picture == 9 and screen.rules.color == 1
	harness.press_spot(Screen.RIGHT_SPOT)
	ok = ok and screen.rules.picture == 0 and harness.sample(first) == 215
	harness.press_spot(Screen.RIGHT_SPOT)
	var second = harness.find_paper()
	ok = ok and screen.rules.picture == 1 and harness.sample(second) == PAPER
	runner.assert_true(ok, "P5 arrows step and wrap, fills stay per picture")
	var count = screen.played_clips.size()
	harness.click(Vector2(ARROW_CORNER))
	runner.assert_true(screen.rules.picture == 0 and screen.played_clips.size() == count, "P5 the arrow takes the corner click")
	harness.press_spot(Screen.RIGHT_SPOT)
	harness.paint(second)
	count = screen.played_clips.size()
	harness.press_spot(Screen.ERASER_SPOT)
	var erased = harness.sample(second) == PAPER and screen.rules.fills_of(1).is_empty() and screen.played_clips.size() == count
	harness.press_spot(Screen.LEFT_SPOT)
	runner.assert_true(erased and harness.sample(first) == 215 and screen.rules.fills_of(0).size() == 1, "P6 the eraser restores this picture only, silently")
	_close(harness)

func _test_persistence(runner: Node) -> void:
	var harness = _open(runner)
	var first = harness.find_paper()
	harness.press_color(1)
	harness.paint(first)
	harness.press_spot(Screen.RIGHT_SPOT)
	var second = harness.find_paper()
	harness.press_color(2)
	harness.paint(second)
	_leave_and_return(harness)
	var screen = harness.screen()
	var ok = screen.rules.picture == 0 and screen.rules.color == 0 and harness.sample(first) == 215
	harness.press_spot(Screen.RIGHT_SPOT)
	runner.assert_true(ok and harness.sample(second) == 216, "P7 a new visit shows the same colors")
	var loaded = RrkSession.load_from(SAVE_DIRECTORY)
	loaded.set_active_profile(PLAYER_NAME)
	var record = loaded.record()
	RrkProgress.reset_for_replay(record)
	runner.assert_true(loaded.painting() == screen.rules.saved() and loaded.painting().size() == 2, "P7 the painting is on disk and survives replay")
	var session = harness.module.session
	harness.press_spot(Screen.EXIT_SPOT)
	harness.step(CHANGE_TICKS)
	session.create_profile(OTHER_NAME)
	session.set_active_profile(OTHER_NAME)
	session.mark_scene_e_intro_played(4)
	_enter(harness)
	runner.assert_true(harness.screen().rules.fills.is_empty() and harness.sample(first) == PAPER, "P7 another player sees none")
	harness.press_spot(Screen.EXIT_SPOT)
	harness.step(CHANGE_TICKS)
	session.active_profile = ""
	_enter(harness)
	harness.finish_intro_clip()
	harness.screen().rules.fills.append([0, first.x, first.y, 215])
	harness.press(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(session.painting().is_empty(), "P7 no profile keeps nothing")
	_close(harness)

func _test_print(runner: Node) -> void:
	var off = _open(runner, true, true, false)
	runner.assert_true(not off.screen().board.print_button.visible and not off.screen().hotspots.has_spot(Screen.PRINT_SPOT), "P8 printing off hides the button")
	_close(off)
	var harness = _open(runner)
	var screen = harness.screen()
	var point = harness.find_paper()
	harness.press_color(1)
	harness.paint(point)
	var titles: Array = []
	for key in RrkAssets.PAINT_PICTURE_KEYS:
		var picture_name = harness.module.words().ui_string(key)
		titles.append(picture_name != "" and harness.module.words().ui_string(RrkAssets.UI_PAINT_PRINT_TITLE).count("%s") == 1)
	runner.assert_true(titles.count(true) == 10, "P8 every picture has a name for the title")
	harness.press_spot(Screen.PRINT_SPOT)
	var job = screen.print_job
	var ok = job.is_open() and job.page.get_size() == RrkPrintPage.page_size(RrkAssets.PAINT_PRINT_RECT)
	var palette = harness.module.host.pack.palette_bytes(RrkAssets.PAINT_PALETTE)
	var expected = Color8(palette[215 * 3], palette[215 * 3 + 1], palette[215 * 3 + 2])
	var printed = job.page.get_pixelv(point + Vector2i(0, RrkAssets.PRINT_MARGIN))
	runner.assert_true(ok and printed.is_equal_approx(expected), "P8 the preview is the colored picture")
	var directory = TlcPageExport.directory_for(harness.module.host.save_directory, RrkAssets.PRINT_DIRECTORY, PLAYER_NAME)
	var file = directory.path_join("painting.png")
	harness.click(Vector2(RrkAssets.PRINT_PREVIEW_CANCEL_RECT.get_center()))
	runner.assert_true(not job.is_open() and not FileAccess.file_exists(file), "P8 cancel writes nothing")
	harness.press_spot(Screen.PRINT_SPOT)
	harness.click(Vector2(RrkAssets.PRINT_PREVIEW_SAVE_RECT.get_center()))
	runner.assert_true(job.saved and FileAccess.file_exists(file), "P8 save writes painting.png")
	screen.handle_back()
	runner.assert_true(not job.is_open() and harness.screen() == screen, "P9 back closes the preview only")
	_close(harness)

func _test_exits(runner: Node) -> void:
	for way in ["exit", "escape", "back", "intro"]:
		var harness = _open(runner, way != "intro")
		var screen = harness.screen()
		var pool = screen.pool
		if way == "exit":
			harness.press_color(1)
			harness.paint(harness.find_paper())
		var effect = screen.effect_handle
		if way == "escape" or way == "intro":
			harness.press(KEY_ESCAPE)
		elif way == "back":
			harness.module.handle_back()
		else:
			harness.press_spot(Screen.EXIT_SPOT)
		harness.step(CHANGE_TICKS)
		var route = harness.module.current_route
		var ok = route.name == "entrance" and route.arrival == Arrival.LEARN
		ok = ok and (harness.host.music_player.current_key() != RrkAssets.PAINT_MUSIC or harness.host.music_player.is_idle())
		ok = ok and not pool.is_active(effect)
		runner.assert_true(ok, "P9 " + way + " returns to the entrance and P10 stops the sounds")
		_close(harness)
	var harness = _open(runner)
	var screen = harness.screen()
	var key = InputEventKey.new()
	key.keycode = KEY_P
	key.ctrl_pressed = true
	key.pressed = true
	runner.assert_true(not screen.on_key_event(key) and not screen.allows_pop, "P10 no parent pad here")
	_close(harness)

func _test_exit_routes(runner: Node) -> void:
	for route in preload("res://testing/suites/rrk_exit_route_playful_painting.gd").ROUTES:
		var harness = _open(runner)
		var routes = preload("res://testing/suites/rrk_exit_routes.gd").new()
		var portal_host = Node.new()
		portal_host.set_script(preload("res://testing/suites/rrk_exit_route_host.gd"))
		portal_host.module = harness.module
		portal_host.game_host = harness.host
		runner.assert_true(routes.leave(portal_host, route), "exit route " + route + " leaves the game")
		portal_host.free()
		_close(harness)
