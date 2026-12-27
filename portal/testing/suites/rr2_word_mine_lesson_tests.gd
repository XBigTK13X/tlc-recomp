extends "res://testing/suites/rr2_word_mine_test_support.gd"

const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const MAIN_MENU_SCREEN = "res://game/rr2/screen/rr2_main_menu_screen.gd"
const KNOWN_LIST_TRACKS = [1, 1, 5, 1, 3, 1, 1, 2, 2, 0, 0, 0, 0]
var lesson_lines = [
	[Rr2Assets.WORD_MINE_LESSON_SPEECH[0][0], Rr2Assets.WORD_MINE_LESSON_SPEECH[0][1], Rr2Assets.WORD_MINE_LESSON_SPEECH[0][2], Rr2Assets.word_mine_sound(12146), Rr2Assets.WORD_MINE_LESSON_SPEECH[0][3], Rr2Assets.WORD_MINE_LESSON_SPEECH[0][4], Rr2Assets.WORD_MINE_CART_LEAVES_SOUND, Rr2Assets.WORD_MINE_ANSWER_CART_SOUND, Rr2Assets.WORD_MINE_LESSON_SPEECH[0][5], Rr2Assets.WORD_MINE_LESSON_SPEECH[0][6], Rr2Assets.WORD_MINE_LESSON_SPEECH[0][7], Rr2Assets.WORD_MINE_LESSON_OUTRO_SPEECH],
	[Rr2Assets.WORD_MINE_LESSON_SPEECH[1][0], Rr2Assets.WORD_MINE_LESSON_SPEECH[1][1], Rr2Assets.WORD_MINE_LESSON_SPEECH[1][2], "", Rr2Assets.WORD_MINE_LESSON_SPEECH[1][3], Rr2Assets.WORD_MINE_LESSON_SPEECH[1][4], Rr2Assets.WORD_MINE_CART_LEAVES_SOUND, Rr2Assets.WORD_MINE_ANSWER_CART_SOUND, Rr2Assets.WORD_MINE_LESSON_SPEECH[1][5], Rr2Assets.WORD_MINE_LESSON_SPEECH[1][6], Rr2Assets.WORD_MINE_LESSON_OUTRO_SPEECH],
	[Rr2Assets.WORD_MINE_LESSON_SPEECH[2][0], Rr2Assets.WORD_MINE_LESSON_SPEECH[2][1], Rr2Assets.WORD_MINE_LESSON_SPEECH[2][2], "", Rr2Assets.WORD_MINE_LESSON_SPEECH[2][3], Rr2Assets.WORD_MINE_LESSON_SPEECH[2][4], Rr2Assets.WORD_MINE_CART_LEAVES_SOUND, Rr2Assets.WORD_MINE_ANSWER_CART_SOUND, Rr2Assets.WORD_MINE_LESSON_SPEECH[2][5], Rr2Assets.WORD_MINE_LESSON_SPEECH[2][6], Rr2Assets.WORD_MINE_LESSON_OUTRO_SPEECH],
	[Rr2Assets.WORD_MINE_LESSON_SPEECH[3][0], Rr2Assets.WORD_MINE_LESSON_SPEECH[3][1], Rr2Assets.WORD_MINE_LESSON_SPEECH[3][2], Rr2Assets.WORD_MINE_LESSON_SPEECH[3][3], Rr2Assets.WORD_MINE_LESSON_SPEECH[3][4], Rr2Assets.WORD_MINE_TYPING_SOUND, Rr2Assets.WORD_MINE_TYPING_SOUND, Rr2Assets.WORD_MINE_TYPING_SOUND, Rr2Assets.WORD_MINE_LESSON_SPEECH[3][5], Rr2Assets.WORD_MINE_CART_LEAVES_SOUND, Rr2Assets.WORD_MINE_ANSWER_CART_SOUND, Rr2Assets.WORD_MINE_LESSON_SPEECH[3][6], Rr2Assets.WORD_MINE_LESSON_SPEECH[3][7], Rr2Assets.WORD_MINE_LESSON_OUTRO_SPEECH],
]

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_keys(runner)
	_test_title(runner)
	_test_lessons(runner)
	_test_lesson_skip(runner)
	_test_head_list(runner)
	_test_praise(runner)
	_test_help(runner)
	_test_fidgets(runner)
	_test_text_entry(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "Word Mine lessons log no errors " + str(errors))

func _heard(harness: Harness) -> Array:
	return harness.played.filter(func(key): return key != Rr2Assets.word_mine_sound(11809))

