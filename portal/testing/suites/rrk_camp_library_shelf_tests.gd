extends "res://testing/suites/rrk_camp_library_tests.gd"

const Shelf = preload("res://game/rrk/camp_library/rrk_camp_library_shelf.gd")
const Reader = preload("res://game/rrk/camp_library/rrk_camp_library_reader.gd")
const STORED = [[0, 0, 0, 0, 0], [3, 2, 1, 2, 0]]
const PAGE_FILES = ["library_page_1.png", "library_page_2.png", "library_page_3.png", "library_page_4.png"]

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_saved_reading(runner)
	_test_characters(runner)
	_test_mattie_and_reminder(runner)
	_test_hints(runner)
	_test_hover_names(runner)
	_test_export(runner)

func _press_actor(harness: Harness, spot_name: String, player: RrkAnimationPlayer) -> bool:
	var region = player.cel_regions[player.current_cel]
	for row in region.size.y:
		for column in region.size.x:
			var point = Vector2(player.cel_origin + Vector2i(column, row))
			if harness.screen().hotspots.spot_at(point) == spot_name:
				harness.click(point)
				return true
	return false

func _open_reading(runner: Node, printing: bool = false) -> Harness:
	var harness = _open(runner, true, STORED)
	harness.module.session.set_printing_enabled(printing)
	_press_actor(harness, Shelf.SPOT_STORY_BOOK + "1", harness.screen().shelf_books[1])
	return harness

func _test_saved_reading(runner: Node) -> void:
	var harness = _open_reading(runner)
	var screen = harness.screen()
	var music_stopped = harness.host.music_player.is_idle()
	var hidden = not screen.mattie.visible and not screen.shelf.characters[Shelf.HUMPTY].visible
	runner.assert_true(screen.phase == Screen.Phase.READING and music_stopped and hidden, "a click on the second book opens the reading without the shelf or its music")
	var expected: Array = [RrkAssets.LIBRARY_TITLE_SOUND]
	for page in 4:
		expected.append_array([screen.rules.clip(page).sound, RrkAssets.LIBRARY_SPACER_SOUND])
	var first_clip = screen.played_clips.size() - 1
	harness.settle()
	runner.assert_true(screen.rules.character == 3 and screen.played_clips.slice(first_clip) == expected, "the reading plays the title and the four sentences of that book")
	var reader = screen.reader
	runner.assert_true(screen.phase == Screen.Phase.READING_DONE and reader.the_end != null and reader.by_line == null and reader.worm == null and reader.print_button == null, "the reading ends with the end text only")
	harness.press_spot(Pages.SPOT_NORTH)
	var back = screen.phase == Screen.Phase.SHELF and reader.the_end == null and screen.shelf.characters[Shelf.HUMPTY].visible
	runner.assert_true(back and harness.module.session.library_books().slice(0, 3) == STORED + [[-1, -1, -1, -1, -1]], "the north region returns to the shelf and the reading saves nothing")
	_close(harness)
	harness = _open_reading(runner)
	harness.press(KEY_ESCAPE)
	runner.assert_true(harness.screen().phase == Screen.Phase.SHELF and not harness.screen().narrator.active, "escape stops a reading at any time")
	_close(harness)

func _test_characters(runner: Node) -> void:
	var harness = _open(runner, true)
	harness.settle()
	var screen = harness.screen()
	var shelf = screen.shelf
	var silent: Array = []
	for character in Shelf.CHARACTERS:
		var player = shelf.characters[character]
		if not _press_actor(harness, character, player) or not player.playing:
			silent.append(character)
	if not _press_actor(harness, Shelf.CENTIPEDE, shelf.centipede_still) or not shelf.centipede.playing:
		silent.append(Shelf.CENTIPEDE)
	runner.assert_true(silent.is_empty(), "every shelf character plays when clicked: " + str(silent))
	runner.assert_true(not shelf.characters[Shelf.HUCK_FINN].playing and not shelf.characters[Shelf.GOOSE].playing, "Cinderella stops Huck Finn and the goose")
	harness.step(3)
	var cinderella_sound = shelf.characters[Shelf.CINDERELLA].sound_handle
	var heard = screen.pool.is_active(cinderella_sound)
	_press_actor(harness, Shelf.HUCK_FINN, shelf.characters[Shelf.HUCK_FINN])
	runner.assert_true(heard and shelf.characters[Shelf.HUCK_FINN].playing and not shelf.characters[Shelf.CINDERELLA].playing and not screen.pool.is_active(cinderella_sound), "Huck Finn stops Cinderella and her sound")
	harness.step_until(func(): return not shelf.centipede.playing, SETTLE_LIMIT)
	runner.assert_true(shelf.centipede_still.visible and not shelf.centipede.visible, "the centipede goes home after its walk")
	_close(harness)

