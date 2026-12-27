extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrf_sign_in/"
const PACK_PATH = "res://retail/rrf.tlczip"
const CHANGE_TICKS = 2
const PLAYER_LIMIT = 99
const NAMES = ["Amy", "Anna", "Bob", "Cat", "Dan"]
const OUTSIDE_POINT = Vector2(10, 10)

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrfSignInScreen:
		return module.flow.base_screen() as RrfSignInScreen

	func box() -> RrfQuestionBox:
		return module.flow.top_screen() as RrfQuestionBox

	func roster() -> RrfSignInRoster:
		return screen().roster

	func key(keycode: Key, unicode: int = 0, control: bool = false) -> void:
		var event = EngineTestSupport.key_press(keycode)
		event.unicode = unicode
		event.ctrl_pressed = control
		module.flow.handle_input(event)

	func type(text: String) -> void:
		for ii in text.length():
			var keycode = KEY_SPACE if text[ii] == " " else text.substr(ii, 1).to_upper().unicode_at(0)
			key(keycode as Key, text.unicode_at(ii))

	func button(button_name: String) -> void:
		click(Vector2(screen().hotspots.spot_rect(button_name).get_center()))

	func row(index: int, device: int = 0, pressed: bool = true) -> void:
		var event = EngineTestSupport.mouse_press(Vector2(RrfSignInRows.row_rect(index).get_center()), MOUSE_BUTTON_LEFT, pressed)
		event.device = device
		module.flow.handle_input(event)

	func move(point: Vector2) -> void:
		var event = InputEventMouseMotion.new()
		event.position = point
		module.flow.handle_input(event)

	func ask_to_remove() -> void:
		key(KEY_R, 0, true)
		step(CHANGE_TICKS)

	func close_box() -> void:
		finish_voices()
		step(CHANGE_TICKS)

	func texts() -> Array:
		return screen().rows.view.label_texts()

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_layout(runner)
	_test_typing(runner)
	_test_matching(runner)
	_test_new_and_erase(runner)
	_test_scrolling_and_rows(runner)
	_test_full_list(runner)
	_test_remove(runner)
	_test_sounds_and_presses(runner)
	_test_leave(runner)
	_test_routes(runner)

func _open(runner: Node, names: Array = []) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrf", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrfAssets.NATIVE_SIZE)
	harness.module = RrfModule.new()
	harness.start_module()
	for player_name in names:
		harness.module.session.create_profile(player_name)
	_reopen(harness)
	return harness

func _reopen(harness: Harness) -> void:
	harness.module.replace_screen("sign_in")
	harness.step(CHANGE_TICKS)

