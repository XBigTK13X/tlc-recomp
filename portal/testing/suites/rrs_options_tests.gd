extends RefCounted

const Support = preload("res://testing/suites/rrs_overlay_test_support.gd")
const SAVE_DIRECTORY = "user://test_rrs_options/"
const OUTSIDE_POINT = Vector2i(30, 250)
const PRESS_STEP = 126
const SLIDE_PERIOD = 3000
const PAGE_COUNTS = [1, 5, 2, 5]

func run(runner: Node) -> void:
	if not FileAccess.file_exists(Support.PACK_PATH):
		print("SKIP: no retail pack at " + Support.PACK_PATH)
		return
	_test_pages_rules(runner)
	var harness = Support.open(runner, SAVE_DIRECTORY)
	_test_entry(runner, harness)
	_test_board(runner, harness)
	_test_music(runner, harness)
	_test_pages(runner, harness)
	_test_pictures(runner, harness)
	_test_closing(runner, harness)
	_test_change_player(runner, harness)
	Support.close(harness)

func _open(harness: Support.Harness) -> RrsOptions:
	harness.enter_screen("tower_room")
	harness.key(KEY_P, true)
	return harness.top() as RrsOptions

func _press(harness: Support.Harness, options: RrsOptions, action: String) -> void:
	harness.click_at(harness.point_on(options.control_actor(action)))
	harness.advance(PRESS_STEP, 2)
	harness.step(2)

func _test_pages_rules(runner: Node) -> void:
	var pages = RrsInformationPages.create(PAGE_COUNTS)
	var shown: Array = []
	for page in range(1, 14):
		pages.page = page
		shown.append([pages.controls().has(RrsInformationPages.NEXT), pages.controls().has(RrsInformationPages.PREVIOUS), pages.controls().size()])
	var lengths: Array = shown.map(func(entry): return entry[2])
	runner.assert_eq(lengths, [4, 2, 3, 3, 3, 2, 2, 2, 2, 3, 3, 3, 2], "controls of pages 1 to 13")
	runner.assert_true(shown[1][0] and not shown[1][1] and shown[5][1] and not shown[5][0], "chapter ends")
	pages.page = 7
	runner.assert_true(pages.first() and pages.page == 1 and not pages.first(), "first page, then close")
	pages.open_chapter(4)
	runner.assert_eq(pages.page, 9, "the fourth chapter starts on page 9")

func _test_entry(runner: Node, harness: Support.Harness) -> void:
	for screen_name in ["world", "progress", "science", "mirror", "tower_room"]:
		harness.enter_screen(screen_name)
		harness.key(KEY_P, true)
		runner.assert_eq(harness.top_name(), "options", screen_name + " allows the options")
	for screen_name in ["sign_in", "transition", "runway"]:
		harness.enter_screen(screen_name)
		harness.key(KEY_P, true)
		runner.assert_true(harness.top_name() != "options", screen_name + " has no options")

func _test_board(runner: Node, harness: Support.Harness) -> void:
	var options = _open(harness)
	var view = options.view
	for row_index in view.rows.size():
		var corner = view.row_rect(row_index).position
		var actor = view.row_actor(row_index)
		runner.assert_eq(Vector2i(actor.drawn_cels.back().position), corner, "row %d stands at its corner" % row_index)
	runner.assert_true(not options.control_actor("next_page").visible, "page controls are hidden")
	var greeting = options.greeting_key
	runner.assert_true(options.table.greeting.sounds.has(greeting) and harness.playing(greeting), "a greeting plays")
	harness.key(KEY_A)
	runner.assert_true(harness.playing(greeting), "a key leaves it")
	harness.click_at(harness.point_on(options.board_actor()))
	runner.assert_true(not harness.playing(greeting) and harness.top_name() == "options", "a press on the board stops it")
	harness.click_at(harness.point_on(options.control_actor("help")))
	harness.advance(PRESS_STEP)
	runner.assert_true(not options.pages.is_open and options.control_actor("help").event_index == 2, "the press animation plays first")
	harness.click_at(harness.point_on(options.control_actor("slides")))
	harness.advance(PRESS_STEP)
	runner.assert_true(options.pages.is_open and harness.playing(str(options.table.action_sounds.help.sound)) and not options.picture_show.is_open(), "then the action runs alone, with its sound")
	options = _open(harness)
	var animation = options.animation_actor()
	harness.click_at(harness.point_on(animation))
	harness.advance(PRESS_STEP)
	runner.assert_true(animation.event_index != 1, "the small animation plays")
	harness.advance(PRESS_STEP, 8)
	runner.assert_eq(animation.event_index, 1, "and rests")

func _test_music(runner: Node, harness: Support.Harness) -> void:
	var options = _open(harness)
	harness.host.music_player.play(str(harness.module.words().table(RrsAssets.TABLE_PROGRESS).music_by_rank.sounds[0]), true)
	_press(harness, options, "music")
	runner.assert_true(not harness.session().music_enabled and harness.host.music_player.is_paused() and options.control_actor("music").event_index == 4, "music off pauses")
	runner.assert_true(harness.playing(str(options.table.music_turned_off.sound)), "with its line")
	_press(harness, options, "music")
	runner.assert_true(harness.session().music_enabled and not harness.host.music_player.is_paused() and options.control_actor("music").event_index == 1, "music on resumes")
	harness.key(KEY_M, true)
	harness.advance(PRESS_STEP)
	runner.assert_true(options.control_actor("music").event_index == 4, "Ctrl+M switches it too")
	harness.key(KEY_P, true)
	harness.key(KEY_P, true)
	options = harness.top() as RrsOptions
	runner.assert_eq(options.control_actor("music").event_index, 4, "it opens on picture 2 while music is off")
	harness.session().choose_player(Support.PLAYER)
	runner.assert_true(not harness.session().music_enabled, "the switch survives a change of player")
	runner.assert_true(RrsSession.load_from(SAVE_DIRECTORY, harness.module.words()).music_enabled, "a new program has music on")

