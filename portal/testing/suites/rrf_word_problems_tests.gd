extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const State = RrfWordProblemsScreen.State

const SAVE_DIRECTORY = "user://test_rrf_word_problems/"
const PACK_PATH = "res://retail/rrf.tlczip"
const PLAYER_NAME = "Amy"
const SCREEN_NAME = "word_problems"
const SEED = 41
const TICK_LIMIT = 800
const CHANGE_TICKS = 3
const HIDDEN = -1
const DEALS_PER_SHAPE = 40

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrfWordProblemsScreen:
		return module.flow.base_screen() as RrfWordProblemsScreen

	func state() -> RrfWordProblemsScreen.State:
		return screen().state

	func rules() -> RrfWordProblemsRules:
		return screen().rules

	func problem() -> RrfWordProblemsProblem:
		return screen().rules.problem()

	func board() -> RrfWordProblemsBoard:
		return screen().board

	func clipboard() -> RrfWordProblemsClipboard:
		return screen().clipboard

	func talk() -> RrfWordProblemsTalk:
		return screen().talk

	func playing_keys() -> Array:
		return host.sound_pool._voices.filter(func(voice): return voice != null).map(func(voice): return voice.key)

	func speak_step() -> void:
		finish_voices()
		step()

	func speak_until(condition: Callable) -> bool:
		for ii in TICK_LIMIT:
			if condition.call():
				return true
			speak_step()
		return false

	func wait() -> bool:
		return speak_until(func(): return state() == State.WAITING)

	func arrive() -> bool:
		module.replace_screen(SCREEN_NAME)
		step(CHANGE_TICKS)
		return wait()

	func key(keycode: Key) -> void:
		module.flow.handle_input(EngineTestSupport.key_press(keycode))

	func type(number: int) -> void:
		for character in str(number):
			key(KEY_0 + int(character))

	func point_of(spot: String) -> Vector2:
		return Vector2(screen().hotspots.spot_rect(spot).get_center())

	func click_spot(spot: String) -> void:
		click(point_of(spot))

	func digits(slot: int) -> int:
		var value = 0
		for ii in 2:
			var frame = clipboard().digit_frames[slot * 2 + ii]
			if frame == 10:
				return HIDDEN - 1
			if frame != HIDDEN:
				value = value * 10 + frame
			elif ii == 0:
				return HIDDEN
		return value

	func answer_box() -> int:
		return digits(3)

	func has_question_mark() -> bool:
		return clipboard().digit_frames[6] == 10

	func ringed_things() -> int:
		return range(board().thing_count()).filter(func(thing): return board().is_ringed(thing)).size()

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	for test_name in [
		"_test_layout", "_test_telling", "_test_things", "_test_reveals", "_test_entry", "_test_hand_in",
		"_test_wrong", "_test_right", "_test_story_again", "_test_cursors", "_test_exits", "_test_levels",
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
	return harness

func _enter(harness: Harness) -> void:
	harness.module.replace_screen(SCREEN_NAME)
	harness.step(CHANGE_TICKS)
	harness.key(KEY_SPACE)

func _test_layout(runner: Node, harness: Harness) -> void:
	harness.module.replace_screen(SCREEN_NAME)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.clipboard().sheet_key == RrfAssets.WORD_PROBLEMS_TWO_SHEET and harness.clipboard().sign_actor.drawn_cels.is_empty(), "no sign before the first story")
	harness.key(KEY_SPACE)
	var screen = harness.screen()
	var board = harness.board()
	var stage = screen.stage
	runner.assert_true(stage.palette_key == RrfAssets.WORD_PROBLEMS_PALETTE and stage.background_key == RrfAssets.WORD_PROBLEMS_BACKGROUND, "palette and picture")
	runner.assert_true(board.parked_frames == [0, 1, 2], "three parked boards")
	runner.assert_true([board.parked[0].layer, board.parked[1].layer, board.parked[2].layer] == [screen.layer_base + 4, screen.layer_base + 2, screen.layer_base], "parked layers")
	runner.assert_true(harness.clipboard().sheet_actor.layer == screen.layer_base + RrfAssets.WORD_PROBLEMS_SHEET_LAYER, "clipboard layer")
	runner.assert_true(harness.clipboard().button_frames == {"done": 0, "down": 0, "up": 0}, "three buttons at rest")
	runner.assert_true(harness.clipboard().digit_frames.count(HIDDEN) == 8 and not board.things_shown, "no digits or things")
	runner.assert_true(harness.talk().rabbit.shown_frames.count(HIDDEN) == harness.talk().rabbit.shown_frames.size(), "no rabbit")
	runner.assert_true(harness.talk().cub.pose == 0 and harness.talk().papa.pose == 0, "cub in the middle and Papa at rest")

