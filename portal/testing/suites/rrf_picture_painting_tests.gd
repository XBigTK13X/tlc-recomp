extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const State = RrfPicturePaintingScreen.State

const SAVE_DIRECTORY = "user://test_rrf_picture_painting/"
const PACK_PATH = "res://retail/rrf.tlczip"
const PLAYER_NAME = "Amy"
const SCREEN_NAME = "picture_painting"
const ACTIVITY = "picture_painting"
const SEED = 66
const TICK_LIMIT = 900
const CHANGE_TICKS = 3
const ANSWER_TICKS = 30
const CANVAS_CORNER = Vector2i(46, 102)
const CANVAS_MIDDLE = Vector2i(170, 194)
const AWAY = Vector2i(330, 20)

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrfPicturePaintingScreen:
		return module.flow.base_screen() as RrfPicturePaintingScreen

	func state() -> RrfPicturePaintingScreen.State:
		return screen().state

	func board() -> RrfPicturePaintingBoard:
		return screen().board

	func rules() -> RrfPicturePaintingRules:
		return screen().rules

	func canvas() -> RrfPicturePaintingCanvas:
		return screen().canvas

	func table() -> Dictionary:
		return screen().words().table(RrfAssets.TABLE_PICTURE_PAINTING)

	func last_effect() -> String:
		return screen().effects.back() if not screen().effects.is_empty() else ""

	func playing_keys() -> Array:
		return host.sound_pool._voices.filter(func(voice): return voice != null).map(func(voice): return voice.key)

	func arrive() -> void:
		module.replace_screen(SCREEN_NAME)
		step(CHANGE_TICKS)
		wait()

	func wait() -> bool:
		for ii in TICK_LIMIT:
			if state() == State.WAITING:
				return true
			finish_voices()
			step()
		return false

	func until_left() -> void:
		for ii in TICK_LIMIT:
			if module.current_screen != SCREEN_NAME:
				break
			finish_voices()
			step()
		step(CHANGE_TICKS)

	func center(spot: String) -> Vector2i:
		return screen().hotspots.spot_rect(spot).get_center()

	func click_at(point: Vector2i) -> void:
		module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(point)))

	func release_at(point: Vector2i) -> void:
		module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(point), MOUSE_BUTTON_LEFT, false))

	func tap(point: Vector2i) -> void:
		click_at(point)
		release_at(point)

	func click_spot(spot: String) -> void:
		tap(center(spot))

	func move(point: Vector2i, is_held: bool = true) -> void:
		var motion = InputEventMouseMotion.new()
		motion.position = Vector2(point)
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT if is_held else 0
		module.flow.handle_input(motion)

	func key(keycode: Key) -> void:
		module.flow.handle_input(EngineTestSupport.key_press(keycode))

	func pixel(point: Vector2i) -> int:
		return canvas().node.sample(point - CANVAS_CORNER)

	func painted_count() -> int:
		var bytes = canvas().node.current_image().get_data()
		var count = 0
		for offset in range(0, bytes.size(), 2):
			if bytes[offset] != RrfPicturePaintingRules.WHITE:
				count += 1
		return count

	func dot(tool_number: int, point: Vector2i) -> void:
		click_spot("tool_" + str(tool_number))
		tap(point)
		click_spot("rack")

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	for test_name in [
		"_test_layout", "_test_regions", "_test_tools", "_test_putting_back", "_test_color", "_test_brushes",
		"_test_eraser", "_test_stamp", "_test_fill", "_test_arrows", "_test_slots", "_test_rounds",
		"_test_leaving", "_test_travel", "_test_keys", "_test_under_question",
	]:
		var harness = _open(runner)
		call(test_name, runner, harness)
		harness.stop()

func _open(runner: Node) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrf", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrfAssets.NATIVE_SIZE)
	harness.module = RrfModule.new()
	harness.start_module()
	harness.module.random_pick.random.seed = SEED
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	harness.module.session.clear_first_visit(SCREEN_NAME)
	harness.module.session.mark_hour_shown(12)
	harness.arrive()
	return harness

