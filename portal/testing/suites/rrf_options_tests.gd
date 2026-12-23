extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrf_options/"
const PACK_PATH = "res://retail/rrf.tlczip"
const PLAYER_NAME = "Amy"
const SEED = 7
const PRESS_TICKS = 2
const OUTSIDE_POINT = Vector2(8, 8)
const PAPER_POINT = Vector2(150, 70)
const MENU_RECTS = {
	"picture": Rect2i(178, 135, 80, 95), "books": Rect2i(382, 135, 80, 95), "return": Rect2i(280, 135, 80, 95),
	"slides": Rect2i(178, 248, 80, 95), "quit": Rect2i(382, 248, 80, 95), "sign_in": Rect2i(280, 248, 80, 95),
}
const BOOKS_RECTS = {
	"book_0": Rect2i(151, 311, 72, 86), "book_1": Rect2i(227, 311, 72, 86),
	"book_2": Rect2i(303, 311, 72, 86), "close": Rect2i(387, 311, 72, 86),
}
const BOOK_RECTS = {
	"previous": Rect2i(181, 311, 72, 86), "next": Rect2i(257, 311, 72, 86), "close": Rect2i(387, 311, 72, 86),
}
const PICTURE_RECTS = {"back": Rect2i(538, 405, 72, 47)}
const BOOK_PAGES = [4, 2, 5]
const SLIDE_COUNT = 13
const SLIDE_TICKS = 50
const RETURN_TICKS = 60

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule

	func _module() -> TlcShellModule:
		return module

	func top() -> TlcScreen:
		return module.flow.top_screen()

	func base() -> TlcScreen:
		return module.flow.base_screen()

	func board() -> RrfOptionsBoard:
		return top() as RrfOptionsBoard

	func table() -> Dictionary:
		return module.words().table(RrfAssets.TABLE_OPTIONS)

	func visit(screen_name: String) -> void:
		module.replace_screen(screen_name)
		step()

	func ctrl_p() -> void:
		var chord = EngineTestSupport.key_press(KEY_P)
		chord.ctrl_pressed = true
		module.flow.handle_input(chord)
		step()

	func open_board(screen_name: String = "hub") -> void:
		if module.current_screen != screen_name:
			visit(screen_name)
		if screen_name == "hub":
			press(KEY_SPACE)
		module.show_screen("options")
		step()

	func point_at(spot: String) -> Vector2:
		return Vector2(top().hotspots.spot_rect(spot).get_center())

	func choose(spot: String) -> void:
		click(point_at(spot))
		step(PRESS_TICKS)

	func playing_keys() -> Array:
		var pool = host.sound_pool
		return pool.playing_handles().map(func(handle): return pool._voices[pool._voice_of(handle)].key)

	func rects() -> Dictionary:
		var found = {}
		for spot in board().pages.buttons.names():
			found[spot] = board().hotspots.spot_rect(spot)
		return found

	func page() -> int:
		return board().pages.page