func _test_layout(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	var rows = range(3).map(func(row): return RrfSignInRows.row_rect(row))
	runner.assert_true(rows == [Rect2i(97, 54, 397, 23), Rect2i(97, 77, 397, 23), Rect2i(97, 100, 397, 23)], "the name rows match the layout")
	var expected = {
		"previous": Rect2i(526, 55, 34, 28), "next": Rect2i(526, 97, 34, 28),
		"erase": Rect2i(86, 316, 117, 84), "new": Rect2i(208, 316, 117, 84),
		"enter": Rect2i(330, 316, 117, 84), "quit": Rect2i(452, 316, 117, 84),
	}
	for ii in RrfSignInButtons.LETTER_COUNT:
		expected[RrfSignInButtons.letter_name(ii)] = Rect2i(86 + 54 * (ii % 9), 152 + 53 * (ii / 9), 52, 52)
	var wrong = expected.keys().filter(func(spot_name): return screen.hotspots.spot_rect(spot_name) != expected[spot_name])
	runner.assert_true(wrong.is_empty(), "the button rectangles match the layout: " + str(wrong))
	runner.assert_true(screen.rows.bar_inks() == [218, 253, 253], "an empty list shows a black first bar")
	harness.move(Vector2(RrfSignInRows.row_rect(2).get_center()))
	var over_row = harness.module.cursors.current_name
	harness.move(OUTSIDE_POINT)
	var outside = harness.module.cursors.current_name
	harness.move(Vector2(screen.hotspots.spot_rect("new").get_center()))
	runner.assert_true(over_row == "3" and outside == "2" and harness.module.cursors.current_name == "3", "the cursor changes over rows and buttons")
	harness.stop()

func _test_typing(runner: Node) -> void:
	var harness = _open(runner)
	harness.type(" 7")
	runner.assert_true(harness.roster().typed == "" and harness.screen()._pool.is_idle(), "a digit and a first space are silent and ignored")
	harness.type("aNN ")
	harness.screen()._pool.stop_all()
	harness.type(" ")
	runner.assert_true(harness.screen()._pool.is_idle(), "a second space is silent")
	harness.type("lEE ")
	runner.assert_true(harness.roster().typed == "Ann Lee " and harness.texts() == [["Ann Lee ", 200]], "letters are cased and a new name shows in row 0")
	harness.key(KEY_ENTER)
	runner.assert_true(harness.module.session.active_profile == "Ann Lee", "enter adds the name with trailing spaces cut")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "hub", "a new player reaches the hub")
	var progress = harness.module.session.progress()
	var stored = RrfSession.load_from(SAVE_DIRECTORY, harness.module.words().progress_clock())
	runner.assert_true(progress.total_rounds() == 0 and progress.hour() == 0 and progress.is_first_visit("hub") and stored.active_profile == "Ann Lee", "the new profile is fresh and saved")
	_reopen(harness)
	runner.assert_true(harness.module.session.active_profile == "" and harness.roster().selected == 0, "entry drops the player and highlights the first name")
	harness.button("new")
	harness.type("abcdefghijklmno")
	harness.screen()._pool.stop_all()
	harness.type("p")
	runner.assert_true(harness.roster().typed.length() == 15 and harness.screen()._pool.is_idle(), "the sixteenth letter is silent and ignored")
	harness.stop()

func _test_matching(runner: Node) -> void:
	var harness = _open(runner, NAMES)
	harness.type("an")
	runner.assert_true(harness.roster().selected_name() == "Anna" and harness.texts().has(["An", 204]) and harness.texts().has(["na", 200]), "a prefix highlights the first match")
	harness.type("x")
	runner.assert_true(harness.roster().has_pending() and harness.roster().visible_names() == ["Anx", "Bob", "Cat"] and harness.texts()[0] == ["Anx", 200], "a new name leads the names that follow it")
	harness.button("erase")
	runner.assert_true(not harness.roster().has_pending() and harness.roster().selected_name() == "Anna", "erase searches again")
	harness.key(KEY_ENTER)
	runner.assert_true(harness.module.session.active_profile == "Anna", "enter signs in as the match")
	_reopen(harness)
	harness.type("d")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.roster().highlighted_row() == 2, "a match below the rows lands in the bottom row")
	harness.stop()

func _test_new_and_erase(runner: Node) -> void:
	var harness = _open(runner, NAMES)
	harness.key(KEY_DOWN)
	harness.button("new")
	harness.step()
	harness.button("erase")
	harness.step()
	runner.assert_true(not harness.roster().has_pending() and not harness.roster().new_flag and harness.roster().selected == 1, "erase cancels an empty new name")
	harness.button("new")
	harness.type("ann")
	runner.assert_true(harness.roster().pending_name() == "Ann" and harness.roster().visible_names() == ["Ann", "Anna", "Bob"], "after new the start of a name stays new")
	harness.type("a")
	harness.key(KEY_ENTER)
	runner.assert_true(harness.module.session.active_profile == "" and harness.module.session.profile_count() == NAMES.size(), "an exact copy cannot be added")
	harness.key(KEY_BACKSPACE)
	harness.key(KEY_ENTER)
	runner.assert_true(harness.module.session.active_profile == "Ann", "the shorter name is added")
	harness.stop()
	harness = _open(runner, NAMES)
	harness.type("cx")
	harness.button("erase")
	harness.step()
	runner.assert_true(harness.roster().selected_name() == "Cat", "erase returns to a match")
	harness.button("erase")
	runner.assert_true(harness.roster().typed == "" and harness.roster().selected_name() == "Cat", "erasing the last letter keeps the place")
	harness.stop()