func _test_layout(runner: Node, harness: Harness) -> void:
	var screen = harness.screen()
	var board = harness.board()
	var base = screen.layer_base
	runner.assert_true(screen.stage.palette_key == RrfAssets.PICTURE_PAINTING_PALETTE and screen.stage.background_key == RrfAssets.PICTURE_PAINTING_BACKGROUND, "palette and picture")
	runner.assert_true(board.window_actor.layer == base + 11 and board.rack_actor.layer == base + 12 and board.mark_actor.layer == base + 14, "window, rack, and mark layers")
	runner.assert_true((board.slot_actors + board.color_actors + board.arrow_actors).all(func(actor): return actor.layer == base + 13), "button layer")
	runner.assert_true(board.tool_actors.all(func(actor): return actor.layer == base + 15 and not actor.drawn_cels.is_empty()), "four tools on the rack")
	runner.assert_true(board.window_actor.drawn_cels[0].position == Vector2i(415, 345), "stamp in the window")
	runner.assert_true(board.raised_actors.map(func(actor): return not actor.drawn_cels.is_empty()) == range(8).map(func(color): return color == 5), "color 5 raised")
	runner.assert_true(board.lit_actors.all(func(actor): return actor.drawn_cels.is_empty()) and board.mark_actor.drawn_cels[0].position == Vector2i(75, 16), "slots normal, mark on slot 0")
	runner.assert_true(screen.talk.pierre.part_actors.all(func(actor): return actor.layer >= base + 2), "Pierre's layer")
	runner.assert_true(harness.canvas().node.position == Vector2(CANVAS_CORNER) and harness.canvas().node.canvas_size == Vector2i(249, 185) and harness.canvas().is_empty(), "white canvas")
	runner.assert_true(screen.talk.requested[0] == str(harness.table().turn_to_player) and harness.playing_keys().is_empty(), "no music, the greeting")

func _test_regions(runner: Node, harness: Harness) -> void:
	var screen = harness.screen()
	var expected = {"tool_0": Rect2i(399, 245, 39, 77), "tool_1": Rect2i(444, 236, 52, 101), "tool_2": Rect2i(528, 202, 70, 94), "tool_3": Rect2i(488, 276, 55, 39)}
	for spot in expected:
		runner.assert_true(screen.hotspots.spot_rect(spot) == expected[spot], spot + " rectangle")
		runner.assert_true(screen.cursor_at(expected[spot].get_center()) == 3, spot + " points before the rack and Pierre")
	for spot in ["progress", "color_0", "slot_1", "arrow_0", "arrow_1", "window", "pierre"]:
		runner.assert_true(screen.cursor_at(harness.center(spot)) == 3, spot + " points")
	for spot in ["color_5", "slot_0", "canvas"]:
		runner.assert_true(screen.cursor_at(harness.center(spot)) == 2, spot + " keeps the arrow")
	runner.assert_true(screen.cursor_at(Vector2i(360, 300)) == 2 and screen.cursor_at(Vector2i(320, 450)) == 8, "rack and strip")
	harness.click_spot("slot_0")
	runner.assert_true(screen.cursor_at(harness.center("tool_0")) == 2 and screen.cursor_at(Vector2i(320, 450)) == 2, "arrow everywhere while speaking")