func _test_keys(runner: Node) -> void:
	var pack = TlcPack.open_path(PACK_PATH)
	var sounds = pack.keys(TlcPack.KIND_SOUNDS)
	var keys: Array = [Rr2Assets.WORD_MINE_LESSON_OUTRO_SPEECH]
	keys.append_array(Rr2Assets.WORD_MINE_TITLE_SOUNDS + Rr2Assets.WORD_MINE_FIRST_PRAISE_SPEECH + Rr2Assets.WORD_MINE_PRAISE_SPEECH)
	for table in [Rr2Assets.WORD_MINE_LESSON_SPEECH, Rr2Assets.WORD_MINE_REPEAT_HELP_SPEECH, Rr2Assets.WORD_MINE_PANEL_HELP_SPEECH]:
		for lines in table:
			keys.append_array(lines)
	var missing = keys.filter(func(key): return not sounds.has(key))
	runner.assert_true(missing.is_empty(), "every lesson, help, and praise sound is in the pack " + str(missing))
	pack.close()

func _test_title(runner: Node) -> void:
	var harness = _enter(runner, 0, 0, 0, true)
	var screen = harness.screen()
	var shown = harness.module.stage.background_key == Rr2Assets.WORD_MINE_INTRO_BACKGROUND and screen.title.sheet.key == Rr2Assets.WORD_MINE_TITLE and screen.title.base_position == Vector2i(250, 163)
	runner.assert_true(shown and screen.phase == Rr2WordMineScreen.Phase.TITLE and harness.host.sound.current_key() == Rr2Assets.WORD_MINE_TITLE_SOUNDS[0], "entry shows the title intro")
	var played_through = _wait(harness, func(): return screen.phase == Rr2WordMineScreen.Phase.IDLE)
	runner.assert_true(played_through and _in_order(harness.played, [Rr2Assets.WORD_MINE_TITLE_SOUNDS[0], Rr2Assets.WORD_MINE_TITLE_SOUNDS[1]]) and harness.module.stage.background_key == Rr2Assets.WORD_MINE_PLAY_BACKGROUND, "the title leads to the play screen")
	harness.stop()
	for skip in ["click", "enter", "escape"]:
		harness = _enter(runner, 0, 0, 0, true)
		harness.finishes_sounds = false
		if skip == "click":
			harness.click(Vector2(5, 5))
		else:
			harness.press(KEY_ENTER if skip == "enter" else KEY_ESCAPE)
		harness.step()
		if skip == "escape":
			runner.assert_true(harness.base_script() == MAIN_MENU_SCREEN, "Escape leaves the title for the main menu")
		else:
			runner.assert_true(harness.screen().phase == Rr2WordMineScreen.Phase.IDLE and harness.module.stage.background_key == Rr2Assets.WORD_MINE_PLAY_BACKGROUND and not harness.host.sound.is_playing(), skip + " skips the title")
		harness.stop()

func _test_lessons(runner: Node) -> void:
	for level in Rr2Assets.ACTIVITY_LEVEL_COUNT:
		var harness = _enter(runner, level, 0, 0, false)
		harness.press(KEY_ENTER)
		var screen = harness.screen()
		var demo = screen.rules.current
		var wanted: Array = lesson_lines[level].duplicate()
		if level == 1 or level == 2:
			wanted[3] = screen.sign_line()
		var typed: Array = []
		var done = _wait(harness, func():
			if level == 3 and screen.rules.current == demo and not typed.has(screen.word_sign.blank_label.text):
				typed.append(screen.word_sign.blank_label.text)
			return screen.phase == Rr2WordMineScreen.Phase.IDLE)
		var heard = _heard(harness).filter(func(key): return not key.begins_with(Rr2Assets.WORD_MINE_TITLE_SOUNDS[0].left(-2)) or key == Rr2Assets.WORD_MINE_CART_LEAVES_SOUND or key == Rr2Assets.WORD_MINE_TYPING_SOUND)
		runner.assert_true(done and _in_order(heard, wanted), "L%d lesson requests its sounds in order %s" % [level, str(heard)])
		var normal = screen.rules.current != demo and _shown(screen.board.tiles) == screen.board.tiles.size() and screen.rules.try_count == 0 and screen.rules.correct_count == 0 and screen.board.body.track_index == Rr2Assets.SheetTrack.FIRST
		runner.assert_true(normal and screen.word_sign.shown_label.ink == Rr2Assets.WORD_MINE_INK and not screen.hotspots.has_spot(Rr2WordMineScreen.SKIP_SPOT), "L%d lesson ends in a normal round with nothing counted" % level)
		if level == 3:
			runner.assert_true(typed.has("i") and typed.has("ir") and typed.has("irp"), "the L3 lesson types its letters on the sign %s" % str(typed))
		var session = Rr2Session.load_from(SAVE_DIRECTORY)
		runner.assert_true(session.activity_flags(PROFILE_NAME, ACTIVITY, level) & Rr2WordMineScreen.LESSON_HEARD_FLAG != 0, "L%d lesson is stored as heard" % level)
		harness.press(KEY_ESCAPE)
		harness.step()
		harness.module.show_activity(ACTIVITY)
		harness.step()
		harness.press(KEY_ENTER)
		runner.assert_true(harness.screen().phase == Rr2WordMineScreen.Phase.IDLE, "L%d lesson runs once" % level)
		harness.stop()
	var silent = _enter(runner, 0, 0, 0, false, false)
	silent.press(KEY_ENTER)
	var screen = silent.screen()
	silent.press(KEY_R)
	runner.assert_true(screen.phase == Rr2WordMineScreen.Phase.IDLE and silent.module.session.activity_flags(PROFILE_NAME, ACTIVITY, 0) == 0, "speech off starts neither lesson nor help")
	silent.stop()

