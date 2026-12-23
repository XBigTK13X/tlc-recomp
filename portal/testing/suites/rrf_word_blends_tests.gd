extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrf_word_blends/"
const PACK_PATH = "res://retail/rrf.tlczip"
const SEED = 11
const PLAYER_NAME = "Amy"
const SCREEN_NAME = "word_blends"
const TICK_LIMIT = 800
const CHANGE_TICKS = 2
const EMPTY_POINT = Vector2i(120, 10)
const RIGHT_EDGE = 628
const COMING_UP = RrfWordBlendsScreen.State.COMING_UP
const ASKING = RrfWordBlendsScreen.State.ASKING
const WAITING = RrfWordBlendsScreen.State.WAITING
const EXPLAINING = RrfWordBlendsScreen.State.EXPLAINING
const RIGHT = RrfWordBlendsScreen.State.RIGHT
const WRONG = RrfWordBlendsScreen.State.WRONG
const GOING_DOWN = RrfWordBlendsScreen.State.GOING_DOWN

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule
	var heard: Array = []
	var looped = false
	var _playing: Array = []

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrfWordBlendsScreen:
		return module.flow.base_screen() as RrfWordBlendsScreen

	func rules() -> RrfWordBlendsRules:
		return screen().rules

	func board() -> RrfWordBlendsBoard:
		return screen().board

	func table() -> Dictionary:
		return module.words().table(RrfAssets.TABLE_WORD_BLENDS)

	func arrive(is_greeting_cut: bool = true) -> void:
		heard.clear()
		module.replace_screen(SCREEN_NAME)
		step(CHANGE_TICKS)
		if is_greeting_cut:
			press(KEY_SPACE)

	func playing_keys() -> Array:
		return host.sound_pool._voices.filter(func(voice): return voice != null).map(func(voice): return voice.key)

	func listen() -> void:
		var playing = playing_keys()
		for key in playing:
			if not _playing.has(key):
				heard.append(key)
		_playing = playing
		looped = looped or host.sound_pool._voices.any(func(voice): return voice != null and voice.stream.loop_mode != AudioStreamWAV.LOOP_DISABLED)

	func tick() -> void:
		step()
		listen()

	func speak_step() -> void:
		finish_voices()
		_playing = []
		tick()

	func speak_until(condition: Callable) -> bool:
		for ii in TICK_LIMIT:
			if condition.call():
				return true
			speak_step()
		return false

	func reach(state: int) -> bool:
		return speak_until(func(): return screen().state == state)

	func wait() -> bool:
		return reach(WAITING)

	func spot_point(spot_name: String) -> Vector2i:
		return screen().hotspots.spot_rect(spot_name).get_center()

	func click_spot(spot_name: String) -> void:
		click(Vector2(spot_point(spot_name)))
		listen()

	func click_place(place: int) -> void:
		click_spot("place_%d" % place)

	func wrong_place() -> int:
		return range(RrfWordBlendsRules.PLACE_COUNT).filter(func(place): return place != rules().answer_place() and rules().is_open(place))[0]

	func answer_right() -> bool:
		if not wait():
			return false
		click_place(rules().answer_place())
		return reach(GOING_DOWN) and wait()

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	for test_name in [
		"_test_layout", "_test_coming_up", "_test_carry", "_test_wrong", "_test_right", "_test_locked", "_test_hint_and_explanation",
		"_test_rounds", "_test_cursors", "_test_letters", "_test_exits",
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
	var talk = screen.talk
	runner.assert_true(talk.owl.pose == 0 and talk.helper.pose == 0, "the owl and the helper rest")
	runner.assert_true(talk.owl.part_actors[0].layer == screen.layer_base + RrfAssets.WORD_BLENDS_OWL_LAYER and talk.helper.part_actors[0].layer == screen.layer_base + RrfAssets.WORD_BLENDS_HELPER_LAYER, "the characters stand on their layers")
	var board = harness.board()
	var full = RrfWordBlendsBoard.SLIDE_DEPTH
	runner.assert_true(screen.state == COMING_UP and board.offset >= full - RrfAssets.WORD_BLENDS_SLIDE_STEP and board.bar.base_position.y == board.offset, "the bar starts below")
	runner.assert_true(board.places[0].base_position.y == board.offset and board.figure_at(0).part_actors[0].base_position.y == board.offset, "what stands on it starts below")

func _test_coming_up(runner: Node, harness: Harness) -> void:
	var screen = harness.screen()
	var board = harness.board()
	var offsets: Array = [board.offset]
	harness.listen()
	for ii in TICK_LIMIT:
		if screen.state != COMING_UP:
			break
		harness.click_place(0)
		harness.press(KEY_SPACE)
		harness.tick()
		offsets.append(board.offset)
	var steps = range(offsets.size() - 1).map(func(index): return offsets[index] - offsets[index + 1])
	runner.assert_true(steps.all(func(size): return size == RrfAssets.WORD_BLENDS_SLIDE_STEP) and board.offset == 0 and steps.size() >= RrfAssets.WORD_BLENDS_SLIDE_STEPS - CHANGE_TICKS, "the bar rises in even steps")
	runner.assert_true(harness.heard.has(str(harness.table().up_sound)) and harness.rules().chosen() == RrfWordBlendsRules.NOTHING, "it rises with its sound and no click")
	runner.assert_true(screen.state == ASKING and screen.talk.requested == [str(harness.table().questions[0]), str(harness.rules().word().clip)], "the question and the word follow")
	runner.assert_true(harness.wait() and screen.talk.owl.pose == 0 and screen.letters.actors.is_empty(), "then the screen waits without letters")
	for place in RrfWordBlendsRules.PLACE_COUNT:
		var figure = board.figures[harness.rules().blend_at(place)]
		runner.assert_true(figure.pose == place and figure.part_actors[0].visible, "figure %d matches its blend" % place)
	runner.assert_true(board.figures.filter(func(figure): return figure.pose != RrfCharacter.NO_POSE).size() == RrfWordBlendsRules.PLACE_COUNT, "only three figures show")

func _test_carry(runner: Node, harness: Harness) -> void:
	harness.wait()
	var screen = harness.screen()
	var carry_sound = str(harness.table().carry_sound)
	var place = harness.rules().answer_place()
	var figure = harness.board().figure_at(place)
	harness.heard.clear()
	harness.click_place(place)
	var spelled: String = harness.rules().word().before + harness.table().blends[harness.rules().blend_at(place)].blend + harness.rules().word().after
	runner.assert_true(screen.state == RIGHT and harness.heard.has(str(harness.table().click_sound)) and screen.letters.spelled == spelled, "a click shows the word")
	var letters = screen.letters.actors
	var blend_count = letters.filter(func(actor): return actor.sheet.key == RrfAssets.WORD_BLENDS_BLEND_LETTER_SHEET).size()
	runner.assert_true(blend_count == 2 and letters[0].drawn_cels[0].position.x == RrfAssets.WORD_BLENDS_LETTERS_LEFT, "two letters are the blend, from the left edge")
	runner.assert_true(screen.talk.requested[0] == str(harness.table().turns[place]), "the helper turns to the place")
	var is_taken = false
	for ii in TICK_LIMIT:
		if screen.talk.carry.step_index >= 0:
			is_taken = not harness.board().places[place].is_active()
			break
		harness.speak_step()
	runner.assert_true(is_taken, "the place vanishes at the first step")
	for ii in TICK_LIMIT:
		if screen.talk.carry.step_index >= 6:
			break
		harness.tick()
	var choice = str(harness.rules().resolve([["helper", RrfWordBlendsRules.CHOICE_MARK]])[0][1])
	runner.assert_true(figure.pose == RrfAssets.WORD_BLENDS_HELD_POSE and harness.heard.count(carry_sound) == 1, "the helper holds the figure")
	runner.assert_true(harness.playing_keys().has(carry_sound) and not harness.playing_keys().has(choice), "the word waits for the sound")
	harness.speak_step()
	runner.assert_true(harness.playing_keys().has(choice), "then the helper says it")

func _test_wrong(runner: Node, harness: Harness) -> void:
	harness.wait()
	var screen = harness.screen()
	var place = harness.wrong_place()
	var figure = harness.board().figure_at(place)
	var word = str(harness.rules().word().clip)
	harness.heard.clear()
	harness.click_place(place)
	runner.assert_true(screen.state == WRONG and screen.talk.requested.has(word) and screen.talk.requested.size() >= 5, "the owl answers and repeats the word")
	runner.assert_true(harness.wait() and harness.heard.has(str(harness.table().wrong_action.sound)) and harness.heard.has(word), "the wrong action ends in waiting")
	runner.assert_true(screen.letters.actors.is_empty() and figure.pose == RrfCharacter.NO_POSE and not harness.board().places[place].is_active(), "the letters are gone and the place is empty")
	runner.assert_true(screen.cursor_at(harness.spot_point("place_%d" % place)) == RrfAssets.CursorNumber.ARROW, "the empty place shows the arrow")
	harness.click_place(place)
	runner.assert_true(screen.state == WAITING and harness.rules().chosen() == RrfWordBlendsRules.NOTHING, "a click there does nothing")

func _test_right(runner: Node, harness: Harness) -> void:
	harness.wait()
	var screen = harness.screen()
	var word = harness.rules().word()
	harness.heard.clear()
	harness.click_place(harness.rules().answer_place())
	var second: Array = harness.table().praise.second
	runner.assert_true(second.has(screen.talk.requested[-1]), "the second praise ends the lines")
	var is_counted = false
	for ii in TICK_LIMIT:
		if screen.talk.carry.step_index == 20:
			is_counted = true
		if screen.state == GOING_DOWN:
			break
		harness.speak_step()
	runner.assert_true(is_counted and harness.heard.has(str(harness.table().right_action.sound)), "the right action runs its steps")
	runner.assert_true(screen.state == GOING_DOWN and screen.letters.actors.is_empty() and harness.heard.has(str(harness.table().down_sound)), "the bar goes down")
	runner.assert_true(harness.reach(COMING_UP) and harness.rules().question() == 1 and not is_same(harness.rules().word(), word), "a new word comes up")

func _test_locked(runner: Node, harness: Harness) -> void:
	harness.reach(ASKING)
	var screen = harness.screen()
	var asked = screen.talk.requested.duplicate()
	for spot_name in ["owl", "helper", "place_0", "progress"]:
		harness.click_spot(spot_name)
	harness.click(Vector2(EMPTY_POINT))
	harness.press(KEY_SPACE)
	runner.assert_true(screen.state == ASKING and screen.talk.requested == asked and harness.module.flow.overlays().is_empty(), "nothing cuts the question")
	harness.wait()
	harness.click_place(harness.wrong_place())
	var said = screen.talk.requested.duplicate()
	for spot_name in ["owl", "helper", "place_0", "place_1", "place_2"]:
		harness.click_spot(spot_name)
	harness.click(Vector2(EMPTY_POINT))
	harness.press(KEY_SPACE)
	runner.assert_true(screen.state == WRONG and screen.talk.requested == said, "nothing cuts a verdict")

func _test_hint_and_explanation(runner: Node, harness: Harness) -> void:
	harness.wait()
	var screen = harness.screen()
	var word = str(harness.rules().word().clip)
	harness.click_spot("owl")
	var hint = harness.rules().resolve(harness.table().hints[0]).map(func(line): return str(line[1]))
	runner.assert_true(screen.state == EXPLAINING and screen.talk.requested == hint and hint.has(word), "the owl hints and says the word")
	harness.press(KEY_SPACE)
	runner.assert_true(screen.state == WAITING and not screen.talk.is_speaking() and screen.talk.owl.pose == 0, "a key cuts the hint")
	harness.click_spot("helper")
	var explanations = harness.table().explanations[0].map(func(speech): return speech.map(func(line): return str(line[1])))
	runner.assert_true(screen.state == EXPLAINING and explanations.has(screen.talk.requested), "the helper explains the level")
	harness.click(Vector2(EMPTY_POINT))
	runner.assert_true(screen.state == WAITING and not screen.talk.is_speaking(), "the background cuts it")
	harness.click_spot("helper")
	harness.click_place(harness.rules().answer_place())
	runner.assert_true(screen.state == RIGHT, "a cutting click on a place answers")

func _test_rounds(runner: Node, harness: Harness) -> void:
	var questions: Array = []
	for round_number in [0, 1, 2]:
		for ii in RrfAssets.WORD_BLENDS_WORDS_PER_ROUND:
			if not harness.wait():
				break
			if round_number == 0:
				questions.append(harness.rules().question())
			harness.answer_right()
		var rounds = harness.module.session.rounds(SCREEN_NAME)
		runner.assert_true(rounds == round_number + 1, "four right answers count a round")
		var level = harness.module.session.level(SCREEN_NAME)
		var groups: Array = harness.table().words[level - 1]
		runner.assert_true(level == [2, 2, 3][round_number] and groups.any(func(words): return words.has(harness.rules().word())), "the words come from level %d" % level)
	runner.assert_true(questions == [0, 1, 2, 3], "four questions are asked in order")
	runner.assert_true(harness.table().questions.size() == 4 and harness.table().questions.all(func(clip): return harness.table().questions.count(clip) == 1), "each question has its own clip")
	var reloaded = RrfSession.load_from(SAVE_DIRECTORY, harness.module.session.clock_table)
	reloaded.sign_in(PLAYER_NAME)
	runner.assert_true(reloaded.rounds(SCREEN_NAME) == 3, "the rounds are saved")
	runner.assert_true(not harness.looped, "no sound loops")

func _test_cursors(runner: Node, harness: Harness) -> void:
	var screen = harness.screen()
	var exit_point = Vector2i(320, 450)
	runner.assert_true(screen.cursor_at(exit_point) == RrfAssets.CLOCK_EXIT_CURSOR and screen.cursor_at(harness.spot_point("owl")) == RrfAssets.CursorNumber.ARROW, "the arrow shows while the bar moves")
	harness.wait()
	for spot_name in ["progress", "owl", "helper", "place_0", "place_1", "place_2"]:
		runner.assert_true(screen.cursor_at(harness.spot_point(spot_name)) == RrfAssets.CursorNumber.POINTING, spot_name + " points")
	runner.assert_true(screen.cursor_at(EMPTY_POINT) == RrfAssets.CursorNumber.ARROW and screen.cursor_at(exit_point) == RrfAssets.CLOCK_EXIT_CURSOR, "the background and the strip have their cursors")
	var blinked = {}
	for ii in TICK_LIMIT:
		harness.step()
		for character in [screen.talk.owl, screen.talk.helper]:
			if character.shown_frames.has(RrfCharacter.BLINK_FRAME) and character.shown_frames[-1] == RrfCharacter.BLINK_FRAME:
				blinked[character] = true
		if blinked.size() == 2:
			break
	runner.assert_true(blinked.size() == 2, "both characters blink while waiting")

func _test_letters(runner: Node, harness: Harness) -> void:
	var screen = harness.screen()
	var blends: Array = harness.table().blends
	var outside: Array = []
	for groups in harness.table().words:
		for words in groups:
			for word in words:
				for choice in word.choices:
					var spelled: Array[Dictionary] = []
					for letter in str(word.before) + str(blends[int(choice.blend)].blend) + str(word.after):
						spelled.append({"letter": letter, "is_blend": spelled.size() >= str(word.before).length() and spelled.size() < str(word.before).length() + 2})
					screen.letters.show_letters(spelled)
					for actor in screen.letters.actors:
						var cel = actor.drawn_cels[0] if not actor.drawn_cels.is_empty() else {}
						if cel.is_empty() or cel.position.x + actor.sheet.cel_size(cel.cel).x > RIGHT_EDGE or cel.position.y < 0:
							outside.append(screen.letters.spelled)
	runner.assert_true(outside.is_empty(), "every word stays on the screen: " + str(outside.slice(0, 3)))

func _test_exits(runner: Node, harness: Harness) -> void:
	var ways = {
		"waiting": func(): return harness.wait(),
		"asking": func(): return harness.reach(ASKING),
		"slide": func(): return harness.screen().state == COMING_UP,
		"verdict": func():
			harness.wait()
			harness.click_place(harness.wrong_place())
			return harness.screen().state == WRONG,
		"carry": func():
			harness.wait()
			harness.click_place(harness.rules().answer_place())
			return harness.speak_until(func(): return harness.screen().talk.carry.step_index >= 2),
	}
	var leaves = [
		func(): harness.click_spot("exit"),
		func(): harness.press(KEY_ESCAPE),
		func(): harness.module.handle_back(),
	]
	for way in ways:
		for leave in leaves:
			harness.arrive()
			runner.assert_true(ways[way].call(), way + " is reached")
			var own = harness.screen().talk.requested.duplicate() + [str(harness.table().up_sound), str(harness.table().carry_sound)]
			leave.call()
			harness.step(CHANGE_TICKS)
			var is_left = harness.module.current_screen == "treehouse" and not harness.playing_keys().any(func(key): return own.has(key))
			runner.assert_true(is_left and (harness.module.flow.base_screen() as RrfInsideScreen).state == RrfInsideScreen.State.GREETING, way + " leaves to the return greeting")
