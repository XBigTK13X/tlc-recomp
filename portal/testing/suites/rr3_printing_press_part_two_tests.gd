extends RefCounted

const BoardTests = preload("res://testing/suites/rr3_printing_press_tests.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const STORY_HEADINGS = 4
const HALF_SCALE = 2

var board = BoardTests.new()

func run(runner: Node) -> void:
	if not FileAccess.file_exists(BoardTests.PACK_PATH):
		print("SKIP: no retail pack at " + BoardTests.PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_movie(runner)
	_test_movie_skips(runner)
	_test_movie_escape(runner)
	_test_movie_muted(runner)
	_test_print(runner)
	_test_save_newspaper(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "the Printing Press movie and printing log no errors " + str(errors))

func _start_movie(runner: Node, sound_on: bool = true) -> BoardTests.Harness:
	var harness: BoardTests.Harness = board._start(runner)
	harness.module.set_sound(sound_on)
	for activity in Rr3Session.ACTIVITIES:
		harness.module.session.set_finished(BoardTests.PROFILE_NAME, activity, true)
	harness.sounds.clear()
	harness.finishes_sounds = false
	harness.module.show_activity(Rr3MainMenuRules.PRINTING_PRESS)
	harness.step_until(func(): return _movie(harness) != null and _movie(harness).movie.size() == Rr3Assets.PRESS_MOVIE_SHEETS.size(), BoardTests.STEP_LIMIT)
	harness.settle()
	return harness

func _movie(harness: BoardTests.Harness) -> Rr3PressMovie:
	return harness.module.flow.base_screen() as Rr3PressMovie

func _all_finished(harness: BoardTests.Harness) -> bool:
	return harness.module.session.all_finished(BoardTests.PROFILE_NAME)

func _movie_effect(harness: BoardTests.Harness) -> String:
	return harness.module.bank_sound(Rr3Assets.PRESS_MOVIE_BANK, Rr3Assets.PRESS_MOVIE_BANK_ENTRY)

func _reach_board(harness: BoardTests.Harness) -> void:
	harness.step_until(func(): return harness.screen() != null, BoardTests.STEP_LIMIT)
	harness.settle()

func _test_movie(runner: Node) -> void:
	var harness = _start_movie(runner)
	var movie = _movie(harness)
	runner.assert_true(movie.stage.palette_key == Rr3Assets.PRESS_MOVIE_PALETTE, "the entry movie uses palette 215")
	runner.assert_true(movie.movie.map(func(actor): return actor.sheet.key) == Rr3Assets.PRESS_MOVIE_SHEETS, "the movie plays both sequences")
	runner.assert_true(harness.module.host.sound.current_key() == _movie_effect(harness), "the movie starts the bank effect")
	runner.assert_true(_all_finished(harness), "the stories are still flagged during the movie")
	_reach_board(harness)
	runner.assert_true(harness.screen() != null and not harness.module.host.sound.is_playing(), "the board follows the movie and the effect stops")
	harness.stop()

func _test_movie_skips(runner: Node) -> void:
	for skip in [KEY_ENTER, KEY_SPACE, KEY_NONE]:
		var harness = _start_movie(runner)
		if skip == KEY_NONE:
			harness.click_rect(Rr3Assets.PRESS_PAGE_RECT)
		else:
			harness.press(skip)
		harness.step(2)
		harness.settle()
		runner.assert_true(harness.screen() != null and not harness.module.host.sound.is_playing(), "input %d skips the movie to the board" % skip)
		harness.stop()

func _test_movie_escape(runner: Node) -> void:
	for use_back in [false, true]:
		var harness = _start_movie(runner)
		if use_back:
			runner.assert_true(harness.module.handle_back(), "Android back is taken by the movie")
		else:
			harness.press(KEY_ESCAPE)
		harness.settle()
		runner.assert_true(harness.module.flow.base_screen() is Rr3MainMenuScreen and _all_finished(harness), "leaving the movie goes to the menu and keeps the stories")
		harness.stop()

func _test_movie_muted(runner: Node) -> void:
	var harness = _start_movie(runner, false)
	runner.assert_true(_movie(harness) != null and not harness.module.host.sound.is_playing(), "with sound off the movie plays silently")
	_reach_board(harness)
	runner.assert_true(harness.screen() != null and harness.sounds.is_empty(), "no clip was played with sound off")
	harness.module.set_sound(true)
	harness.stop()

func _test_print(runner: Node) -> void:
	var harness: BoardTests.Harness = board._start(runner)
	var screen = harness.screen()
	var opened: Array = []
	screen.open_folder = func(directory): opened.append(directory)
	var path = screen.newspaper_directory().path_join(Rr3PressPrinter.IMAGE_FILE)
	harness.press(KEY_DOWN)
	harness.press(KEY_ENTER)
	runner.assert_true(screen.is_previewing(), "Enter shows the print preview")
	var page = screen.page_image
	runner.assert_true(page.get_size() == Vector2i(765, 1169), "the printed page is 765 by 1169")
	var rule_rows = range(Rr3PressRules.RULE_TOP, Rr3PressRules.PRINT_HEIGHT)
	runner.assert_true(rule_rows.all(func(row): return Rr3PressPrinter.is_dark(page, Vector2i(Rr3PressPrinter.RULE_X, row))), "the column rule runs from y 154 to the bottom")
	runner.assert_true(not Rr3PressPrinter.is_dark(page, Vector2i(0, Rr3PressRules.PRINT_HEIGHT - 1)), "bare paper is white")
	var values = {}
	for byte in page.get_data():
		values[byte] = true
	runner.assert_true(values.keys().size() == 2 and values.has(0) and values.has(255), "the page is monochrome")
	_check_ink_sources(runner, screen, page)
	harness.press(KEY_ESCAPE)
	runner.assert_true(not screen.is_previewing() and harness.screen() == screen and screen.rules.top_row == 1 and not FileAccess.file_exists(path), "Escape on the preview returns without writing")
	harness.click_rect(Rr3Assets.PRESS_PRINT_RECT)
	runner.assert_true(harness.module.handle_back() and not screen.is_previewing() and harness.module.flow.overlays().is_empty(), "Android back cancels the preview")
	harness.click_rect(Rr3Assets.PRESS_PRINT_RECT)
	harness.click_rect(Rr3Assets.PRESS_PREVIEW_CANCEL_RECT)
	runner.assert_true(not screen.is_previewing() and not FileAccess.file_exists(path) and opened.is_empty(), "Cancel writes nothing")
	harness.click_rect(Rr3Assets.PRESS_PRINT_RECT)
	harness.click_rect(Rr3Assets.PRESS_PREVIEW_SAVE_RECT)
	var written = Image.load_from_file(path) if FileAccess.file_exists(path) else null
	runner.assert_true(written != null and written.get_size() == Vector2i(765, 1169), "Save writes newspaper.png")
	runner.assert_true(opened == [screen.newspaper_directory()], "the folder is offered once")
	runner.assert_true(harness.dialog() != null and harness.dialog_text().contains(Rr3PressPrinter.IMAGE_FILE), "the save is confirmed")
	harness.press(KEY_ESCAPE)
	harness.settle()
	runner.assert_true(harness.module.flow.overlays().is_empty() and harness.screen() == screen, "closing the message returns to the board")
	harness.stop()

func _check_ink_sources(runner: Node, screen: Rr3PressScreen, page: Image) -> void:
	var entry: Dictionary = screen.page_view.pictures[Rr3PressRules.Picture.LEFT_MASTHEAD]
	var sheet: TlcAnimationSheet = entry[Rr3PressPageView.SHEET]
	var region = sheet.cel_regions[entry[Rr3PressPageView.CEL]]
	var source = sheet.atlas_texture.get_image()
	var origin = Vector2i(screen.rules.rows[Rr3PressRules.LEFT_MASTHEAD_ROW].left, 0)
	var matches = true
	for row in mini(region.size.y, Rr3PressRules.ROW_HEIGHT * HALF_SCALE):
		for column in region.size.x:
			var color = source.get_pixelv(region.position + Vector2i(column, row))
			var expected = color.a > 0.5 and int(round(color.r * 255.0)) == Rr3Assets.PRESS_TEXT_INK
			matches = matches and Rr3PressPrinter.is_dark(page, origin + Vector2i(column, row)) == expected
	runner.assert_true(matches, "only colour 0 source pixels print dark")

func _test_save_newspaper(runner: Node) -> void:
	var harness: BoardTests.Harness = board._start(runner)
	var screen = harness.screen()
	var path = screen.newspaper_directory().path_join(Rr3PressPrinter.TEXT_FILE)
	harness.click_rect(Rr3Assets.PRESS_OPTIONS_BUTTON_RECT)
	var options = harness.module.flow.top_screen() as Rr3OptionsScreen
	harness.click_rect(options.hotspots.spot_rect(Rr3OptionsRules.SAVE_NEWSPAPER))
	harness.step_until(func(): return harness.dialog() != null, BoardTests.STEP_LIMIT)
	runner.assert_true(harness.dialog_text().contains(Rr3PressPrinter.TEXT_FILE), "Save Newspaper confirms the file")
	var saved = FileAccess.get_file_as_string(path)
	harness.answer(Rr3QuestionDialog.OK)
	var bare = saved.replace("\r\n", "")
	runner.assert_true(saved.contains("\r\n") and not bare.contains("\r") and not bare.contains("\n"), "newspaper.txt uses CRLF")
	runner.assert_true(not saved.contains(String.chr(0xff)), "newspaper.txt has no controls")
	var parts = harness.module.ui_string_raw(Rr3Assets.UI_PRESS_EXPORT_FORMAT).split(Rr3PressScreen.EXPORT_SEPARATOR)
	var found = -1
	var ordered = true
	for ii in STORY_HEADINGS:
		var next = saved.find(parts[Rr3PressScreen.EXPORT_HEADING_FIRST_PART + ii * Rr3PressScreen.EXPORT_HEADING_STRIDE], found + 1)
		ordered = ordered and next > found
		found = next
	var scoop_section = saved.get_slice(parts[Rr3PressScreen.EXPORT_HEADING_FIRST_PART], 1).get_slice(parts[Rr3PressScreen.EXPORT_HEADING_FIRST_PART + Rr3PressScreen.EXPORT_HEADING_STRIDE], 0)
	runner.assert_true(not scoop_section.is_empty() and not scoop_section.contains("%s"), "the Scoop story names the player")
	runner.assert_true(ordered and saved.contains(BoardTests.PROFILE_NAME) and saved.find("Zib blorp") > found, "the headings and stories follow the paper order")
	var file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(saved + saved)
	file.close()
	screen.save_newspaper()
	runner.assert_true(FileAccess.get_file_as_string(path) == saved, "a second save overwrites the file")
	harness.answer(Rr3QuestionDialog.OK)
	runner.assert_true(harness.screen() == screen, "saving stays on the board")
	harness.stop()