func _test_telling(runner: Node, harness: Harness) -> void:
	_enter(harness)
	var clipboard = harness.clipboard()
	for ii in 2:
		var problem = harness.problem()
		var is_three = problem.amounts.size() == 3
		var sheet = RrfAssets.WORD_PROBLEMS_THREE_SHEET if is_three else RrfAssets.WORD_PROBLEMS_TWO_SHEET
		var sign = HIDDEN if is_three else (1 if problem.takes_away else 0)
		runner.assert_true(clipboard.sheet_key == sheet and clipboard.sign_frame == sign, "form and sign by the problem")
		var sounded = harness.speak_until(func(): return harness.playing_keys().has(RrfAssets.WORD_PROBLEMS_BOARD_IN_SOUND))
		runner.assert_true(sounded, "the board rolls in with its sound")
		harness.speak_until(func(): return harness.board().things_shown)
		var actor: TlcActor = harness.board().boards[harness.board().index]
		var edges: Array = []
		var lowest = 640
		for tick in 20:
			if harness.board().rolled_in:
				break
			var drawn: Dictionary = actor.drawn_cels[0]
			edges.append(drawn.position.x + actor.sheet.cel_size(drawn.cel).x)
			for child in actor.get_children():
				if child.visible:
					lowest = mini(lowest, int(child.position.x))
			harness.key(KEY_ENTER)
			harness.key(KEY_UP)
			harness.type(3)
			harness.click_spot("up")
			harness.click_spot("cub")
			harness.speak_step()
		var expected: Array = harness.screen()._table.roll_in_edges.slice(6, 16).map(func(edge): return int(edge))
		runner.assert_true(edges == expected, "right edges of the roll " + str(edges))
		runner.assert_true(lowest >= RrfAssets.WORD_PROBLEMS_CLIP_LEFT and actor.left_edge == RrfAssets.WORD_PROBLEMS_CLIP_LEFT, "never drawn left of the edge " + str(lowest))
		runner.assert_true(harness.state() == State.TELLING and harness.rules().entry() == 0, "only the strip works while telling")
		harness.wait()
		harness.type(problem.answer)
		harness.key(KEY_ENTER)
		harness.speak_until(func(): return harness.state() == State.TELLING)

func _test_things(runner: Node, harness: Harness) -> void:
	harness.arrive()
	for round_index in 3:
		var board = harness.board()
		var problem = harness.problem()
		var thing = 0
		var matches = true
		for group in harness.rules().groups():
			for ii in group.count:
				var cell = Vector2i(thing % 5, thing / 5)
				var place = Vector2i(6, 0) + Vector2i(4, 2) * problem.board + cell * 57
				var drawn: Array = board.things[thing].drawn_cels
				var sheet_event = board.things[thing].sheet.frame_front_cel(0, problem.kind * 4 + group.color)
				matches = matches and drawn.size() == 1 and drawn[0].cel == sheet_event.code and board.thing_position(thing) == place
				matches = matches and drawn[0].position == place + Vector2i(sheet_event.offset_x, sheet_event.offset_y)
				thing += 1
		runner.assert_true(matches and thing == board.thing_count(), "things match the groups on board " + str(problem.board))
		runner.assert_true(range(thing, 20).all(func(spare): return board.things[spare].drawn_cels.is_empty()), "no other things")
		harness.type(problem.answer)
		harness.key(KEY_ENTER)
		harness.wait()

