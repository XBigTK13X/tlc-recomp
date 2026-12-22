extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const Arrival = RrkEntranceRules.Arrival
const Screen = preload("res://game/rrk/camp_library/rrk_camp_library_screen.gd")
const Pages = preload("res://game/rrk/camp_library/rrk_camp_library_pages.gd")
const Narrator = preload("res://game/rrk/camp_library/rrk_camp_library_narrator.gd")
const ENTRANCE_SCRIPT = "res://game/rrk/entrance/rrk_entrance_screen.gd"

const SAVE_DIRECTORY = "user://test_rrk_camp_library/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const ENTER_TICKS = 24
const SETTLE_LIMIT = 80
const FRAME_MILLISECONDS = 100
const TURN_TICKS = 9

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func step(count: int = 1) -> void:
		for ii in count:
			super(1)
			var current = module.flow.base_screen() as RrkCampScreen
			if current != null:
				current.advance_animation(FRAME_MILLISECONDS)

	func screen() -> RrkCampLibraryScreen:
		return module.flow.base_screen() as RrkCampLibraryScreen

	func press_spot(spot_name: String) -> void:
		var rect = screen().hotspots.spot_rect(spot_name)
		click(Vector2(rect.get_center()))

	func finish_clip() -> void:
		var current = screen()
		var handle = current.narrator.handle if current.narrator.active else current.talker.handle
		if handle != TlcSoundPool.NO_HANDLE:
			host.sound_pool.stop(handle)

	func settle() -> void:
		var current = screen()
		for ii in SETTLE_LIMIT:
			if not current.narrator.active and not current.talker.active:
				return
			var handle = current.narrator.handle if current.narrator.active else current.talker.handle
			if handle != TlcSoundPool.NO_HANDLE:
				host.sound_pool.stop(handle)
			step()

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_first_visit(runner)
	_test_return_visit(runner)
	_test_book_region(runner)
	_test_character_and_readout(runner)
	_test_choices(runner)
	_test_arrows_and_turns(runner)
	_test_highlight(runner)
	_test_north_region(runner)
	_test_leaving(runner)

func _open(runner: Node, intro_played: bool, stored: Array = [], music: bool = true) -> Harness:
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
		session.mark_scene_e_intro_played(5)
	for slot in stored.size():
		session.set_library_book(slot, stored[slot])
	harness.module.open_learn(5, Arrival.GATEWAY, true)
	harness.step(CHANGE_TICKS)
	harness.step(ENTER_TICKS)
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _sound(number: int) -> String:
	return RrkAssets.library_key(number)

func _open_page(runner: Node, character: int = 2) -> Harness:
	var harness = _open(runner, true)
	harness.press_spot(Screen.SPOT_BOOK)
	harness.settle()
	harness.press_spot(Pages.SPOT_CHARACTER + str(character))
	harness.settle()
	return harness

func _test_first_visit(runner: Node) -> void:
	var harness = _open(runner, false, [[0, 1, 2, 0, 1], [3, 0, 0, 0, 0]])
	var screen = harness.screen()
	var ok = harness.module.stage.background_key == RrkAssets.LIBRARY_SHELF_BACKGROUND and harness.module.stage.palette_key == RrkAssets.LIBRARY_SHELF_BACKGROUND
	var music = harness.host.music_player
	ok = ok and music != null and music.current_key() == RrkAssets.LIBRARY_MUSIC and not music.is_idle()
	ok = ok and screen.mattie.visible and screen.shelf_books.size() == 2
	runner.assert_true(ok, "shelf shows the backdrop, music, Mattie, and one book per record")
	var shown: Array = []
	for ii in RrkAssets.LIBRARY_INTRO_SOUNDS.size():
		harness.step_until(func(): return screen.talker.handle != TlcSoundPool.NO_HANDLE, 30)
		harness.finish_clip()
		harness.step(4)
		shown.append([screen.book_highlight.visible, screen.shelf_highlight.visible])
	runner.assert_true(screen.played_clips == RrkAssets.LIBRARY_INTRO_SOUNDS, "first visit requests the four intro lines in order")
	runner.assert_true(shown[0] == [false, false] and shown[1] == [true, false] and shown[3][1], "the book highlight follows the second line and the shelf highlight the fourth")
	runner.assert_true(harness.module.session.scene_e_intro_played(5), "the intro flag is set on entry")
	_close(harness)

func _test_return_visit(runner: Node) -> void:
	var harness = _open(runner, true)
	harness.settle()
	runner.assert_true(harness.screen().played_clips == [RrkAssets.LIBRARY_RETURN_EMPTY_SOUND], "a return visit with no books asks for the first story")
	_close(harness)
	harness = _open(runner, true, [[0, 0, 0, 0, 0]])
	harness.settle()
	runner.assert_true(harness.screen().played_clips == [RrkAssets.LIBRARY_RETURN_SOUND], "a return visit with books asks for a story or a reading")
	_close(harness)