func _test_lesson_skip(runner: Node) -> void:
	for skip in ["click", "enter"]:
		var harness = _enter(runner, 1, 0, 0, false)
		harness.finishes_sounds = false
		harness.press(KEY_ENTER)
		var screen = harness.screen()
		var demo = screen.rules.current
		harness.step(3)
		harness.press(KEY_RIGHT)
		var ignored = screen.phase == Rr2WordMineScreen.Phase.LESSON and screen.rules.selected_tile == -1
		if skip == "click":
			harness.click(_point(Rr2Assets.PANEL_ACTIVITY_OPEN_SPOTS[0]))
		else:
			harness.press(KEY_ENTER)
		var wiped = not screen.board.mat.visible and not harness.host.sound.is_playing()
		var ticks = harness.step_until(func(): return screen.board.mat.visible, STEP_LIMIT)
		runner.assert_true(ignored and wiped and ticks == 5, "%s skips the lesson with a 5 tick wipe (%d)" % [skip, ticks])
		runner.assert_true(screen.phase == Rr2WordMineScreen.Phase.IDLE and screen.rules.current != demo and harness.module.flow.overlays().is_empty(), "%s skip starts a normal round" % skip)
		harness.stop()
	var late = _enter(runner, 0, 0, 0, false)
	late.press(KEY_ENTER)
	var screen = late.screen()
	_wait(late, func(): return screen.lessons.round_started)
	late.finishes_sounds = false
	var current = screen.rules.current
	late.press(KEY_ENTER)
	runner.assert_true(screen.phase == Rr2WordMineScreen.Phase.IDLE and screen.rules.current == current and screen.board.mat.visible, "a late skip keeps the new round")
	late.stop()