func run(runner: Node) -> void:
	_test_rules(runner)
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	for test_name in [
		"_test_layout", "_test_opening", "_test_choices", "_test_books", "_test_slides", "_test_outside",
		"_test_chord", "_test_return", "_test_sign_in_and_quit", "_test_back", "_test_corner_and_press",
		"_test_screen_below",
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
	harness.module.session.clear_first_visit("hub")
	return harness

func _test_rules(runner: Node) -> void:
	runner.assert_true(RrfOptionsRules.turn_page(0, -1, 4) == 0 and RrfOptionsRules.turn_page(3, 1, 4) == 3 and RrfOptionsRules.turn_page(1, 1, 4) == 2, "pages stop at both ends")
	runner.assert_true(not RrfOptionsRules.shows_previous(0) and not RrfOptionsRules.shows_next(1, 2) and RrfOptionsRules.shows_next(0, 2), "end buttons are hidden")
	runner.assert_true(RrfOptionsRules.back_target(RrfOptionsRules.Page.MENU) == RrfOptionsRules.CLOSE and RrfOptionsRules.back_target(RrfOptionsRules.Page.BOOK) == RrfOptionsRules.Page.BOOKS and RrfOptionsRules.back_target(RrfOptionsRules.Page.SLIDES) == RrfOptionsRules.Page.MENU, "back goes one page up")
	runner.assert_true(RrfOptionsRules.next_slide(0, 13) == 1 and RrfOptionsRules.next_slide(12, 13) == -1, "slides end")
	var result = RrfOptionsRules.Result
	runner.assert_true(RrfOptionsRules.route_for(result.STAY, "store") == "" and RrfOptionsRules.route_for(result.RETURN, "hub") == "" and RrfOptionsRules.route_for(result.RETURN, "store") == "hub" and RrfOptionsRules.route_for(result.SIGN_IN, "hub") == "sign_in" and RrfOptionsRules.route_for(result.QUIT, "hub") == "leave", "results route")

func _test_layout(runner: Node, harness: Harness) -> void:
	harness.open_board()
	runner.assert_true(harness.rects() == MENU_RECTS, "menu buttons")
	var sheet = harness.board().board.sheet
	var image = sheet.atlas_texture.get_image().get_region(sheet.cel_regions[0])
	runner.assert_true(image.get_pixel(0, 0).a != image.get_pixel(1, 0).a, "the board keeps its alpha")
	harness.choose("books")
	runner.assert_true(harness.rects() == BOOKS_RECTS, "books buttons")
	harness.choose("book_0")
	harness.choose("next")
	runner.assert_true(harness.rects() == BOOK_RECTS, "book page buttons")
	harness.choose("close")
	harness.choose("close")
	harness.choose("picture")
	runner.assert_true(harness.rects() == PICTURE_RECTS and harness.board().pages.picture != null, "picture page button")

func _test_opening(runner: Node, harness: Harness) -> void:
	harness.visit("sign_in")
	harness.ctrl_p()
	runner.assert_true(harness.board() == null, "sign-in ignores Ctrl+P")
	harness.visit("workshop")
	harness.ctrl_p()
	runner.assert_true(harness.board() == null, "a screen that does not accept options ignores Ctrl+P")
	harness.visit("hub")
	harness.press(KEY_SPACE)
	harness.ctrl_p()
	harness.step(PRESS_TICKS + 1)
	runner.assert_true(harness.board() != null and harness.playing_keys() == [str(harness.table().click_sound)], "the hub opens the board with only the click")

func _test_choices(runner: Node, harness: Harness) -> void:
	harness.open_board()
	var table = harness.table()
	harness.choose("picture")
	runner.assert_true(harness.page() == RrfOptionsRules.Page.PICTURE and harness.playing_keys().has(str(table.picture.sound)), "picture page speaks")
	harness.choose("back")
	harness.choose("books")
	runner.assert_true(harness.page() == RrfOptionsRules.Page.BOOKS and harness.playing_keys().has(str(table.books.sound)), "books speak")
	harness.choose("book_1")
	harness.finish_voices()
	harness.choose("close")
	runner.assert_true(harness.page() == RrfOptionsRules.Page.BOOKS and not harness.playing_keys().has(str(table.books.sound)), "a closed book returns without the voice")
	harness.choose("close")
	harness.choose("slides")
	runner.assert_true(harness.page() == RrfOptionsRules.Page.SLIDES and harness.playing_keys().has(str(table.slides.sound)), "slides speak")

func _test_books(runner: Node, harness: Harness) -> void:
	harness.open_board()
	harness.choose("books")
	for ii in BOOK_PAGES.size():
		harness.choose("book_" + str(ii))
		var buttons = harness.board().pages.buttons
		runner.assert_true(harness.board().pages.book_page_count() == BOOK_PAGES[ii] and not buttons.has("previous"), "book " + str(ii) + " opens at its first page")
		for jj in BOOK_PAGES[ii] - 1:
			harness.choose("next")
		runner.assert_true(harness.board().pages.page_index == BOOK_PAGES[ii] - 1 and not harness.board().pages.buttons.has("next"), "book " + str(ii) + " stops at its last page")
		harness.choose("previous")
		runner.assert_true(harness.board().pages.page_index == BOOK_PAGES[ii] - 2, "previous turns back")
		harness.choose("close")

func _test_slides(runner: Node, harness: Harness) -> void:
	harness.open_board()
	harness.choose("slides")
	var handle = harness.board().voice_handle
	harness.step(SLIDE_TICKS - 1)
	runner.assert_true(harness.board().pages.slide_index == 0, "a slide holds")
	harness.step()
	runner.assert_true(harness.board().pages.slide_index == 1, "a slide changes after 50 ticks")
	harness.step(SLIDE_TICKS * (SLIDE_COUNT - 2))
	runner.assert_true(harness.board().pages.slide_index == SLIDE_COUNT - 1 and harness.host.sound_pool.is_active(handle), "13 slides with the voice still looping")
	harness.step(SLIDE_TICKS)
	runner.assert_true(harness.page() == RrfOptionsRules.Page.MENU and not harness.host.sound_pool.is_active(handle), "the menu returns and the voice stops")

func _test_outside(runner: Node, harness: Harness) -> void:
	for path in [[], ["books"], ["books", "book_0"], ["slides"]]:
		for point_name in ["outside", "corner"]:
			harness.open_board()
			for spot in path:
				harness.choose(spot)
			harness.click(PAPER_POINT)
			harness.step()
			runner.assert_true(harness.board() != null, "the paper does nothing on " + str(path))
			harness.click(OUTSIDE_POINT if point_name == "outside" else harness.point_at("corner"))
			harness.step()
			runner.assert_true(harness.board() == null and harness.base().state == RrfHubScreen.State.WAITING, point_name + " closes " + str(path))
	harness.open_board()
	harness.choose("picture")
	harness.click(OUTSIDE_POINT)
	harness.step()
	runner.assert_true(harness.page() == RrfOptionsRules.Page.PICTURE, "outside does nothing on the picture page")

func _test_chord(runner: Node, harness: Harness) -> void:
	for path in [[], ["picture"], ["books"], ["books", "book_0"], ["slides"]]:
		harness.open_board()
		for spot in path:
			harness.choose(spot)
		harness.ctrl_p()
		runner.assert_true(harness.board() == null, "Ctrl+P closes " + str(path))

func _test_return(runner: Node, harness: Harness) -> void:
	harness.finishes_sounds = false
	harness.open_board("progress_clock")
	harness.choose("return")
	harness.step(RETURN_TICKS - 1)
	runner.assert_true(harness.board() != null, "return waits for its voice")
	harness.step(2)
	runner.assert_true(harness.module.current_screen == "hub", "60 ticks at most, then the hub")
	harness.open_board("progress_clock")
	harness.choose("return")
	harness.press(KEY_A)
	harness.step()
	runner.assert_true(harness.module.current_screen == "hub", "a key ends the wait")
	harness.open_board()
	var hub = harness.base()
	harness.choose("return")
	harness.finish_voices()
	harness.step()
	runner.assert_true(harness.board() == null and harness.base() == hub, "return on the hub stays")
	harness.module.replace_screen("store")
	harness.step()
	harness.open_board("store")
	harness.choose("return")
	harness.finish_voices()
	harness.step(2)
	runner.assert_true(harness.module.current_screen == "travel" and harness.module.trip.destination == "hub", "return from a place plays the trip home")

func _test_sign_in_and_quit(runner: Node, harness: Harness) -> void:
	harness.open_board()
	harness.choose("sign_in")
	harness.step()
	runner.assert_true(harness.module.current_screen == "sign_in" and harness.module.flow.overlays().is_empty(), "sign-in asks nothing")
	harness.open_board()
	harness.choose("quit")
	harness.step()
	runner.assert_true(harness.top() is RrfQuestionBox, "quit asks")
	harness.press(KEY_N)
	harness.finish_voices()
	harness.step(3)
	runner.assert_true(harness.board() != null and harness.page() == RrfOptionsRules.Page.MENU and harness.board().state == RrfOptionsBoard.State.OPEN, "no keeps the menu")
	harness.choose("quit")
	harness.step()
	harness.press(KEY_Y)
	harness.finish_voices()
	harness.step(3)
	runner.assert_true(harness.exit_count == 1, "yes leaves")

func _test_back(runner: Node, harness: Harness) -> void:
	harness.open_board()
	harness.choose("books")
	harness.choose("book_0")
	for target in [RrfOptionsRules.Page.BOOKS, RrfOptionsRules.Page.MENU]:
		harness.module.handle_back()
		harness.step(PRESS_TICKS)
		runner.assert_true(harness.page() == target, "back steps up a page")
	harness.choose("picture")
	harness.press(KEY_ESCAPE)
	harness.step(PRESS_TICKS)
	runner.assert_true(harness.page() == RrfOptionsRules.Page.MENU, "Escape leaves the picture page")
	harness.choose("slides")
	harness.press(KEY_ESCAPE)
	runner.assert_true(harness.page() == RrfOptionsRules.Page.MENU, "Escape leaves the slides at once")
	harness.press(KEY_ESCAPE)
	harness.step()
	runner.assert_true(harness.board() == null, "Escape on the menu closes")

func _test_corner_and_press(runner: Node, harness: Harness) -> void:
	harness.open_board()
	var corner = harness.board().corner
	var shown: Array = []
	for ii in 104:
		harness.step()
		if corner.visible:
			shown.append(ii)
	runner.assert_true(shown.size() == 4 and shown[1] == shown[0] + 1 and shown[2] == shown[0] + 52, "the corner shows for 2 ticks after 50")
	harness.click(harness.point_at("books"))
	harness.click(harness.point_at("picture"))
	harness.step()
	runner.assert_true(harness.board().pages.buttons.pressed_name == "books" and harness.board().pages.buttons.shown_frame("books") == 3, "the press holds and ignores a second one")
	harness.step()
	runner.assert_true(harness.page() == RrfOptionsRules.Page.BOOKS, "the press lasts 2 ticks")

func _test_screen_below(runner: Node, harness: Harness) -> void:
	harness.visit("hub")
	harness.press(KEY_SPACE)
	harness.module.cursors.set_cursor(str(RrfAssets.CursorNumber.POINTING))
	var hub = harness.base() as RrfHubScreen
	harness.open_board()
	var loop = hub.loop_handle
	runner.assert_true(harness.module.cursors.current_name == str(RrfAssets.CursorNumber.ARROW) and not harness.host.sound_pool.is_active(loop), "the board shows the arrow and the song stops")
	harness.step(600)
	runner.assert_true(hub.state == RrfHubScreen.State.WAITING, "the screen below is frozen")
	harness.ctrl_p()
	runner.assert_true(hub.loop_handle != loop and harness.host.sound_pool.is_active(hub.loop_handle), "the screen below resumes once and starts its song")