func _test_scrolling_and_rows(runner: Node) -> void:
	var harness = _open(runner, NAMES)
	harness.type("a")
	harness.button("previous")
	runner.assert_true(harness.roster().selected == 0 and harness.roster().typed == "", "previous stops at the top and forgets letters")
	for ii in NAMES.size() + 1:
		harness.key(KEY_DOWN)
	runner.assert_true(harness.roster().selected == 4 and harness.roster().top == 2, "next stops at the bottom")
	harness.key(KEY_UP)
	runner.assert_true(harness.roster().top == 2, "the list scrolls only as far as needed")
	harness.type("x")
	var pending = harness.roster().pending_index
	harness.key(KEY_UP)
	harness.key(KEY_DOWN)
	harness.row(1)
	runner.assert_true(harness.roster().pending_index == pending and harness.roster().selected == pending, "scrolling and rows are ignored while typing")
	harness.stop()
	harness = _open(runner, ["Amy", "Bob"])
	harness.row(2)
	runner.assert_true(harness.roster().selected == 0 and harness.module.session.active_profile == "", "an empty row does nothing")
	harness.type("a")
	harness.row(1)
	runner.assert_true(harness.roster().selected_name() == "Bob" and harness.roster().typed == "", "a row click highlights")
	harness.row(1)
	runner.assert_true(harness.module.session.active_profile == "Bob", "a click on the highlighted row signs in")
	harness.step(CHANGE_TICKS)
	harness.module.session.set_active_profile("Amy")
	var record = harness.module.session.record()
	for rule in harness.module.session.clock_table.activities:
		record[RrfProgress.FIELD_ROUNDS][rule.activity] = int(rule.rounds)
	record[RrfProgress.FIELD_HOUR_SHOWN] = int(harness.module.session.clock_table.final_hour)
	_reopen(harness)
	harness.key(KEY_ENTER)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "finale", "a finished player reaches the finale")
	harness.stop()

func _test_full_list(runner: Node) -> void:
	var names = range(PLAYER_LIMIT).map(func(index): return ShellTestSupport.numbered_name(index))
	var harness = _open(runner, names)
	for method in ["new", "letter"]:
		for closing in ["o", "button", "back"]:
			if method == "new":
				harness.button("new")
			else:
				harness.type("z")
			harness.step(CHANGE_TICKS)
			var box = harness.box()
			runner.assert_true(box != null and box.label != null and harness.roster().typed == "" and harness.module.cursors.current_name == "2", method + " opens the notice")
			if closing == "o":
				harness.key(KEY_O, "o".unicode_at(0))
			elif closing == "button":
				harness.click(Vector2(RrfAssets.ROSTER_FULL_BUTTON_REGION.get_center()))
			else:
				harness.module.handle_back()
			harness.close_box()
			runner.assert_true(harness.box() == null, closing + " closes the notice")
	harness.stop()