func _test_pages(runner: Node, harness: Support.Harness) -> void:
	var options = _open(harness)
	_press(harness, options, "help")
	runner.assert_true(options.pages.is_open and options.control_actor("second_chapter").visible and not options.control_actor("next_page").visible, "page 1")
	_press(harness, options, "third_chapter")
	runner.assert_true(options.pages.pages.page == 7 and options.control_actor("next_page").visible and not options.control_actor("previous_page").visible, "page 7")
	harness.key(KEY_ESCAPE)
	runner.assert_eq(harness.top_name(), "quit_question", "Escape asks to quit")
	harness.back()
	runner.assert_true(harness.top() == options and options.pages.pages.page == 7, "No returns to the same page")
	_press(harness, options, "first_page_or_close_help")
	runner.assert_eq(options.pages.pages.page, 1, "First page leads to page 1")
	_press(harness, options, "first_page_or_close_help")
	runner.assert_true(not options.pages.is_open and harness.top() == options, "and on page 1 closes the pages")

func _test_pictures(runner: Node, harness: Support.Harness) -> void:
	var options = _open(harness)
	_press(harness, options, "slides")
	var show = options.picture_show
	var slides: Array = options.table.slides.sequences
	runner.assert_eq(show.current_key(), str(slides[0]), "slides start with the first")
	harness.advance(SLIDE_PERIOD)
	runner.assert_eq(show.current_key(), str(slides[1]), "the next after 3 seconds")
	for ii in slides.size() - 2:
		harness.click_at(OUTSIDE_POINT)
	runner.assert_eq(show.current_key(), str(slides.back()), "a press shows the next")
	harness.key(KEY_ENTER)
	runner.assert_true(not show.is_open() and harness.top() == options, "after the last the board is back")
	_press(harness, options, "slides")
	harness.key(KEY_SPACE)
	runner.assert_true(not show.is_open(), "Space ends the slides")
	for leaving in ["press", KEY_ENTER, KEY_SPACE]:
		_press(harness, options, "picture")
		runner.assert_eq(show.current_key(), str(options.table.picture), "the picture")
		if leaving is String:
			harness.click_at(OUTSIDE_POINT)
		else:
			harness.key(leaving)
		runner.assert_true(not show.is_open() and harness.top() == options, "the picture closes")

func _test_closing(runner: Node, harness: Support.Harness) -> void:
	for on_page in [false, true]:
		for leaving in ["press", "close", KEY_ENTER, KEY_P]:
			if on_page and leaving is String and leaving == "close":
				continue
			var options = _open(harness)
			if on_page:
				_press(harness, options, "help")
			if leaving is String and leaving == "press":
				harness.click_at(OUTSIDE_POINT)
			elif leaving is String:
				_press(harness, options, "close")
			else:
				harness.key(leaving, leaving == KEY_P)
			runner.assert_eq(harness.top_name(), "tower_room", "%s closes, pages %s" % [str(leaving), str(on_page)])
	var options = _open(harness)
	_press(harness, options, "quit")
	runner.assert_eq(harness.top_name(), "quit_question", "Quit asks over the board")
	options = _open(harness)
	_press(harness, options, "help")
	options.picture_show.open([options.table.picture])
	harness.back()
	runner.assert_true(not options.picture_show.is_open() and options.pages.is_open, "back closes the picture")
	harness.back()
	runner.assert_true(not options.pages.is_open and harness.top() == options, "then the pages")
	harness.back()
	runner.assert_eq(harness.top_name(), "tower_room", "then the board")
	harness.enter_screen("world")
	var world = harness.base() as RrsWorldScreen
	harness.advance(100, 100)
	harness.key(KEY_P, true)
	var idle = world.idle_milliseconds
	harness.advance(1000, 40)
	runner.assert_true(harness.top_name() == "options" and world.idle_milliseconds == idle, "the screen's clock stands still")

func _test_change_player(runner: Node, harness: Support.Harness) -> void:
	harness.enter_screen("tower_room", {"place": 3})
	harness.key(KEY_P, true)
	var options = harness.top() as RrsOptions
	_press(harness, options, "change_player")
	harness.click_at(OUTSIDE_POINT)
	harness.key(KEY_ENTER)
	harness.back()
	harness.advance(PRESS_STEP)
	runner.assert_true(options.locked and harness.top() == options, "input waits for the line")
	harness.finish_voices()
	harness.advance(PRESS_STEP)
	harness.step(2)
	runner.assert_eq(harness.top_name(), "sign_in", "then sign-in opens")
	var loaded = RrsSession.load_from(SAVE_DIRECTORY, harness.module.words())
	runner.assert_eq(int(loaded.profiles[Support.PLAYER].place), 3, "saved with its place unchanged")