func _test_mattie_and_reminder(runner: Node) -> void:
	var wrong: Array = []
	for stored in [[], STORED]:
		var harness = _open(runner, true, stored)
		harness.settle()
		var screen = harness.screen()
		_press_actor(harness, Shelf.SPOT_MATTIE, screen.mattie)
		harness.step_until(func(): return screen.talker.handle != TlcSoundPool.NO_HANDLE, 10)
		if screen.played_clips.back() != screen.rules.table.mattie_lines[mini(stored.size(), 1)]:
			wrong.append(stored.size())
		_close(harness)
	runner.assert_true(wrong.is_empty(), "Mattie's line depends on whether there are books: " + str(wrong))
	var harness = _open(runner, true)
	harness.settle()
	var shelf = harness.screen().shelf
	var ticks = harness.step_until(func(): return shelf.idle_elapsed >= RrkAssets.LIBRARY_IDLE_MS - FRAME_MILLISECONDS, 200)
	harness.step()
	runner.assert_true(ticks >= 0 and shelf.idle_elapsed == 0, "the idle reminder fires after thirteen quiet seconds")
	shelf.remind(4)
	runner.assert_true(shelf.characters[Shelf.HUMPTY].playing, "a reminder plays a shelf character")
	_close(harness)

func _test_hints(runner: Node) -> void:
	var shown: Array = []
	for stored in [[], STORED]:
		var harness = _open(runner, true, stored)
		var screen = harness.screen()
		harness.step_until(func(): return screen.book_highlight.visible, 100)
		shown.append(harness.step_until(func(): return screen.shelf_highlight.visible, 120))
		_close(harness)
	runner.assert_true(shown == [100, 50], "the shelf highlight follows the book highlight after ten seconds, or five with books: " + str(shown))

func _test_hover_names(runner: Node) -> void:
	var harness = _open(runner, true)
	var screen = harness.screen()
	harness.press_spot(Screen.SPOT_BOOK)
	harness.settle()
	screen.hotspots.update_hover(Vector2(screen.hotspots.spot_rect(Pages.SPOT_CHARACTER + "0").get_center()))
	var clips = screen.played_clips.size()
	harness.step(29)
	var early = screen.played_clips.size()
	harness.step(3)
	runner.assert_true(early == clips and screen.played_clips.slice(clips) == [screen.rules.table.characters[0].name_clip], "resting on a character for three seconds says the name once")
	harness.press_spot(Pages.SPOT_CHARACTER + "0")
	harness.settle()
	screen.hotspots.update_hover(Vector2(screen.hotspots.spot_rect(Pages.SPOT_OPTION + "2").get_center()))
	harness.step(32)
	runner.assert_true(screen.played_clips.back() == screen.rules.option_clip(0, 2) and not screen.hotspots.input_locked, "resting on a choice says its name without locking")
	_close(harness)

func _test_export(runner: Node) -> void:
	var harness = _open_reading(runner, true)
	harness.settle()
	var screen = harness.screen()
	var directory = TlcPageExport.directory_for(SAVE_DIRECTORY, RrkAssets.PRINT_DIRECTORY, PLAYER_NAME)
	harness.press_spot(Reader.SPOT_PRINT)
	var job = screen.printer.job
	var previewing = job.is_open()
	harness.press(KEY_ESCAPE)
	runner.assert_true(previewing and not job.is_open() and screen.phase == Screen.Phase.READING_DONE and not DirAccess.dir_exists_absolute(directory), "print shows a preview and cancel returns to the end text without files")
	harness.press_spot(Reader.SPOT_PRINT)
	harness.press(KEY_ENTER)
	var sums: Dictionary = {}
	for file_name in PAGE_FILES:
		if FileAccess.file_exists(directory.path_join(file_name)):
			sums[FileAccess.get_md5(directory.path_join(file_name))] = true
	var text = FileAccess.get_file_as_string(directory.path_join(RrkAssets.PRINT_TEXT_FILES["library"]))
	var missing = range(4).filter(func(page): return not text.contains(harness.pack.text(screen.rules.text_key(page))))
	runner.assert_true(job.saved and sums.size() == 4 and missing.is_empty(), "save writes four different pages and the text of all four sentences")
	harness.press(KEY_ENTER)
	harness.press_spot(Pages.SPOT_NORTH)
	runner.assert_true(not job.is_open() and screen.phase == Screen.Phase.SHELF, "the shelf is reachable again after saving")
	_close(harness)
