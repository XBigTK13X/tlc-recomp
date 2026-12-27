extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const Screen = RrsEmailScreen.State
const Piece = RrsEmailPiece.State

const SAVE_DIRECTORY = "user://test_rrs_email/"
const PACK_PATH = "res://retail/rrs.tlczip"
const PLAYER = "Email Tester"
const STEP_MILLISECONDS = 25
const ACTIVITIES = [3, 7, 11]
const RESOURCE_FILE = "EMAIL"
const COMPOSITIONS = [3401, 3402, 3403]
const BACKDROP = 3400
const BLANK_CORNERS = [
	[Vector2i(166, 96), Vector2i(155, 168), Vector2i(314, 168), Vector2i(142, 240), Vector2i(334, 240), Vector2i(255, 384)],
	[Vector2i(134, 168), Vector2i(135, 240), Vector2i(202, 240), Vector2i(30, 312), Vector2i(89, 384), Vector2i(282, 384)],
	[Vector2i(216, 96), Vector2i(52, 168), Vector2i(166, 168), Vector2i(52, 240), Vector2i(297, 312), Vector2i(225, 384)],
]
const LABELS = [[3405, 3406], [3405, 3407], [3406, 3407]]
const BESIDE_LETTER = Vector2i(432, 100)
const EMPTY = RrsEmailLetter.EMPTY
const LEFT = RrsEmailLetter.LEFT
const RIGHT = RrsEmailLetter.RIGHT

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrsModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrsEmailScreen:
		return module.flow.base_screen() as RrsEmailScreen

	func run_milliseconds(milliseconds: int) -> void:
		for ii in int(milliseconds / float(STEP_MILLISECONDS)):
			host.clock.advanced.emit(STEP_MILLISECONDS)

	func enter_room(activity: int) -> void:
		var session = module.session
		for player_name in session.profile_names():
			session.delete_profile(player_name)
		session.add_player(PLAYER)
		session.world_opened()
		session.drop_unfinished()
		session.record().activity = activity
		session.record().finished = 0
		open_letter()

	func open_letter() -> void:
		module.replace_screen(RrsModule.EMAIL_SCREEN)
		step(2)
		module.sound_handles.clear()

	func button(point: Vector2i, pressed: bool = true) -> void:
		module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(point), MOUSE_BUTTON_LEFT, pressed))

	func tap(point: Vector2i) -> void:
		button(point)
		button(point, false)

	func motion(point: Vector2i) -> void:
		var event = InputEventMouseMotion.new()
		event.position = Vector2(point)
		module.flow.handle_input(event)

	func control(keycode: Key) -> void:
		var event = EngineTestSupport.key_press(keycode)
		event.ctrl_pressed = true
		module.flow.handle_input(event)

	func tray_point(side: String) -> Vector2i:
		return screen().board.tray_rect(side).get_center()

	func button_point(button_name: String) -> Vector2i:
		return screen().board.button_rect(button_name).get_center()

	func aim(blank: int) -> Vector2i:
		return screen().board.blank_corner(blank) + RrsEmailBoard.AIM_OFFSET

	func blank_of(side: String, number: int = 0) -> int:
		var found = 0
		for ii in RrsEmailLetter.BLANK_COUNT:
			if screen().letter.side_of(ii) == side:
				if found == number:
					return ii
				found += 1
		return -1

	func carry(side: String, blank: int) -> void:
		tap(tray_point(side))
		tap(aim(blank))

	func fill(count: int) -> void:
		var current = screen()
		for ii in count:
			var side = current.letter.side_of(ii)
			current.letter.place(ii, side, current.letter.event_of(side))
			current.board.refresh_blank(ii)

	func finish() -> void:
		screen().letter.was_reminded = true
		control(KEY_D)
		finish_voices()
		run_milliseconds(STEP_MILLISECONDS)
		step(2)

	func on_room() -> bool:
		var base = module.flow.base_screen()
		return base is RrsPlaceholderScreen and base.screen_name == RrsProgress.ENTRY_ACTIVITY_ROOM

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrs", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrsAssets.NATIVE_SIZE)
	harness.module = RrsModule.new()
	harness.start_module()
	_test_layout(runner, harness)
	_test_tray_buttons(runner, harness)
	_test_piece_in_hand(runner, harness)
	_test_dropping(runner, harness)
	_test_wrong_drop(runner, harness)
	_test_swap_and_return(runner, harness)
	_test_flight_lock(runner, harness)
	_test_keys(runner, harness)
	_test_send(runner, harness)
	_test_leaving(runner, harness)
	_test_results(runner, harness)
	_test_kept_blanks(runner, harness)
	_test_shell_keys(runner, harness)
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_layout(runner: Node, harness: Harness) -> void:
	for level in ACTIVITIES.size():
		harness.enter_room(ACTIVITIES[level])
		var screen = harness.screen()
		runner.assert_true(screen != null, "activity %d opens the e-mail" % ACTIVITIES[level])
		if screen == null:
			return
		var board = screen.board
		runner.assert_eq([board.composition.key, harness.module.flow.stage.background_key], ["%s:%d" % [RESOURCE_FILE, COMPOSITIONS[level]], "%s:%d" % [RESOURCE_FILE, BACKDROP]], "composition and backdrop of level %d" % level)
		runner.assert_true(not board.letter_text.drawn_cels.is_empty(), "level %d shows its letter" % level)
		var corners = range(RrsEmailLetter.BLANK_COUNT).map(func(blank): return board.blank_actor(blank).drawn_cels.back().position)
		runner.assert_eq(corners, BLANK_CORNERS[level], "level %d puts six blanks on the letter" % level)
		runner.assert_true(range(RrsEmailLetter.BLANK_COUNT).all(func(blank): return board.blank_actor(blank).event_index == EMPTY), "level %d starts with empty blanks" % level)
		for side in RrsEmailLetter.SIDES:
			runner.assert_eq(board.tray_actor(side).event_index, screen.letter.event_of(side), "level %d shows the first word of the %s tray" % [level, side])
		for number in LABELS[level]:
			runner.assert_true(not board.composition.actor(number).drawn_cels.is_empty(), "level %d shows label %d" % [level, number])
		runner.assert_true(screen.keys.tray_marker.drawn_cels.is_empty() and screen.keys.blank_marker.drawn_cels.is_empty(), "level %d hides the markers" % level)
		runner.assert_true(board.composition.actor(RrsAssets.EMAIL_HELPER_TALKS).drawn_cels.is_empty(), "level %d hides the helper" % level)