func _test_tools(runner: Node, harness: Harness) -> void:
	var screen = harness.screen()
	var offsets = [Vector2i.ZERO, Vector2i.ZERO, Vector2i(3, 77)]
	for tool_number in 4:
		var point = harness.center("tool_" + str(tool_number))
		harness.tap(point)
		var actor = screen.hand.actor
		var size = actor.sheet.cel_size(0)
		var offset: Vector2i = offsets[tool_number] if tool_number < 3 else size
		runner.assert_true(harness.last_effect() == str(harness.table().tool_take_sounds[tool_number]), "take sound " + str(tool_number))
		runner.assert_true(harness.board().tool_actors[tool_number].drawn_cels.is_empty(), "gone from the rack " + str(tool_number))
		runner.assert_true(actor.layer == screen.layer_base + 30 and screen.module.cursors.is_hidden, "carried above everything " + str(tool_number))
		harness.move(CANVAS_MIDDLE, false)
		runner.assert_true(actor.base_position == CANVAS_MIDDLE - offset, "place at the pointer " + str(tool_number))
		var bytes = actor.sheet.atlas_texture.get_image().get_data()
		var indices: Dictionary = {}
		for ii in range(0, bytes.size(), 2):
			if bytes[ii + 1] != 0:
				indices[bytes[ii]] = true
		runner.assert_true(not indices.has(RrfPicturePaintingRules.TINT_INDEX) and indices.has(189) == (tool_number != 3), "tinted " + str(tool_number))
		harness.click_spot("rack")
		runner.assert_true(screen.hand.actor == null and not screen.module.cursors.is_hidden, "put back " + str(tool_number))
		runner.assert_true(harness.last_effect() == str(harness.table().tool_put_sounds[tool_number]), "put sound " + str(tool_number))

func _test_putting_back(runner: Node, harness: Harness) -> void:
	for spot in ["tool_1", "window", "rack"]:
		harness.click_spot("tool_0")
		harness.click_spot(spot)
		runner.assert_true(harness.rules().held() == RrfPicturePaintingRules.NOTHING and harness.last_effect() == str(harness.table().tool_put_sounds[0]), spot + " only puts back")
	harness.click_spot("tool_0")
	harness.click_spot("tool_1")
	harness.click_spot("tool_1")
	runner.assert_true(harness.rules().held() == RrfPicturePaintingRules.THICK, "the second click takes")
	harness.click_spot("rack")
	harness.click_spot("window")
	runner.assert_true(harness.rules().held() == RrfPicturePaintingRules.STAMP and harness.last_effect() == str(harness.table().stamp_take_sound) and not harness.board().window_actor.drawn_cels.is_empty(), "a stamp is taken and stays in the window")

func _test_color(runner: Node, harness: Harness) -> void:
	harness.click_spot("tool_0")
	var before = harness.screen().hand.actor.sheet.atlas_texture.get_image().get_data()
	harness.click_spot("color_2")
	var after = harness.screen().hand.actor.sheet.atlas_texture.get_image().get_data()
	runner.assert_true(before != after and harness.last_effect() == str(harness.table().color_sounds[2]), "new tint and sound")
	runner.assert_true(not harness.board().raised_actors[2].drawn_cels.is_empty() and harness.board().raised_actors[5].drawn_cels.is_empty(), "raised color moves")
	var count = harness.screen().effects.size()
	harness.click_spot("color_2")
	runner.assert_true(harness.screen().effects.size() == count, "the chosen color is silent")

func _test_brushes(runner: Node, harness: Harness) -> void:
	harness.click_spot("tool_0")
	harness.click_at(CANVAS_MIDDLE)
	var brush_sound = str(harness.table().brush_sounds[0])
	runner.assert_true(harness.painted_count() == _opaque_count(harness.canvas().tip()) and harness.pixel(CANVAS_MIDDLE) == 189, "one thin print at the press")
	runner.assert_true(harness.playing_keys().has(brush_sound), "brush sound")
	var far_point = CANVAS_MIDDLE + Vector2i(80, 40)
	harness.move(far_point)
	var closed = TlcIndexedCanvas.line_points(CANVAS_MIDDLE, far_point).all(func(point): return harness.pixel(point) == 189)
	runner.assert_true(closed, "a closed line")
	harness.release_at(far_point)
	runner.assert_true(not harness.playing_keys().has(brush_sound) and not harness.canvas().is_stroking, "the release ends the sound")
	harness.click_spot("rack")
	harness.click_spot("tool_1")
	var edge = CANVAS_CORNER + Vector2i(0, 90)
	harness.click_at(edge)
	harness.move(edge - Vector2i(40, 0))
	harness.move(edge + Vector2i(30, 60))
	runner.assert_true(harness.pixel(edge) == 189 and harness.pixel(edge + Vector2i(30, 60)) == 189, "clipped and going on outside")
	harness.move(edge + Vector2i(60, 60), false)
	runner.assert_true(not harness.canvas().is_stroking and harness.pixel(edge + Vector2i(60, 60)) == RrfPicturePaintingRules.WHITE, "a lost release ends the stroke")
	harness.release_at(edge)
	var started = Time.get_ticks_usec()
	harness.click_at(CANVAS_CORNER)
	harness.move(CANVAS_CORNER + Vector2i(248, 184))
	harness.release_at(CANVAS_CORNER)
	print("thick brush across the canvas: " + str(Time.get_ticks_usec() - started) + " us")