func _test_reveals(runner: Node, harness: Harness) -> void:
	for round_index in 4:
		if round_index == 0:
			_enter(harness)
		var problem = harness.problem()
		var clipboard = harness.clipboard()
		var reveals: Array = []
		for ii in problem.amounts.size():
			harness.speak_until(func(): return clipboard.digit_frames[ii * 2] != HIDDEN)
			reveals.append(harness.digits(ii) == problem.amounts[ii] and clipboard.digit_sheets[ii * 2] == RrfAssets.WORD_PROBLEMS_DIGIT_SHEETS[problem.colors[ii]])
			var expected = 0
			for group in harness.rules().ringed(ii):
				expected += harness.rules().groups()[group].count
			reveals.append(harness.ringed_things() == expected and expected > 0)
			var first: TlcActor = clipboard.digits[ii * 2]
			var width = first.sheet.cel_size(first.drawn_cels[0].cel).x
			if problem.amounts[ii] >= 10:
				width += first.sheet.cel_size(clipboard.digits[ii * 2 + 1].drawn_cels[0].cel).x
			reveals.append(first.base_position.x == clipboard.amount_place(ii) - width / 2)
		runner.assert_true(not reveals.has(false), "reveals show digits and rings " + str(reveals))
		harness.wait()
		runner.assert_true(harness.ringed_things() == 0 and harness.has_question_mark() and harness.state() == State.WAITING, "no rings and a question mark")
		harness.type(problem.answer)
		harness.key(KEY_ENTER)
		harness.speak_until(func(): return harness.state() == State.TELLING)

func _test_entry(runner: Node, harness: Harness) -> void:
	harness.arrive()
	harness.click_spot("up")
	runner.assert_true(harness.answer_box() == 1 and harness.playing_keys().has(RrfAssets.WORD_PROBLEMS_UP_SOUND), "up counts and sounds")
	runner.assert_true(harness.clipboard().button_frames.up == 1, "up is pressed")
	harness.step()
	runner.assert_true(harness.clipboard().button_frames.up == 1, "a press just before a tick is seen")
	harness.step()
	runner.assert_true(harness.clipboard().button_frames.up == 0, "and rests after two ticks")
	harness.key(KEY_DOWN)
	runner.assert_true(harness.answer_box() == 19 and harness.playing_keys().has(RrfAssets.WORD_PROBLEMS_DOWN_SOUND), "down wraps to 19")
	harness.key(KEY_BACKSPACE)
	runner.assert_true(harness.answer_box() == 1, "backspace leaves 1")
	harness.type(5)
	runner.assert_true(harness.answer_box() == 15, "a digit after 1")
	harness.key(KEY_BACKSPACE)
	harness.key(KEY_BACKSPACE)
	runner.assert_true(harness.has_question_mark(), "empty is a question mark")
	harness.key(KEY_UP)
	runner.assert_true(harness.answer_box() == 1, "the up arrow")

func _test_hand_in(runner: Node, harness: Harness) -> void:
	harness.arrive()
	for way in ["done", "papa", ""]:
		if way == "":
			harness.key(KEY_ENTER)
		else:
			harness.click_spot(way)
		runner.assert_true(harness.state() == State.SPEAKING and harness.talk().requested == [str(harness.screen()._table.help)], "help without a number by " + way)
		runner.assert_true(not harness.playing_keys().has(RrfAssets.WORD_PROBLEMS_DONE_SOUND) and harness.clipboard().button_frames.done == 0, "no sound and no press")
		harness.wait()
	for way in ["done", "papa", ""]:
		harness.type(harness.problem().answer % 19 + 1)
		if way == "":
			harness.key(KEY_ENTER)
		else:
			harness.click_spot(way)
		runner.assert_true(harness.state() == State.SPEAKING and harness.playing_keys().has(RrfAssets.WORD_PROBLEMS_DONE_SOUND), "a number is handed in by " + way)
		runner.assert_true(harness.clipboard().button_frames.done == 1, "done is pressed")
		harness.wait()