func _test_tray_buttons(runner: Node, harness: Harness) -> void:
	harness.enter_room(3)
	var screen = harness.screen()
	var first_left = screen.letter.event_of(LEFT)
	var first_right = screen.letter.event_of(RIGHT)
	var left_button = screen.board.button_actor(RrsEmailBoard.LEFT_TURN)
	harness.button(harness.button_point(RrsEmailBoard.LEFT_TURN))
	runner.assert_true(screen.letter.event_of(LEFT) == first_left + 5 and left_button.state == TlcActor.ActorState.PLAYING, "the left button turns back at once")
	harness.run_milliseconds(400)
	runner.assert_true(left_button.event_index == RrsEmailBoard.SHOWN_EVENT and left_button.state != TlcActor.ActorState.PLAYING, "the button comes to rest")
	for ii in 6:
		harness.tap(harness.button_point(RrsEmailBoard.RIGHT_TURN))
	runner.assert_eq(screen.board.tray_actor(RIGHT).event_index, first_right, "six turns of the right tray go round")
	harness.tap(harness.button_point(RrsEmailBoard.RIGHT_TURN))
	runner.assert_eq(screen.board.tray_actor(RIGHT).event_index, first_right + 1, "the right button turns on")

func _test_piece_in_hand(runner: Node, harness: Harness) -> void:
	harness.enter_room(3)
	var screen = harness.screen()
	var point = harness.tray_point(LEFT)
	harness.tap(point)
	runner.assert_true(screen.piece.is_held() and screen.piece.actor.drawn_cels.back().position == point - RrsEmailBoard.AIM_OFFSET, "press and release in place keep the tile in hand")
	harness.motion(harness.aim(0))
	runner.assert_eq(screen.piece.actor.drawn_cels.back().position, screen.board.blank_corner(0), "the tile follows the pointer")
	harness.tap(harness.aim(0))
	runner.assert_true(not screen.piece.is_held() and screen.letter.blanks[0] != EMPTY, "the second press drops it")
	harness.enter_room(3)
	screen = harness.screen()
	harness.button(harness.tray_point(LEFT))
	harness.motion(harness.aim(2))
	harness.button(harness.aim(2), false)
	runner.assert_true(screen.piece.state == Piece.NONE and screen.letter.blanks[2] != EMPTY, "press, move and release drop")