func _opaque_count(picture: Image) -> int:
	var bytes = picture.get_data()
	var count = 0
	for offset in range(1, bytes.size(), 2):
		if bytes[offset] != 0:
			count += 1
	return count

func _test_eraser(runner: Node, harness: Harness) -> void:
	harness.dot(1, CANVAS_MIDDLE)
	harness.click_spot("tool_3")
	var sounds = harness.table().erase_sounds
	harness.click_at(CANVAS_MIDDLE)
	runner.assert_true(harness.pixel(CANVAS_MIDDLE) == RrfPicturePaintingRules.WHITE and harness.canvas().is_empty(), "the eraser gives white")
	harness.move(CANVAS_MIDDLE + Vector2i(20, 0))
	runner.assert_true(harness.last_effect() == str(sounds[1]), "right")
	harness.move(CANVAS_MIDDLE)
	runner.assert_true(harness.last_effect() == str(sounds[0]) and not harness.playing_keys().has(str(sounds[1])), "left stops right")
	harness.release_at(CANVAS_MIDDLE)
	runner.assert_true(harness.playing_keys().has(str(sounds[0])), "the release does not stop it")
	var started = Time.get_ticks_usec()
	harness.click_at(CANVAS_CORNER)
	harness.move(CANVAS_CORNER + Vector2i(248, 184))
	harness.release_at(CANVAS_CORNER)
	print("eraser across the canvas: " + str(Time.get_ticks_usec() - started) + " us")

func _test_stamp(runner: Node, harness: Harness) -> void:
	harness.click_spot("window")
	var window_cels = harness.board().window_actor.drawn_cels.duplicate()
	var picture = harness.canvas().stamp_picture()
	var corner = CANVAS_CORNER + Vector2i(5, 5) - picture.get_size() / 2
	harness.move(CANVAS_CORNER + Vector2i(5, 5), false)
	runner.assert_true(harness.screen().hand.actor.base_position == corner, "stamp by its middle")
	harness.tap(CANVAS_CORNER + Vector2i(5, 5))
	var expected = TlcIndexedCanvas.new()
	expected.load_blank(Vector2i(249, 185), RrfPicturePaintingRules.WHITE)
	expected.stamp(picture, corner - CANVAS_CORNER)
	runner.assert_true(harness.canvas().node.current_image().get_data() == expected.current_image().get_data() and not harness.canvas().is_empty(), "printed where seen")
	expected.free()
	runner.assert_true(harness.rules().held() == RrfPicturePaintingRules.NOTHING and harness.screen().hand.actor == null and harness.last_effect() == str(harness.table().stamp_put_sound), "the hand is empty")
	runner.assert_true(harness.board().window_actor.drawn_cels == window_cels, "the window is unchanged")