func _test_head_list(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	var tracks: Array = []
	var bodies: Array = []
	screen.head_list.track_started.connect(func(track):
		tracks.append(track)
		bodies.append(screen.board.body.track_index))
	screen.head_list.start(Rr2WordMineScripts.MAIN_LISTS[0][4])
	var ended = _wait(harness, func(): return not screen.head_list.running)
	runner.assert_true(ended and tracks == KNOWN_LIST_TRACKS and screen.board.head.state == TlcActor.ActorState.HELD, "the head plays the compiled list and stays held %s" % str(tracks))
	runner.assert_true(bodies.size() == KNOWN_LIST_TRACKS.size() and bodies[4] != 3 and bodies[5] == 3, "the 100 cue switches the body before the next head track %s" % str(bodies))
	harness.stop()

func _test_praise(runner: Node) -> void:
	var harness = _enter(runner, 1, 0, 0, false)
	harness.press(KEY_ENTER)
	harness.press(KEY_ENTER)
	_idle(harness)
	var screen = harness.screen()
	harness.played = []
	var answered = _answer_times(harness, 3)
	runner.assert_true(answered and _in_order(harness.played, [Rr2Assets.WORD_MINE_FIRST_PRAISE_SPEECH[0], Rr2Assets.WORD_MINE_FIRST_PRAISE_SPEECH[1], Rr2Assets.WORD_MINE_GOLD_SOUND]), "the first praise after a lesson says both halves %s" % str(harness.played))
	harness.played = []
	answered = _answer_times(harness, 3)
	var praised = harness.played.filter(func(key): return Rr2Assets.WORD_MINE_PRAISE_SPEECH.has(key))
	var hidden = _shown([screen.board.praise_critter] + screen.board.praise_variants) == 0
	runner.assert_true(answered and praised.size() == 1 and not harness.played.has(Rr2Assets.WORD_MINE_FIRST_PRAISE_SPEECH[0]) and hidden, "later praise says one of the praise lines %s" % str(harness.played))
	var used: Dictionary = {}
	screen.praise = Rr2WordMinePraise.create(screen)
	for ii in Rr2Assets.WORD_MINE_PRAISE_SPEECH.size():
		used[screen.praise.take_index()] = true
	runner.assert_true(used.size() == 9 and screen.praise.take_index() < 9, "nine praises are used before one repeats")
	harness.stop()

func _test_help(runner: Node) -> void:
	for level in Rr2Assets.ACTIVITY_LEVEL_COUNT:
		for form in ["rabbit", "panel"]:
			var harness = _start(runner, level)
			var screen = harness.screen()
			var current = screen.rules.current
			var wanted: Array = (Rr2Assets.WORD_MINE_REPEAT_HELP_SPEECH if form == "rabbit" else Rr2Assets.WORD_MINE_PANEL_HELP_SPEECH)[level].duplicate()
			harness.played = []
			if form == "rabbit":
				harness.click(_point(Rr2Assets.WORD_MINE_RABBIT_SPOT))
			else:
				screen.play_help()
			var started = screen.phase == Rr2WordMineScreen.Phase.LESSON
			var highlighted: Array = []
			var done = _wait(harness, func():
				if screen.word_sign.shown_label.ink == Rr2Assets.WORD_MINE_HIGHLIGHT_INK:
					highlighted.append(true)
				return screen.phase == Rr2WordMineScreen.Phase.IDLE)
			runner.assert_true(started and done and _in_order(harness.played, wanted), "L%d %s help says its lines %s" % [level, form, str(harness.played)])
			var restored = screen.word_sign.shown_label.ink == Rr2Assets.WORD_MINE_INK and screen.rules.current == current and screen.board.head.track_index == 0 and screen.board.body.track_index == 0
			var expects_highlight = form == "rabbit" or level == 1 or level == 2
			runner.assert_true(restored and highlighted.is_empty() != expects_highlight, "L%d %s help ends with the prompt in ink 255" % [level, form])
			harness.stop()
	var keyed = _start(runner, 0)
	var screen = keyed.screen()
	keyed.finishes_sounds = false
	keyed.press(KEY_RIGHT)
	keyed.press(KEY_R)
	var running = screen.phase == Rr2WordMineScreen.Phase.LESSON and keyed.host.sound.current_key() == Rr2Assets.WORD_MINE_LESSON_SPEECH[0][2]
	keyed.press(KEY_ENTER)
	runner.assert_true(running and screen.phase == Rr2WordMineScreen.Phase.IDLE and not keyed.host.sound.is_playing() and screen.board.outline.is_active() and screen.rules.try_count == 0, "R runs help and Enter ends it without picking")
	keyed.module.open_control_panel(ACTIVITY)
	keyed.finishes_sounds = true
	keyed.step(2)
	keyed.module.flow.top_screen().close_panel_for_help()
	var helped = _wait(keyed, func(): return keyed.module.flow.overlays().is_empty() and screen.phase == Rr2WordMineScreen.Phase.LESSON)
	runner.assert_true(helped, "panel HELP runs on the play screen")
	keyed.stop()

func _test_fidgets(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	var ticks = harness.step_until(func(): return screen.board.idle_head.is_active(), STEP_LIMIT)
	runner.assert_true(ticks >= 28 and ticks <= 120 and [2, 3].has(screen.board.idle_head.track_index) and not screen.board.head.is_active(), "the idle board fidgets after 3 to 12 seconds (%d)" % ticks)
	harness.stop()

func _test_text_entry(runner: Node) -> void:
	for level in [0, 3]:
		var harness = _enter(runner, level, 0, 0, true)
		var requests: Array = []
		harness.host.text_entry_requested.connect(func(active): requests.append(active))
		harness.step()
		var during_title = harness.host.text_entry_active
		harness.press(KEY_ENTER)
		harness.step()
		var typing = level == 3
		runner.assert_true(not during_title and harness.host.text_entry_active == typing, "L%d text entry is active only while typing is open" % level)
		if not typing:
			runner.assert_true(requests.is_empty(), "L%d never asks for text entry" % level)
			harness.stop()
			continue
		requests.clear()
		_click_tile(harness, 0)
		runner.assert_true(requests == [true], "tapping a cart asks for the keyboard again")
		var screen = harness.screen()
		for letter in "ab":
			var event = InputEventKey.new()
			event.unicode = letter.unicode_at(0)
			event.pressed = true
			harness.module.flow.handle_input(event)
		runner.assert_true(screen.rules.typed == "ab", "letters that arrive as characters are typed")
		harness.press(KEY_BACKSPACE)
		harness.press(KEY_BACKSPACE)
		_answer(harness)
		harness.step()
		var locked = not harness.host.text_entry_active
		_idle(harness)
		harness.step()
		runner.assert_true(locked and harness.host.text_entry_active, "text entry closes during resolution and reopens")
		harness.module.open_control_panel(ACTIVITY)
		harness.step()
		var under_panel = harness.host.text_entry_active
		harness.module.close_overlay()
		harness.step(3)
		harness.press(KEY_ESCAPE)
		harness.step(2)
		runner.assert_true(not under_panel and not harness.host.text_entry_active, "text entry closes under the panel and on exit")
		harness.stop()