func _test_dropping(runner: Node, harness: Harness) -> void:
	harness.enter_room(3)
	var screen = harness.screen()
	var word = screen.letter.event_of(LEFT)
	harness.carry(LEFT, harness.blank_of(LEFT))
	runner.assert_true(harness.module.sound_handles.has(RrsAssets.EMAIL_PLACED_SOUND), "a fitting tile asks for its sound")
	runner.assert_true(screen.piece.state == Piece.NONE and screen.board.blank_actor(harness.blank_of(LEFT)).event_index == word, "the blank shows the word")
	runner.assert_eq(screen.board.tray_actor(LEFT).event_index, word, "the tray keeps its word")
	harness.tap(harness.tray_point(LEFT))
	harness.tap(harness.aim(harness.blank_of(LEFT, 1)) + Vector2i(20, 0))
	runner.assert_eq(screen.letter.blanks[harness.blank_of(LEFT, 1)], word, "the same word fills a second blank from nearby")

func _test_wrong_drop(runner: Node, harness: Harness) -> void:
	harness.enter_room(3)
	var screen = harness.screen()
	var blank = harness.blank_of(RIGHT)
	var actor = screen.board.blank_actor(blank)
	harness.carry(LEFT, blank)
	runner.assert_true(screen.piece.state == Piece.COVERING and not actor.visible, "a wrong tile covers the hidden blank")
	runner.assert_true(screen.letter.mistakes == 1 and screen.letter.blanks[blank] == EMPTY, "it counts a mistake and changes nothing")
	harness.run_milliseconds(1000)
	runner.assert_true(screen.piece.state == Piece.WAITING and actor.visible, "after 1 s the blank is back")
	harness.run_milliseconds(575)
	runner.assert_eq(screen.piece.state, Piece.FLYING, "after another 0.5 s the tile flies")
	harness.run_milliseconds(50)
	runner.assert_eq(screen.piece.state, Piece.NONE, "and is gone after about 1.6 s")

func _test_swap_and_return(runner: Node, harness: Harness) -> void:
	harness.enter_room(3)
	var screen = harness.screen()
	var blank = harness.blank_of(LEFT)
	var first = screen.letter.event_of(LEFT)
	harness.carry(LEFT, blank)
	harness.tap(harness.button_point(RrsEmailBoard.LEFT_TURN))
	var second = screen.letter.event_of(LEFT)
	harness.carry(LEFT, blank)
	runner.assert_eq([screen.letter.blanks[blank], screen.piece.state, screen.piece.event], [second, Piece.WAITING, first], "a swap holds the old word at the blank")
	runner.assert_true(screen.piece.actor.layer < screen.board.blank_actor(blank).layer, "the old word waits under the new one")
	harness.run_milliseconds(625)
	runner.assert_eq([screen.piece.state, screen.letter.event_of(LEFT), screen.board.tray_actor(LEFT).event_index], [Piece.NONE, first, first], "the tray then shows the old word")
	harness.tap(harness.button_point(RrsEmailBoard.LEFT_TURN))
	harness.tap(harness.aim(blank))
	runner.assert_true(screen.piece.is_held() and screen.letter.blanks[blank] == EMPTY, "a press takes a word out of its blank")
	harness.tap(BESIDE_LETTER)
	runner.assert_eq(screen.piece.home, Vector2i(480, 360), "a lifted word dropped beside goes to its tray")
	harness.run_milliseconds(625)
	runner.assert_eq([screen.letter.blanks[blank], screen.letter.event_of(LEFT)], [EMPTY, second], "the blank stays empty and the tray shows the word")
	harness.tap(harness.tray_point(RIGHT))
	var pickup = screen.piece.home
	harness.tap(BESIDE_LETTER)
	runner.assert_true(screen.piece.state == Piece.WAITING and screen.piece.home == pickup and screen.letter.mistakes == 0, "a tile dropped beside flies back")
	harness.run_milliseconds(625)
	runner.assert_eq(screen.piece.state, Piece.NONE, "the returned tile is gone")