func _test_fill(runner: Node, harness: Harness) -> void:
	harness.click_spot("tool_2")
	harness.tap(CANVAS_MIDDLE)
	runner.assert_true(harness.canvas().is_filling() and harness.painted_count() == 1 and harness.last_effect() == str(harness.table().fill_sound), "the fill starts at one pixel")
	harness.step()
	var first = harness.painted_count()
	runner.assert_true(first > 1 and first <= 13, "two steps in a tick " + str(first))
	harness.click_spot("rack")
	harness.click_spot("color_1")
	harness.dot(1, CANVAS_CORNER + Vector2i(20, 20))
	runner.assert_true(harness.pixel(CANVAS_CORNER + Vector2i(20, 20)) == 185 and harness.canvas().is_filling(), "painting goes on beside a fill")
	harness.click_spot("color_3")
	harness.click_spot("tool_2")
	harness.tap(CANVAS_CORNER + Vector2i(20, 20))
	harness.step_until(func(): return not harness.canvas().is_filling(), TICK_LIMIT)
	runner.assert_true(not harness.canvas().is_filling() and harness.pixel(CANVAS_CORNER + Vector2i(20, 20)) == 187, "a second press replaces the fill and ends")
	runner.assert_true(harness.pixel(CANVAS_CORNER + Vector2i(248, 184)) == RrfPicturePaintingRules.WHITE, "it stays inside its color")

func _test_arrows(runner: Node, harness: Harness) -> void:
	var board = harness.board()
	var sounds = harness.table().arrow_sounds
	harness.click_spot("arrow_0")
	var pressed = board.arrow_actors[0].drawn_cels[0].cel
	runner.assert_true(harness.rules().stamp() == 10 and harness.last_effect() == str(sounds[0]), "back around the end")
	harness.click_spot("arrow_0")
	runner.assert_true(harness.rules().stamp() == 10, "not while pressed")
	harness.step()
	runner.assert_true(board.arrow_actors[0].drawn_cels[0].cel != pressed, "released after a tick")
	harness.click_spot("arrow_1")
	runner.assert_true(harness.rules().stamp() == 0 and harness.last_effect() == str(sounds[1]), "on around the end")
	harness.step()
	harness.click_spot("window")
	harness.click_spot("arrow_1")
	runner.assert_true(harness.rules().stamp() == 0, "nothing with a stamp in the hand")

func _test_slots(runner: Node, harness: Harness) -> void:
	var board = harness.board()
	harness.move(harness.center("slot_2"), false)
	runner.assert_true(board.lit_slot == 2 and not board.lit_actors[2].drawn_cels.is_empty() and board.slot_actors[2].drawn_cels.is_empty(), "lit under the pointer")
	harness.move(harness.center("slot_0"), false)
	runner.assert_true(board.lit_slot == RrfPicturePaintingBoard.NO_SLOT, "the current one is not lit")
	var talk = harness.screen().talk
	talk.requested.clear()
	harness.click_spot("slot_0")
	runner.assert_true(harness.state() == State.SPEAKING and talk.requested.size() == 3 and talk.requested[1] == str(harness.table().slot_names[0]), "the name only")
	runner.assert_true(harness.wait(), "waiting again")
	harness.click_spot("color_2")
	harness.dot(1, CANVAS_MIDDLE)
	var first_picture = harness.canvas().serialize()
	harness.click_spot("tool_0")
	talk.requested.clear()
	harness.click_spot("slot_1")
	runner.assert_true(harness.module.session.painting(0) == first_picture, "the old picture is saved")
	runner.assert_true(harness.canvas().is_empty() and board.mark_actor.drawn_cels[0].position == Vector2i(146, 23), "the new one is shown and marked")
	runner.assert_true(talk.requested.slice(0, 3) == [str(harness.table().slot_sound), str(harness.table().turn_to_player), str(harness.table().slot_names[1])], "slot sound and name")
	runner.assert_true(harness.rules().held() == RrfPicturePaintingRules.THIN and harness.rules().color() == 2 and harness.rules().stamp() == 0, "hand, color, and stamp stay")
	harness.click_spot("slot_0")
	runner.assert_true(harness.canvas().serialize() == first_picture, "back again as before")
	harness.click_spot("rack")
	runner.assert_true(harness.state() == State.WAITING and harness.rules().held() == RrfPicturePaintingRules.NOTHING and not talk.is_speaking(), "a click cuts and acts")