func _test_wrong(runner: Node, harness: Harness) -> void:
	harness.arrive()
	var kinds: Dictionary = {}
	for deal in DEALS_PER_SHAPE:
		var problem = harness.problem()
		var other = problem.amounts[0] + problem.amounts[1] if problem.takes_away else problem.amounts[0] - problem.amounts[1]
		for value in [other, problem.answer + 1, problem.answer - 1]:
			if value < 1 or value > 19 or value == problem.answer:
				continue
			harness.rules()._entry = 0
			harness.type(value)
			harness.key(KEY_ENTER)
			var expected: Array = harness.rules().verdict_speech(RrfWordProblemsRules.Verdict.WRONG).map(func(line): return str(line.clip))
			kinds[expected.back()] = true
			runner.assert_true(harness.talk().requested == expected and harness.answer_box() == value, "wrong clips and the number stays " + str(expected))
			harness.wait()
		if kinds.size() == 4:
			break
		harness.rules()._entry = 0
		harness.type(problem.answer)
		harness.key(KEY_ENTER)
		harness.wait()
	runner.assert_true(kinds.size() == 4, "all four wrong lines " + str(kinds.keys()))
	var wrong = harness.problem().answer % 19 + 1
	harness.rules()._entry = 0
	harness.type(wrong)
	harness.key(KEY_ENTER)
	for keycode in [KEY_ENTER, KEY_UP, KEY_DOWN, KEY_BACKSPACE]:
		harness.key(keycode)
	runner.assert_true(harness.state() == State.SPEAKING and harness.answer_box() == wrong, "Enter and arrows do not cut")
	harness.type(7)
	runner.assert_true(harness.state() == State.WAITING and harness.answer_box() == 7, "a digit cuts and replaces")
	harness.key(KEY_ENTER)
	var before = harness.rules().entry()
	harness.click_spot("up")
	runner.assert_true(harness.state() == State.WAITING and harness.answer_box() == before % 19 + 1, "a click on up cuts and counts")

func _test_right(runner: Node, harness: Harness) -> void:
	harness.arrive()
	var problem = harness.problem()
	var index = harness.board().index
	harness.type(problem.answer)
	harness.key(KEY_ENTER)
	var praise = harness.talk().requested.slice(0, 2)
	runner.assert_true(harness.state() == State.SOLVED and praise[0] == str(int(harness.screen()._table.papa_numbers) + problem.answer), "the number and praise " + str(praise))
	harness.click_spot("up")
	harness.click_spot("cub")
	harness.type(4)
	harness.key(KEY_SPACE)
	runner.assert_true(harness.state() == State.SOLVED and harness.talk().requested.size() == 5, "nothing cuts " + str(harness.talk().requested))
	runner.assert_true(harness.talk().requested[2] == RrfAssets.WORD_PROBLEMS_BOARD_OUT_SOUND, "the board out sound")
	var was_behind = false
	for tick in TICK_LIMIT:
		if harness.state() != State.SOLVED:
			break
		was_behind = was_behind or (harness.board().things_shown and not harness.board().rolled_in)
		harness.speak_step()
	runner.assert_true(was_behind and harness.board().parked_frames == [0, 1, 2], "the board rolled out and is parked")
	runner.assert_true(harness.board().boards[index].drawn_cels.is_empty() and not harness.board().things_shown, "board and things are gone")
	runner.assert_true(harness.clipboard().digit_frames.count(HIDDEN) == 8, "the digits are gone")
	runner.assert_true(harness.state() == State.TELLING and harness.board().index == (index + 1) % 3, "a new story on the next board")