func _test_flight_lock(runner: Node, harness: Harness) -> void:
	harness.enter_room(3)
	var screen = harness.screen()
	var word = screen.letter.event_of(LEFT)
	harness.carry(LEFT, harness.blank_of(RIGHT))
	harness.tap(harness.button_point(RrsEmailBoard.LEFT_TURN))
	harness.tap(harness.button_point(RrsEmailBoard.LEAVE))
	harness.press(KEY_LEFT)
	harness.press(KEY_LEFT)
	harness.press(KEY_ESCAPE)
	harness.module.handle_back()
	harness.control(KEY_D)
	harness.control(KEY_P)
	harness.step()
	runner.assert_true(screen.state == Screen.WORKING and screen.letter.event_of(LEFT) == word, "a flight ignores presses and keys")
	runner.assert_true(harness.module.flow.overlays().is_empty() and harness.screen() == screen, "a flight opens no board")

func _test_keys(runner: Node, harness: Harness) -> void:
	harness.enter_room(3)
	var screen = harness.screen()
	var first = screen.letter.event_of(LEFT)
	harness.press(KEY_ENTER)
	harness.press(KEY_LEFT)
	runner.assert_true(screen.keys.marked_side == LEFT and screen.letter.event_of(LEFT) == first, "Left first marks the left tray")
	harness.press(KEY_LEFT)
	runner.assert_eq(screen.letter.event_of(LEFT), first + 5, "Left again turns it back")
	harness.press(KEY_RIGHT)
	runner.assert_eq(screen.keys.tray_marker.drawn_cels.back().position, Vector2i(540, 247), "Right marks the other tray")
	harness.press(KEY_LEFT)
	var marked: Array = []
	for ii in 7:
		harness.press(KEY_SPACE)
		marked.append(screen.keys.marked_blank)
	runner.assert_eq(marked, [0, 1, 2, 3, 4, 5, 0], "Space goes through the blanks and round")
	runner.assert_eq(screen.keys.blank_marker.drawn_cels.back().position, screen.board.blank_corner(0) - Vector2i(3, 3), "the marker frames its blank")
	harness.press(KEY_ENTER)
	runner.assert_eq(screen.letter.blanks[0], screen.letter.event_of(LEFT), "Enter fills the marked blank")
	harness.tap(BESIDE_LETTER)
	runner.assert_true(screen.keys.marked_side == "" and screen.keys.blank_marker.drawn_cels.is_empty(), "a press hides the markers")
	harness.press(KEY_ENTER)
	harness.press(KEY_LEFT)
	harness.tap(harness.aim(0))
	harness.press(KEY_SPACE)
	harness.press(KEY_SPACE)
	harness.press(KEY_LEFT)
	runner.assert_true(screen.piece.is_held(), "marking keeps the piece in hand")
	harness.press(KEY_ENTER)
	runner.assert_true(screen.piece.state != Piece.HELD and screen.letter.blanks[0] == EMPTY, "Enter drops a lifted word for good")

func _test_send(runner: Node, harness: Harness) -> void:
	harness.enter_room(3)
	var screen = harness.screen()
	harness.fill(RrsEmailLetter.BLANK_COUNT)
	harness.tap(harness.button_point(RrsEmailBoard.SEND))
	runner.assert_true(harness.module.sound_handles.has(RrsAssets.EMAIL_SEND_SOUND) and not screen.letter.was_sent, "Send plays its sound first")
	harness.finish_voices()
	harness.run_milliseconds(STEP_MILLISECONDS)
	runner.assert_true(screen.letter.was_sent and screen.state == Screen.WORKING, "the letter is judged when the sound ends, and stays")
	screen.letter.was_sent = false
	harness.control(KEY_S)
	harness.press(KEY_A)
	runner.assert_true(screen.letter.was_sent, "an input cuts the sound and judges")

