extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrf_missing_words/"
const PACK_PATH = "res://retail/rrf.tlczip"
const SEED = 11
const PLAYER_NAME = "Amy"
const SCREEN_NAME = "missing_words"
const TICK_LIMIT = 1500
const CHANGE_TICKS = 2
const TURN_TICKS = 7
const EMPTY_POINT = Vector2i(120, 10)
const WAITING = RrfMissingWordsScreen.State.WAITING
const TALKING = RrfMissingWordsScreen.State.TALKING
const ONE_PHRASE = RrfMissingWordsScreen.State.ONE_PHRASE
const TURNING = RrfMissingWordsScreen.State.TURNING
const NOTHING = RrfMissingWordsRules.NOTHING

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrfMissingWordsScreen:
		return module.flow.base_screen() as RrfMissingWordsScreen

	func rules() -> RrfMissingWordsRules:
		return screen().rules

	func board() -> RrfMissingWordsBoard:
		return screen().board

	func page() -> RrfMissingWordsPage:
		return screen().page

	func arrive() -> void:
		module.replace_screen(SCREEN_NAME)
		step(CHANGE_TICKS)
		if screen().state == RrfMissingWordsScreen.State.GREETING:
			press(KEY_SPACE)

	func playing_keys() -> Array:
		return host.sound_pool._voices.filter(func(voice): return voice != null).map(func(voice): return voice.key)

	func loops() -> bool:
		return host.sound_pool._voices.any(func(voice): return voice != null and voice.stream.loop_mode != AudioStreamWAV.LOOP_DISABLED)

	func speak_step() -> void:
		finish_voices()
		step()

	func speak_until(state: int) -> bool:
		for ii in TICK_LIMIT:
			if screen().state == state:
				return true
			if module.flow.top_screen() is RrfHourMovie:
				module.flow.top_screen().handle_back()
			speak_step()
		return false

	func click_at(point: Vector2i) -> void:
		click(Vector2(point))

	func move_to(point: Vector2i) -> void:
		var motion = InputEventMouseMotion.new()
		motion.position = Vector2(point)
		module.flow.handle_input(motion)

	func word_point(word: int) -> Vector2i:
		return board().list_position(word) + board().pictures[word].get_size() / 2

	func pick_up(word: int) -> void:
		click_at(word_point(word))

	func blank_point(blank: int) -> Vector2i:
		return page().blank_rects[blank].get_center()

	func word_for(blank: int, letter: String) -> int:
		var choices = rules().choices()
		for word in choices.size():
			if rules().is_listed(word) and choices[word].verdicts[blank] == letter:
				return word
		return NOTHING

	func place(blank: int, letter: String = "X") -> int:
		var word = word_for(blank, letter)
		pick_up(word)
		click_at(blank_point(blank))
		return word

	func complete_page() -> void:
		place(0)
		speak_until(WAITING)
		place(1)

	func phrase_point(phrase: int) -> Vector2i:
		return page().phrase_ends[phrase] + Vector2i(-2, -7)

	func ctrl_p() -> void:
		var chord = EngineTestSupport.key_press(KEY_P)
		chord.ctrl_pressed = true
		module.flow.handle_input(chord)
		step(CHANGE_TICKS)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	for test_name in [
		"_test_layout", "_test_every_page", "_test_pick_up", "_test_put_back", "_test_wrong", "_test_right", "_test_cut_to_word",
		"_test_phrases", "_test_reading_and_turn", "_test_cut_reading", "_test_cursors", "_test_owl", "_test_rounds", "_test_exits", "_test_board",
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
	harness.module.session.clear_first_visit("treehouse")
	harness.module.session.clear_first_visit(SCREEN_NAME)
	harness.arrive()
	return harness

func _test_layout(runner: Node, harness: Harness) -> void:
	var screen = harness.screen()
	var board = harness.board()
	runner.assert_true(screen.state == WAITING and harness.page().actor.base_position == Vector2i(190, 13) and harness.page().image.get_size() == Vector2i(294, 337), "the page stands")
	runner.assert_true(screen.talk.owl.pose == 0 and harness.rules().page() == 0, "the owl rests on the first page")
	runner.assert_true(board.list_actors.size() == harness.rules().choices().size() and board.list_actors.size() >= 6, "one word picture per choice")
	runner.assert_true(range(board.list_actors.size()).all(func(word): return board.list_actors[word].base_position == Vector2i(55, 220 + 16 * word) and board.list_actors[word].layer == screen.layer_base + 3), "the list")
	runner.assert_true(board.pictures.all(func(picture): return picture.get_size().y == 19), "word pictures are 19 high")
	runner.assert_true(harness.page().actor.layer == screen.layer_base + 1, "the page layer")

func _test_every_page(runner: Node, harness: Harness) -> void:
	var rules = harness.rules()
	var page = harness.page()
	var bad: Array = []
	var stories: Array = harness.screen()._table.stories
	for story in stories.size():
		for page_number in stories[story].size():
			for level in [1, 2, 3]:
				rules._story = story
				rules._page = page_number
				rules._level = level
				rules._deal_page()
				page.show(NOTHING)
				var fits = page.blank_rects.all(func(rect): return rect.size == Vector2i(72, 15) and RrfAssets.MISSING_WORDS_TEXT_RECT.encloses(rect))
				if not fits or page.phrase_ends[-1].y - RrfAssets.MISSING_WORDS_TEXT_RECT.position.y > 12 * 15:
					bad.append([story, page_number, level, page.blank_rects, page.phrase_ends[-1]])
	runner.assert_true(bad.is_empty(), "blanks and lines fit on every page " + str(bad.slice(0, 3)))

func _test_pick_up(runner: Node, harness: Harness) -> void:
	var board = harness.board()
	var clip = str(harness.rules().choices()[1].clip)
	harness.pick_up(1)
	runner.assert_true(harness.rules().carried() == 1 and board.list_actors[1].drawn_cels.is_empty(), "the word leaves the list")
	runner.assert_true(clip == "" or harness.playing_keys() == [clip], "its sound plays " + str(harness.playing_keys()))
	runner.assert_true(harness.module.cursors.is_hidden or not harness.module.cursors._is_active_platform(), "the cursor is hidden")
	harness.move_to(Vector2i(300, 200))
	runner.assert_true(board.carried_actor.base_position == Vector2i(300, 200) - board.pictures[1].get_size() / 2 and harness.screen().state == WAITING, "it follows the pointer")
	harness.click_at(Vector2i(100, 221))
	harness.click_at(Vector2i(board.list_position(1).x + 4, board.list_position(1).y + 1))
	runner.assert_true(harness.rules().carried() == 0, "the upper word wins an overlap row")

func _test_put_back(runner: Node, harness: Harness) -> void:
	harness.pick_up(2)
	for point in [Vector2i(450, 310), EMPTY_POINT]:
		harness.click_at(point)
		runner.assert_true(harness.rules().carried() == 2 and harness.screen().state == WAITING, "nothing happens at " + str(point))
	harness.finish_voices()
	harness.click_at(Vector2i(140, 340))
	runner.assert_true(harness.rules().carried() == NOTHING and harness.playing_keys() == ["14653"] and not harness.board().list_actors[2].drawn_cels.is_empty(), "the list takes it back")
	harness.place(0)
	harness.speak_until(WAITING)
	harness.pick_up(harness.word_for(1, "X"))
	var carried = harness.rules().carried()
	harness.click_at(harness.blank_point(0))
	runner.assert_true(harness.rules().carried() == carried and harness.screen().state == WAITING, "a filled blank refuses")

func _test_wrong(runner: Node, harness: Harness) -> void:
	var letter = "C" if harness.word_for(0, "C") != NOTHING else "S"
	var word = harness.word_for(0, letter)
	harness.pick_up(word)
	harness.finish_voices()
	harness.step()
	harness.click_at(harness.blank_point(0))
	var board = harness.board()
	runner.assert_true(harness.screen().state == TALKING and harness.playing_keys().has("14652"), "the drop sound")
	runner.assert_true(board.blank_actors[0].base_position == board.blank_word_position(0, word) and harness.rules().placed(0) == word, "the word stands in the blank")
	runner.assert_true(harness.screen().talk.requested.has("10521"), "the wrong speech " + str(harness.screen().talk.requested))
	harness.speak_until(WAITING)
	runner.assert_true(harness.rules().placed(0) == NOTHING and harness.rules().is_listed(word), "it goes back after the speech")
	harness.place(0, letter)
	harness.click_at(EMPTY_POINT)
	runner.assert_true(harness.screen().state == WAITING and harness.rules().placed(0) == NOTHING and harness.screen().talk.requested.is_empty(), "a cut returns it at once")

func _test_right(runner: Node, harness: Harness) -> void:
	var word = harness.place(0)
	var praise: Array = harness.screen()._table.praise
	runner.assert_true(harness.screen().state == TALKING and harness.screen().talk.requested.any(func(clip): return praise.has(clip)), "praise")
	runner.assert_true(harness.speak_until(WAITING) and harness.rules().placed(0) == word, "the right word stays")
	harness.finish_voices()
	harness.click_at(harness.blank_point(0))
	runner.assert_true(harness.rules().carried() == word and harness.rules().placed(0) == NOTHING and harness.playing_keys() == ["14653"], "taken out without a voice")

func _test_cut_to_word(runner: Node, harness: Harness) -> void:
	var wrong = harness.place(0, "C" if harness.word_for(0, "C") != NOTHING else "S")
	harness.click_at(harness.word_point(wrong))
	runner.assert_true(harness.screen().state == WAITING and harness.rules().placed(0) == NOTHING, "the cut returns the wrong word")
	runner.assert_true(harness.rules().carried() == wrong, "and the click picks it up")

func _test_phrases(runner: Node, harness: Harness) -> void:
	var page = harness.page()
	var rules = harness.rules()
	var plain = page.image.get_data()
	for phrase in rules.phrases().size():
		harness.click_at(harness.phrase_point(phrase))
		runner.assert_true(harness.screen().state == ONE_PHRASE and page.highlighted == phrase, "phrase " + str(phrase) + " is highlighted, got " + str(page.highlighted))
		runner.assert_true(harness.screen().talk.requested == rules.phrase_clips(phrase) and page.image.get_data() != plain, "its clips")
		harness.speak_until(WAITING)
		runner.assert_true(page.highlighted == NOTHING and page.image.get_data() == plain, "the highlight goes away")
	for phrase in rules.phrases().size() - 1:
		var end = page.phrase_ends[phrase]
		if end.x < 450 and page.phrase_ends[phrase + 1].y > end.y:
			harness.click_at(Vector2i(452, end.y - 7))
			runner.assert_true(page.highlighted == phrase + 1, "right of a line belongs to the next phrase")
			harness.click_at(EMPTY_POINT)
			runner.assert_true(page.highlighted == NOTHING and harness.screen().state == WAITING, "a cut removes the highlight")
	var last = page.phrase_ends[-1]
	harness.click_at(Vector2i(225, last.y + 8))
	runner.assert_true(harness.screen().state == WAITING, "nothing below the last line")

func _test_reading_and_turn(runner: Node, harness: Harness) -> void:
	harness.complete_page()
	var screen = harness.screen()
	var rules = harness.rules()
	var expected: Array = []
	for phrase in rules.phrases().size():
		expected.append_array(rules.phrase_clips(phrase))
	runner.assert_true(screen.state == TALKING and screen.talk.requested.slice(screen.talk.requested.size() - expected.size()) == expected, "praise then the whole page")
	var highlights: Array = []
	var phrase_count = rules.phrases().size()
	for ii in TICK_LIMIT:
		if screen.state == TURNING:
			break
		if highlights.is_empty() or highlights[-1] != harness.page().highlighted:
			highlights.append(harness.page().highlighted)
		harness.speak_step()
	highlights.erase(NOTHING)
	runner.assert_true(highlights == range(phrase_count), "highlights in order " + str(highlights))
	runner.assert_true(screen.state == TURNING and rules.page() == 1 and harness.playing_keys() == ["14649"], "the page turns " + str(harness.playing_keys()))
	var ticks = 0
	var flap_frames: Array = []
	var old_list: TlcActor = harness.board().list_actors[0]
	var list_changed_at = -1
	var second_part = Rect2i(318 - harness.page().origin.x, 26 - harness.page().origin.y, 54, 34)
	var old_part = harness.page().image.get_region(second_part).get_data()
	var uncovered_at = -1
	while screen.state == TURNING and ticks < 20:
		var flap = screen.page_turn.flap
		if flap.is_active():
			flap_frames.append(flap.drawn_cels[0].cel)
		harness.click_at(harness.word_point(0))
		runner.assert_true(rules.carried() == NOTHING, "presses are ignored during the turn")
		harness.step()
		ticks += 1
		if uncovered_at < 0 and harness.page().image.get_region(second_part).get_data() != old_part:
			uncovered_at = ticks
		if list_changed_at < 0 and harness.board().list_actors[0] != old_list:
			list_changed_at = ticks
	runner.assert_true(uncovered_at == 2, "the second step uncovers the second part of the page " + str(uncovered_at))
	runner.assert_true(ticks == TURN_TICKS and flap_frames == range(6), "seven ticks, flap frames " + str([ticks, flap_frames]))
	runner.assert_true(screen.state == WAITING and harness.board().list_actors.size() == rules.choices().size() and list_changed_at == 5, "the new list from step 5 " + str(list_changed_at))
	runner.assert_true(screen.talk.requested.is_empty() and harness.page().image.get_data() == harness.page().render(NOTHING).get_data(), "the new page without a voice")

func _test_cut_reading(runner: Node, harness: Harness) -> void:
	harness.complete_page()
	harness.click_at(harness.word_point(0))
	runner.assert_true(harness.screen().state == TURNING and harness.rules().carried() == NOTHING, "a cut turns the page")
	harness.step(TURN_TICKS)
	runner.assert_true(harness.screen().state == WAITING and harness.rules().carried() == NOTHING and harness.rules().page() == 1, "and the click does nothing else")

func _test_cursors(runner: Node, harness: Harness) -> void:
	var screen = harness.screen()
	var expected = [[Vector2i(40, 130), 3], [Vector2i(560, 300), 3], [Vector2i(300, 120), 2], [harness.word_point(0), 3], [Vector2i(145, 345), 2], [Vector2i(100, 450), 8], [Vector2i(600, 450), 3], [EMPTY_POINT, 2]]
	for entry in expected:
		runner.assert_true(screen.cursor_at(entry[0]) == entry[1], "cursor at " + str(entry))
	harness.place(0)
	runner.assert_true(screen.cursor_at(Vector2i(560, 300)) == 2 and screen.cursor_at(Vector2i(100, 450)) == 8, "talking cursors")
	harness.speak_until(WAITING)
	runner.assert_true(screen.cursor_at(harness.blank_point(0)) == 3, "a filled blank points")

func _test_owl(runner: Node, harness: Harness) -> void:
	harness.click_at(Vector2i(560, 440))
	runner.assert_true(harness.screen().state == TALKING and harness.screen().talk.requested == ["1508", "10511", "10512", "1509"], "the explanation " + str(harness.screen().talk.requested))
	runner.assert_true(harness.speak_until(WAITING) and harness.screen().talk.owl.pose == 0, "then waiting")
	harness.pick_up(0)
	harness.click_at(Vector2i(560, 300))
	runner.assert_true(harness.screen().state == TALKING and harness.rules().carried() == 0, "a carried word stays carried")

func _test_rounds(runner: Node, harness: Harness) -> void:
	var stories: Array = []
	for round_number in 6:
		var story = harness.rules().story()
		stories.append(story)
		for page_number in 4:
			harness.complete_page()
			harness.click_at(EMPTY_POINT)
			if page_number == 3:
				runner.assert_true(harness.module.session.rounds(SCREEN_NAME) == round_number + 1 and harness.rules().story() != story, "the round counts at the start of the turn")
			harness.step(TURN_TICKS)
		runner.assert_true(harness.speak_until(WAITING), "the reward ends")
		var level = 1 if round_number + 1 < 2 else (2 if round_number + 1 < 6 else 3)
		runner.assert_true(harness.module.session.level(SCREEN_NAME) == level and harness.rules()._level == level, "level after " + str(round_number + 1))
	var session = RrfSession.load_from(SAVE_DIRECTORY, harness.module.session.clock_table)
	session.sign_in(PLAYER_NAME)
	runner.assert_true(session.rounds(SCREEN_NAME) == 6, "the rounds are saved")
	runner.assert_true(not harness.loops(), "no loop plays")

func _test_exits(runner: Node, harness: Harness) -> void:
	for way in ["strip", "escape", "back"]:
		for stage_name in ["waiting", "talking", "phrase", "reading"]:
			harness.arrive()
			match stage_name:
				"talking":
					harness.click_at(Vector2i(560, 300))
				"phrase":
					harness.click_at(harness.phrase_point(0))
				"reading":
					harness.complete_page()
			match way:
				"strip":
					harness.click_at(Vector2i(100, 450))
				"escape":
					harness.press(KEY_ESCAPE)
				"back":
					harness.module.handle_back()
			harness.step(TURN_TICKS + CHANGE_TICKS)
			var place = harness.module.flow.base_screen() as RrfInsideScreen
			runner.assert_true(place != null and place.greeting == RrfInsideTalk.Greeting.RETURN, way + " from " + stage_name + " returns to the treehouse")
			runner.assert_true(not harness.playing_keys().has("14649"), "no page sound is left")

func _test_board(runner: Node, harness: Harness) -> void:
	harness.complete_page()
	harness.ctrl_p()
	runner.assert_true(harness.screen().state == TURNING and harness.module.flow.overlays().is_empty(), "the cut reading turns first")
	harness.step(TURN_TICKS + CHANGE_TICKS)
	runner.assert_true(harness.module.flow.top_screen() is RrfOptionsBoard, "then the board opens")