func _test_rounds(runner: Node, harness: Harness) -> void:
	var session = harness.module.session
	harness.dot(1, CANVAS_MIDDLE)
	harness.click_spot("slot_1")
	runner.assert_true(session.rounds(ACTIVITY) == 1, "a first picture counts")
	harness.click_spot("slot_2")
	runner.assert_true(session.rounds(ACTIVITY) == 1, "no paint, no round")
	harness.dot(1, CANVAS_MIDDLE)
	harness.dot(3, CANVAS_MIDDLE)
	harness.click_spot("slot_3")
	runner.assert_true(session.rounds(ACTIVITY) == 1 and session.painting(2).is_empty(), "an erased picture does not count")
	harness.click_spot("slot_0")
	harness.dot(3, CANVAS_MIDDLE)
	harness.click_spot("slot_1")
	harness.click_spot("slot_0")
	runner.assert_true(harness.canvas().is_empty() and not session.painting(0).is_empty(), "an erased saved picture stays erased")

func _test_leaving(runner: Node, harness: Harness) -> void:
	harness.click_spot("slot_2")
	harness.dot(1, CANVAS_MIDDLE)
	var picture = harness.canvas().serialize()
	harness.click_spot("exit")
	harness.until_left()
	var session = harness.module.session
	runner.assert_true(harness.module.current_screen == "studio" and session.painting(2) == picture and session.rounds(ACTIVITY) == 1, "saved, counted, in the studio")
	harness.arrive()
	runner.assert_true(harness.rules().slot() == 2 and harness.canvas().serialize() == picture, "the last slot with its picture")
	harness.key(KEY_ESCAPE)
	harness.until_left()
	runner.assert_true(harness.module.current_screen == "studio" and session.rounds(ACTIVITY) == 1, "Escape leaves and nothing counts twice")

func _test_travel(runner: Node, harness: Harness) -> void:
	harness.click_spot("slot_3")
	harness.dot(1, CANVAS_MIDDLE)
	harness.click_spot("exit")
	harness.until_left()
	harness.module.replace_screen("hub")
	harness.step(CHANGE_TICKS)
	harness.module.travel_to("studio")
	harness.step(CHANGE_TICKS)
	var travel = harness.module.flow.base_screen() as RrfTravelScreen
	runner.assert_true(travel != null and travel.painting != null and travel.painting.serialize() == harness.module.session.painting(3), "slot 3 on the way to the studio")

func _test_keys(runner: Node, harness: Harness) -> void:
	var node = harness.canvas().node
	harness.click_spot("tool_0")
	for keycode in [KEY_ENTER, KEY_LEFT, KEY_RIGHT, KEY_A, KEY_BACKSPACE]:
		harness.key(keycode)
	runner.assert_true(harness.state() == State.WAITING and harness.rules().held() == RrfPicturePaintingRules.THIN and harness.module.current_screen == SCREEN_NAME, "keys do nothing")
	harness.click_spot("exit")
	harness.until_left()
	runner.assert_true(not is_instance_valid(node), "the canvas is gone")

func _test_under_question(runner: Node, harness: Harness) -> void:
	harness.click_spot("tool_0")
	harness.click_at(CANVAS_MIDDLE)
	harness.module.ask_to_leave()
	harness.step()
	var screen = harness.screen()
	runner.assert_true(not screen.hand.actor.visible and not harness.canvas().is_stroking and not screen.module.cursors.is_hidden, "the question hides the hand and ends the stroke")
	harness.key(KEY_N)
	harness.finish_voices()
	harness.step(ANSWER_TICKS)
	runner.assert_true(screen.hand.actor.visible and screen.module.cursors.is_hidden and harness.rules().held() == RrfPicturePaintingRules.THIN, "the hand is back")