func _test_leaving(runner: Node, harness: Harness) -> void:
	for by_key in [false, true]:
		harness.enter_room(3)
		var screen = harness.screen()
		if by_key:
			harness.control(KEY_D)
		else:
			harness.tap(harness.button_point(RrsEmailBoard.LEAVE))
		runner.assert_true(screen.state == Screen.LEAVING and harness.module.sound_handles.has(RrsAssets.EMAIL_LEAVE_SOUND), "Leave asks for its sound")
		harness.run_milliseconds(500)
		runner.assert_true(harness.screen() == screen, "the screen waits for the sound")
		harness.finish_voices()
		harness.run_milliseconds(STEP_MILLISECONDS)
		harness.step(2)
		runner.assert_true(harness.on_room(), "the screen leaves when the sound has ended")
	for input in ["press", "key", "Escape", "back"]:
		harness.enter_room(3)
		harness.control(KEY_D)
		match input:
			"press":
				harness.button(Vector2i(20, 20))
			"key":
				harness.press(KEY_SPACE)
			"Escape":
				harness.press(KEY_ESCAPE)
			"back":
				harness.module.handle_back()
		harness.step(2)
		runner.assert_true(harness.on_room() and harness.module.flow.overlays().is_empty(), "a %s during the sound leaves at once" % input)
	harness.enter_room(3)
	var holding = harness.screen()
	harness.fill(1)
	harness.tap(harness.aim(0))
	harness.control(KEY_D)
	runner.assert_eq([holding.letter.blanks[0], holding.piece.state], [EMPTY, Piece.NONE], "leaving loses a lifted word")

func _test_results(runner: Node, harness: Harness) -> void:
	for case in [[6, false, 300, 200, 1], [6, true, 300, 0, 1], [5, false, 250, 200, 0]]:
		harness.enter_room(3)
		if case[1]:
			harness.carry(LEFT, harness.blank_of(RIGHT))
			harness.run_milliseconds(1700)
		harness.fill(case[0])
		harness.finish()
		var record = harness.module.session.record()
		runner.assert_eq([record.points_earned, record.points_possible, record.activity_points, record.bonus_points, record.finished], [case[2], 300, case[2], case[3], case[4]], "result of %d words, mistake %s" % [case[0], case[1]])

func _test_kept_blanks(runner: Node, harness: Harness) -> void:
	harness.enter_room(7)
	runner.assert_true(not harness.screen().is_returning, "a new letter is not a return")
	harness.carry(LEFT, harness.blank_of(RIGHT))
	harness.run_milliseconds(1700)
	harness.fill(RrsEmailLetter.BLANK_COUNT)
	var blanks = harness.screen().letter.blanks.duplicate()
	harness.finish()
	harness.open_letter()
	var screen = harness.screen()
	runner.assert_true(screen.is_returning and screen.letter.blanks == blanks and screen.letter.mistakes == 0, "coming back shows the blanks and forgets the mistake")
	runner.assert_eq(screen.board.blank_actor(0).event_index, blanks[0], "the kept word stands in its blank")
	var session = harness.module.session
	harness.finish()
	for ii in 40:
		if session.unfinished.is_empty():
			break
		session.advance()
	runner.assert_true(session.unfinished.is_empty(), "a new activity room forgets the letter")
	harness.enter_room(3)
	harness.finish()
	harness.open_letter()
	runner.assert_true(harness.screen().is_returning and harness.screen().letter.filled_count() == 0, "an empty letter comes back empty")
	harness.fill(1)
	harness.finish()
	session.add_player("Email Other")
	session.world_opened()
	session.record().activity = 3
	harness.open_letter()
	runner.assert_true(not harness.screen().is_returning and harness.screen().letter.filled_count() == 0, "another sign-in starts a new letter")

func _test_shell_keys(runner: Node, harness: Harness) -> void:
	for input in [KEY_ESCAPE, KEY_P]:
		harness.enter_room(3)
		var screen = harness.screen()
		harness.tap(harness.tray_point(LEFT))
		if input == KEY_P:
			harness.control(KEY_P)
		else:
			harness.press(KEY_ESCAPE)
		harness.step(2)
		var opened = harness.module.flow.top_screen()
		runner.assert_true(opened is RrsOptions if input == KEY_P else opened is RrsQuitQuestion, "the board opens over the letter")
		harness.module.close_overlay()
		harness.step(2)
		runner.assert_true(harness.screen() == screen and screen.piece.is_held(), "the piece is still in hand")
	harness.press(KEY_TAB)
	harness.step(2)
	runner.assert_true(harness.module.flow.overlays().is_empty(), "Tab does nothing")