func _test_book_region(runner: Node) -> void:
	var harness = _open(runner, true, [[0, 0, 0, 0, 0]])
	var screen = harness.screen()
	harness.press_spot(Screen.SPOT_BOOK)
	var prompts: Array = harness.module.words().table(RrkAssets.TABLE_CAMP_LIBRARY).character_prompts
	var ok = harness.module.stage.background_key == RrkAssets.LIBRARY_BOOK_CHARACTER_BACKGROUND and screen.hotspots.input_locked
	ok = ok and screen.pages.characters.all(func(player): return player.visible) and not screen.mattie.visible and screen.shelf_books.all(func(book): return not book.visible)
	var music = harness.host.music_player
	ok = ok and music != null and music.is_idle()
	runner.assert_true(ok, "the book region shows the character page, locks input, and stops the music")
	harness.settle()
	var clips = screen.played_clips.slice(-2)
	runner.assert_true(prompts.has(clips[0]) and clips[1] == RrkAssets.LIBRARY_CHOOSE_CHARACTER_SOUND and not screen.hotspots.input_locked, "a prompt and then the choose line play, then input unlocks")
	_close(harness)

func _sentence_text(screen: RrkCampLibraryScreen) -> String:
	var text = ""
	for run in screen.pages.sentence.runs:
		text += run.text
	return text

func _visible_frames(screen: RrkCampLibraryScreen) -> Array:
	var shown: Array = []
	for ii in screen.pages.frames.size():
		if screen.pages.frames[ii].visible:
			shown.append(ii)
	return shown

func _wait_for_turn(harness: Harness) -> void:
	harness.step_until(func(): return not harness.screen().pages.turning, TURN_TICKS * 3)

func _test_character_and_readout(runner: Node) -> void:
	var harness = _open(runner, true)
	var screen = harness.screen()
	harness.press_spot(Screen.SPOT_BOOK)
	harness.settle()
	harness.press_spot(Pages.SPOT_CHARACTER + "2")
	var table = harness.module.words().table(RrkAssets.TABLE_CAMP_LIBRARY)
	runner.assert_true(screen.played_clips.back() == table.characters[2].name_clip and screen.hotspots.input_locked, "a character click says the name and locks input")
	harness.finish_clip()
	var ok = harness.module.stage.background_key == RrkAssets.LIBRARY_BOOK_STORY_BACKGROUND and screen.pages.icons.size() == 4
	ok = ok and _sentence_text(screen) == harness.pack.text(screen.rules.text_key(0)) and screen.played_clips.back() == screen.rules.clip(0).sound
	runner.assert_true(ok, "page 1 opens on the story backdrop with four place icons, the question text, and its clip")
	var shown: Array = []
	for ii in 5:
		harness.finish_clip()
		shown.append(_visible_frames(screen))
	runner.assert_true(shown == [[0], [1], [2], [3], []], "the question readout shows each option box in turn")
	var names: Array = []
	for option in 4:
		names.append(screen.rules.option_clip(0, option))
	runner.assert_true(screen.played_clips.slice(-4) == names and not screen.hotspots.input_locked and not screen.narrator.active, "the four option names are spoken and input unlocks after the last")
	_close(harness)

func _test_choices(runner: Node) -> void:
	var harness = _open_page(runner)
	var screen = harness.screen()
	var clips = screen.played_clips.size()
	harness.press_spot(Pages.SPOT_OPTION + "1")
	var ok = screen.played_clips.size() == clips and screen.rules.place == 1 and screen.pages.pictures[0] != null
	ok = ok and _sentence_text(screen) == harness.pack.text(screen.rules.text_key(0)) and _visible_frames(screen) == [1]
	runner.assert_true(ok, "an option click shows the picture, the box, and the completed text with no sound")
	harness.press_spot(Pages.SPOT_OPTION + "3")
	runner.assert_true(screen.rules.place == 3 and _visible_frames(screen) == [3] and screen.played_clips.size() == clips, "another option replaces the choice")
	harness.press_spot(Pages.SPOT_RIGHT)
	_wait_for_turn(harness)
	harness.settle()
	harness.press_spot(Pages.SPOT_OPTION + "2")
	runner.assert_true(screen.rules.weather == 2 and screen.pages.pictures[0] != null and screen.pages.pictures[1] != null, "a weather choice shows the place and weather pictures")
	harness.press_spot(Pages.SPOT_LEFT)
	_wait_for_turn(harness)
	harness.settle()
	harness.press_spot(Pages.SPOT_OPTION + "0")
	runner.assert_true(screen.rules.place == 0 and screen.rules.weather == -1, "a new place clears the later pages")
	_close(harness)