func _test_remove(runner: Node) -> void:
	var harness = _open(runner)
	harness.ask_to_remove()
	runner.assert_true(harness.box() == null, "removal needs a name")
	harness.type("zed")
	harness.ask_to_remove()
	runner.assert_true(harness.box() == null, "removal is off while typing")
	harness.stop()
	harness = _open(runner, NAMES)
	harness.key(KEY_DOWN)
	harness.ask_to_remove()
	var box = harness.box()
	runner.assert_true(box != null and box.message.contains("Anna"), "the question names the player")
	harness.click(OUTSIDE_POINT)
	harness.key(KEY_ENTER)
	runner.assert_true(not box.is_answered, "other input is ignored")
	var left_frames = 0
	var right_frames = 0
	for ii in 10:
		var former = box.figure_frames.duplicate()
		harness.step()
		left_frames += posmod(box.figure_frames[box.LEFT_TIMER] - former[box.LEFT_TIMER], 8)
		right_frames += posmod(box.figure_frames[box.RIGHT_TIMER] - former[box.RIGHT_TIMER], 8)
	runner.assert_true(left_frames == 6 and right_frames == 8, "the figures keep their own pace")
	harness.key(KEY_N, "n".unicode_at(0))
	runner.assert_true(box.is_answered and not box.choice_named("yes").actor.visible, "a key answer hides the other button")
	harness.step()
	runner.assert_true(harness.box() == box, "the box waits for the click")
	harness.close_box()
	runner.assert_true(harness.box() == null and harness.module.session.has_profile("Anna"), "no keeps the player")
	harness.ask_to_remove()
	harness.click(Vector2(RrfAssets.QUESTION_LEFT_REGION.get_center()))
	harness.close_box()
	var stored = RrfSession.load_from(SAVE_DIRECTORY, harness.module.words().progress_clock())
	runner.assert_true(not stored.has_profile("Anna") and harness.roster().selected_name() == "Bob", "yes removes the player and keeps the place")
	harness.row(0, InputEvent.DEVICE_ID_EMULATION)
	harness.step(6)
	runner.assert_true(harness.box() != null and harness.box().message.contains("Amy"), "a held row asks to remove it")
	harness.module.handle_back()
	harness.close_box()
	harness.row(1, InputEvent.DEVICE_ID_EMULATION)
	harness.row(1, InputEvent.DEVICE_ID_EMULATION, false)
	runner.assert_true(harness.roster().selected == 1 and harness.box() == null, "a tap acts on release")
	harness.stop()

func _test_sounds_and_presses(runner: Node) -> void:
	var harness = _open(runner, NAMES)
	harness.finishes_sounds = false
	_reopen(harness)
	var screen = harness.screen()
	var first = screen.welcome_handle
	harness.finish_voices()
	harness.step()
	runner.assert_true(first != TlcSoundPool.NO_HANDLE and screen.welcome_handle > first, "the second welcome clip follows the first")
	var second = screen.welcome_handle
	harness.key(KEY_DOWN)
	runner.assert_true(screen.welcome_handle == TlcSoundPool.NO_HANDLE and not screen._pool.is_active(second) and harness.roster().selected == 1, "a key stops the welcome and still acts")
	runner.assert_true(screen.buttons.pressed_name() == "next", "a key shows the press")
	harness.step()
	runner.assert_true(screen.buttons.pressed_name() == "next", "a press just before a tick outlasts that tick")
	harness.step()
	runner.assert_true(screen.buttons.pressed_name() == "", "the press ends on the second tick")
	harness.button("erase")
	runner.assert_true(screen.buttons.pressed_name() == "erase", "a click shows the press")
	harness.stop()

func _test_leave(runner: Node) -> void:
	for method in ["button", "escape", "back"]:
		var harness = _open(runner, NAMES)
		harness.type("zed")
		if method == "button":
			harness.button("quit")
		elif method == "escape":
			harness.key(KEY_ESCAPE)
		else:
			harness.module.handle_back()
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.box() != null and harness.screen().buttons.pressed_name() == "quit", method + " asks before quitting")
		harness.key(KEY_N, "n".unicode_at(0))
		harness.close_box()
		runner.assert_true(harness.box() == null and harness.roster().typed == "Zed" and harness.screen().buttons.pressed_name() == "", "no returns with the text kept")
		harness.key(KEY_ESCAPE)
		harness.step(CHANGE_TICKS)
		harness.key(KEY_Y, "y".unicode_at(0))
		harness.close_box()
		runner.assert_true(harness.exit_count == 1, "yes leaves the game")
		harness.stop()

func _test_routes(runner: Node) -> void:
	for route in preload("res://testing/suites/rrf_exit_route_sign_in.gd").ROUTES:
		var harness = _open(runner)
		var routes = preload("res://testing/suites/rrf_exit_routes.gd").new()
		var portal_host = Node.new()
		portal_host.set_script(preload("res://testing/suites/rrf_sign_in_route_host.gd"))
		portal_host.module = harness.module
		portal_host.game_host = harness.host
		runner.assert_true(routes.leave(portal_host, route), "exit route " + route + " leaves the game")
		portal_host.free()
		harness.stop()