func _test_story_again(runner: Node, harness: Harness) -> void:
	harness.arrive()
	harness.click_spot("cub")
	var new_story: Array = harness.screen()._table.new_story
	runner.assert_true(harness.state() == State.SPEAKING and not harness.talk().requested.any(func(clip): return new_story.has(clip)), "the story again without the new story clip")
	harness.speak_until(func(): return harness.ringed_things() > 0)
	runner.assert_true(harness.board().rolled_in and harness.board().parked_frames[harness.board().index] == HIDDEN, "the board does not move")
	harness.click(Vector2(320, 100))
	runner.assert_true(harness.state() == State.WAITING and harness.ringed_things() == 0 and harness.digits(0) == harness.problem().amounts[0], "cut keeps the digits without rings")

func _test_cursors(runner: Node, harness: Harness) -> void:
	_enter(harness)
	var screen = harness.screen()
	var strip = RrfAssets.CLOCK_EXIT_CURSOR
	runner.assert_true(screen.cursor_at(Vector2i(300, 450)) == strip and screen.cursor_at(Vector2i(harness.point_of("up"))) == 2, "telling cursors")
	harness.click(Vector2(100, 450))
	runner.assert_true(harness.module.current_screen == SCREEN_NAME and harness.state() == State.TELLING, "Papa is over the strip")
	harness.wait()
	for spot in ["progress", "down", "up", "done", "cub", "papa"]:
		runner.assert_true(screen.cursor_at(Vector2i(harness.point_of(spot))) == 3, "cursor on " + spot)
	runner.assert_true(screen.cursor_at(Vector2i(300, 450)) == strip and screen.cursor_at(Vector2i(320, 100)) == 2, "strip and background")
	harness.click(Vector2(100, 450))
	runner.assert_true(harness.state() == State.SPEAKING and screen.cursor_at(Vector2i(300, 450)) == strip, "a click at the corner hands in")
	harness.click(Vector2(300, 450))
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "store", "a click on the strip leaves")

func _test_exits(runner: Node, harness: Harness) -> void:
	var reach = {
		"waiting": func(): harness.wait(),
		"telling": func(): pass,
		"speaking": func():
			harness.wait()
			harness.key(KEY_ENTER),
		"solved": func():
			harness.wait()
			harness.type(harness.problem().answer)
			harness.key(KEY_ENTER),
		"roll": func(): harness.speak_until(func(): return harness.board().things_shown),
	}
	var leaves = [
		func(): harness.click(Vector2(300, 450)),
		func(): harness.key(KEY_ESCAPE),
		func(): harness.module.handle_back(),
	]
	for situation in reach:
		for leave in leaves:
			_enter(harness)
			reach[situation].call()
			leave.call()
			harness.step(CHANGE_TICKS)
			runner.assert_true(harness.module.current_screen == "store", "leaves from " + situation)
			runner.assert_true(harness.playing_keys().all(func(sound): return not sound.begins_with("146") and not sound.begins_with("115") and not sound.begins_with("116")), "no sound is left " + str(harness.playing_keys()))

func _test_levels(runner: Node, harness: Harness) -> void:
	harness.arrive()
	for ii in 3:
		harness.type(harness.problem().answer)
		harness.key(KEY_ENTER)
		harness.wait()
	_enter(harness)
	harness.wait()
	harness.type(harness.problem().answer)
	harness.key(KEY_ENTER)
	harness.wait()
	runner.assert_true(harness.module.session.rounds(SCREEN_NAME) == 0, "the count restarts on entry")
	for ii in 3:
		harness.type(harness.problem().answer)
		harness.key(KEY_ENTER)
		harness.wait()
	runner.assert_true(harness.module.session.rounds(SCREEN_NAME) == 1, "four right answers count a round")
	for ii in 5:
		harness.module.session.count_round(SCREEN_NAME)
	runner.assert_true(harness.module.session.level(SCREEN_NAME) == 3, "six rounds are level 3")
	var three = false
	for ii in 3:
		harness.type(harness.problem().answer)
		harness.key(KEY_ENTER)
		harness.wait()
		three = three or harness.problem().amounts.size() == 3
	runner.assert_true(three, "level 3 adds three amounts from the next deal")