func _test_arrows_and_turns(runner: Node) -> void:
	var harness = _open_page(runner)
	var screen = harness.screen()
	var pages = screen.pages
	runner.assert_true(pages.right_disabled.visible and not pages.right_arrow.visible and not pages.left_arrow.visible, "page 1 shows the disabled right arrow and no left arrow before a choice")
	harness.press_spot(Pages.SPOT_OPTION + "2")
	runner.assert_true(pages.right_arrow.visible and not pages.right_disabled.visible and not pages.left_arrow.visible, "the right arrow is enabled after a choice")
	harness.press_spot(Pages.SPOT_RIGHT)
	var turning = pages.turning and pages.turn.visible and screen.hotspots.input_locked and pages.icons.is_empty()
	_wait_for_turn(harness)
	runner.assert_true(turning and screen.rules.page == 1 and pages.icons.size() == 3 and pages.left_arrow.visible and pages.right_disabled.visible, "forward plays the page turn and opens page 2 with a left arrow")
	harness.settle()
	harness.press_spot(Pages.SPOT_LEFT)
	_wait_for_turn(harness)
	harness.settle()
	var restored = screen.rules.page == 0 and pages.pictures[0] != null and _visible_frames(screen) == [2] and screen.rules.chosen(0) == 2
	runner.assert_true(restored and screen.played_clips.back() == screen.rules.clip(0).sound and pages.right_arrow.visible, "back restores the choice and reads the completed sentence")
	_close(harness)

func _test_highlight(runner: Node) -> void:
	var harness = _open_page(runner)
	var screen = harness.screen()
	harness.press_spot(Pages.SPOT_OPTION + "1")
	harness.press_spot(Pages.SPOT_SENTENCE)
	var cues: Array = screen.rules.clip(0).cues
	runner.assert_true(screen.narrator.highlighted == 1 and screen.pages.sentence.runs[0].ink == RrkAssets.LIBRARY_INK_HIGHLIGHT, "the highlight starts on the first word")
	var elapsed = 0
	var total = 0
	for cue in cues:
		total += int(cue)
	var matched = true
	while elapsed < total + 200:
		harness.step()
		elapsed += 100
		matched = matched and screen.narrator.highlighted == Narrator._count_at(cues, elapsed)
	var cleared = screen.narrator.highlighted == 0 and screen.pages.sentence.runs.all(func(run): return run.ink == RrkAssets.LIBRARY_INK_BLACK)
	runner.assert_true(matched and cleared, "the highlight count follows the cue times and then clears")
	_close(harness)

func _test_north_region(runner: Node) -> void:
	var harness = _open_page(runner)
	var screen = harness.screen()
	harness.press_spot(Pages.SPOT_OPTION + "1")
	harness.press_spot(Pages.SPOT_NORTH)
	var music = harness.host.music_player
	var ok = harness.module.stage.background_key == RrkAssets.LIBRARY_SHELF_BACKGROUND and screen.phase == Screen.Phase.SHELF and screen.mattie.visible
	ok = ok and music != null and music.current_key() == RrkAssets.LIBRARY_MUSIC and not music.is_idle()
	ok = ok and harness.module.session.library_books().all(func(book): return book[0] == -1) and screen.shelf_books.is_empty()
	runner.assert_true(ok, "the north region drops an unfinished story and returns to the shelf with music")
	harness.press_spot(Screen.SPOT_BOOK)
	harness.settle()
	harness.press_spot(Pages.SPOT_NORTH)
	runner.assert_true(screen.phase == Screen.Phase.SHELF and harness.module.stage.background_key == RrkAssets.LIBRARY_SHELF_BACKGROUND, "the north region also leaves the character page")
	_close(harness)

func _test_leaving(runner: Node) -> void:
	var harness = _open(runner, true)
	var screen = harness.screen()
	harness.press_spot(Screen.SPOT_LEAVE)
	var leaving = screen.mattie.sequence_name == RrkAssets.LIBRARY_MATTIE_LEAVE and harness.base_script() == screen.get_script().resource_path
	harness.step(ENTER_TICKS + CHANGE_TICKS)
	var route = harness.module.current_route
	runner.assert_true(leaving and route.name == "entrance" and route.arrival == Arrival.LEARN, "the bottom region plays Leave and then returns to the entrance")
	_close(harness)
	for way in ["escape", "back"]:
		harness = _open(runner, true)
		if way == "escape":
			harness.press(KEY_ESCAPE)
		else:
			harness.module.handle_back()
		harness.step(CHANGE_TICKS)
		route = harness.module.current_route
		runner.assert_true(route.name == "entrance" and route.arrival == Arrival.LEARN, way + " on the shelf returns to the entrance at once")
		_close(harness)
	harness = _open(runner, true)
	screen = harness.screen()
	harness.press_spot(Screen.SPOT_BOOK)
	var locked = screen.hotspots.input_locked
	harness.press(KEY_ESCAPE)
	runner.assert_true(locked and screen.phase == Screen.Phase.SHELF and harness.module.stage.background_key == RrkAssets.LIBRARY_SHELF_BACKGROUND, "escape works while input is locked and returns to the shelf")
	harness.module.handle_back()
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_route.name == "entrance", "back from the shelf returns to the entrance")
	_close(harness)
