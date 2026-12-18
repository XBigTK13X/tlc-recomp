extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrk_sign_in/"
const PACK_PATH = "res://retail/rrk.tlczip"
const CHANGE_TICKS = 3
const LETTER_ROWS = [132, 186, 238]
const NAMES = ["Amy", "Bob", "Cat", "Dan", "Eve"]
const OUTSIDE_POINT = Vector2(10, 10)

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrkSignInScreen:
		return module.flow.base_screen() as RrkSignInScreen

	func top_name() -> String:
		var top = module.flow.top_screen()
		return top.screen_name if top is RrkPlaceholderScreen or top is RrkQuitScreen else ""

	func press_spot(spot_name: String) -> void:
		click(Vector2(screen().hotspots.spot_rect(spot_name).get_center()))
		step()

	func key(keycode: Key, unicode: int = 0, control: bool = false) -> void:
		var event = EngineTestSupport.key_press(keycode)
		event.unicode = unicode
		event.ctrl_pressed = control
		module.flow.handle_input(event)

	func type(text: String) -> void:
		for ii in text.length():
			var keycode = KEY_SPACE if text[ii] == " " else text.substr(ii, 1).to_upper().unicode_at(0)
			key(keycode as Key, text.unicode_at(ii))

	func dialog_click(spot_name: String) -> void:
		var top = module.flow.top_screen()
		click(Vector2(top.hotspots.spot_rect(spot_name).get_center()))
		step(CHANGE_TICKS)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_layout(runner)
	_test_typing(runner)
	_test_limits_and_sounds(runner)
	_test_matching(runner)
	_test_start(runner)
	_test_replay(runner)
	_test_remove(runner)
	_test_leave(runner)
	_test_exit_routes(runner)

func _open(runner: Node, names: Array = [], complete: bool = false) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrk", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = RrkModule.new()
	harness.start_module()
	for player_name in names:
		harness.module.session.create_profile(player_name)
	if complete:
		harness.module.session.set_active_profile(names[0])
		for path in range(1, RrkAssets.PATH_COUNT + 1):
			harness.module.session.set_counter(path, RrkProgress.SUPPLY_MAX)
			harness.module.session.award_bonus(path)
	harness.module.replace_screen("sign_in", 0)
	harness.step(CHANGE_TICKS)
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_layout(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	runner.assert_true(screen != null and harness.module.stage.background_key == RrkAssets.SIGN_IN_BACKGROUND and harness.module.stage.palette_key == RrkAssets.SIGN_IN_PALETTE, "sign in shows its backdrop and palette")
	var rows_ok = true
	for row in 3:
		rows_ok = rows_ok and screen.hotspots.spot_rect("row_" + str(row)).position == Vector2i(95, [49, 74, 98][row])
	runner.assert_true(rows_ok, "the three name rows start at x 95 and y 49, 74, 98")
	var grid_ok = true
	for ii in 26:
		var expected = Vector2i(85 + 54 * (ii % 9), LETTER_ROWS[ii / 9])
		grid_ok = grid_ok and screen.hotspots.spot_rect("letter_" + str(ii)).position == expected
	runner.assert_true(grid_ok, "the 26 letter buttons sit on the 9 column grid")
	runner.assert_true(screen.hotspots.spot_rect("delete").position == Vector2i(517, 238) and screen.hotspots.spot_rect("space").position == Vector2i(165, 291), "Delete Letter and Space sit at their retail positions")
	var buttons = [Vector2i(86, 350), Vector2i(208, 350), Vector2i(329, 350), Vector2i(451, 350)]
	var names = ["practice", "new", "start", "leave"]
	var buttons_ok = true
	for ii in 4:
		buttons_ok = buttons_ok and screen.hotspots.spot_rect(names[ii]).position == buttons[ii]
	runner.assert_true(buttons_ok, "Practice, New Player, Start, and Leave sit in a row")
	runner.assert_true(not harness.host.text_entry_active, "touch text entry stays off because the clipboard letters cover typing")
	_close(harness)

func _test_typing(runner: Node) -> void:
	var harness = _open(runner)
	harness.type("abc")
	runner.assert_true(harness.screen().roster.typed == "Abc", "typing abc gives Abc")
	harness.screen().roster.typed = ""
	harness.screen().roster.names.clear()
	harness.screen().roster.pending_index = -1
	harness.type("ab c")
	runner.assert_true(harness.screen().roster.typed == "Ab C", "typing ab c gives Ab C")
	harness.key(KEY_1, ord("1"))
	harness.key(KEY_PERIOD, ord("."))
	runner.assert_true(harness.screen().roster.typed == "Ab C", "digits and punctuation are ignored")
	harness.press_spot("letter_3")
	runner.assert_true(harness.screen().roster.typed == "Ab Cd", "a letter button types a letter")
	harness.press_spot("space")
	harness.press_spot("delete")
	runner.assert_true(harness.screen().roster.typed == "Ab Cd", "Delete Letter removes the space just added")
	_close(harness)

func _test_limits_and_sounds(runner: Node) -> void:
	var harness = _open(runner)
	harness.type("abcdefghijklmno")
	runner.assert_true(harness.screen().roster.typed.length() == 15, "the entry holds 15 characters")
	harness.type("p")
	runner.assert_true(harness.screen().roster.typed == "Abcdefghijklmnp", "the 16th letter replaces the 15th")
	_close(harness)
	harness = _open(runner)
	var pool = harness.host.sound_pool
	harness.key(KEY_SPACE, 32)
	runner.assert_true(harness.screen().roster.typed == "" and harness.screen().last_letter_handle >= 0 and pool.is_active(harness.screen().last_letter_handle), "Space with an empty entry adds nothing and plays the space clip")
	harness.press_spot("letter_0")
	var first_handle = harness.screen().last_letter_handle
	harness.press_spot("letter_1")
	runner.assert_true(not pool.is_active(first_handle) and pool.is_active(harness.screen().last_letter_handle), "a letter press stops the previous letter clip")
	_close(harness)

func _test_matching(runner: Node) -> void:
	var harness = _open(runner, NAMES)
	var screen = harness.screen()
	runner.assert_true(screen.view.row_texts() == ["Amy", "Bob", "Cat"] and screen.arrows_enabled(), "five names show three rows with the arrows on")
	harness.type("b")
	runner.assert_true(screen.roster.selected_name() == "Bob" and screen.roster.highlighted_row() == 1, "typed text selects the first name that begins with it")
	harness.type("x")
	runner.assert_true(screen.roster.has_pending() and screen.roster.selected_name() == "Bx" and not screen.arrows_enabled(), "no match shows a new name and turns the arrows off")
	harness.key(KEY_BACKSPACE)
	harness.key(KEY_BACKSPACE)
	runner.assert_true(screen.roster.typed == "" and screen.view.row_texts() == ["Amy", "Bob", "Cat"] and not screen.roster.has_pending(), "Backspace to an empty entry restores the list")
	harness.press_spot("arrow_down")
	harness.press_spot("arrow_down")
	harness.press_spot("arrow_down")
	runner.assert_true(screen.roster.top == 1 and screen.view.row_texts() == ["Bob", "Cat", "Dan"], "the down arrow scrolls the list one name at a time")
	harness.press_spot("row_2")
	runner.assert_true(screen.roster.selected_name() == "Dan", "a row click selects that row")
	harness.press_spot("new")
	runner.assert_true(screen.new_mode and screen.view.row_texts() == ["Amy", "Bob"] and screen.chosen_name() == "", "New Player empties the first row")
	_close(harness)

func _test_start(runner: Node) -> void:
	var harness = _open(runner)
	harness.press_spot("start")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_route.name == "sign_in" and harness.module.session.profile_count() == 0, "Start with an empty entry does nothing")
	harness.type("kim")
	harness.press_spot("start")
	harness.step(CHANGE_TICKS)
	var intro = harness.module.flow.base_screen()
	runner.assert_true(harness.module.session.has_profile("Kim") and intro is RrkIntroScreen and intro.current_stage == 9 and not harness.module.session.practice, "Start with a new name adds it and routes to intro stage 9")
	_close(harness)
	harness = _open(runner, NAMES)
	harness.press_spot("start")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_route == {"name": "campsite", "path": 12} and harness.module.session.active_profile == "Amy", "Start with an existing name routes to campsite mode 12")
	_close(harness)
	harness = _open(runner, NAMES)
	harness.press_spot("practice")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_route.name == "practice" and harness.module.session.practice, "Practice loads the name and routes to practice")
	_close(harness)

func _test_replay(runner: Node) -> void:
	var harness = _open(runner, NAMES, true)
	harness.press_spot("start")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.flow.top_screen() is RrkSignInReplayScreen and harness.module.session.is_complete(), "Start with a complete game pushes the replay box")
	harness.dialog_click("first")
	runner.assert_true(harness.module.current_route == {"name": "campsite", "path": 12} and harness.module.session.total_collected() == 0, "Replay left resets progress and routes to campsite mode 12")
	_close(harness)
	harness = _open(runner, NAMES, true)
	harness.press_spot("start")
	harness.step(CHANGE_TICKS)
	harness.click(OUTSIDE_POINT)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.flow.top_screen() is RrkSignInReplayScreen, "the replay box ignores clicks outside its buttons")
	harness.dialog_click("second")
	runner.assert_true(harness.module.current_route.name == "closing" and harness.module.session.is_complete(), "Replay right routes to closing")
	_close(harness)

func _test_remove(runner: Node) -> void:
	var harness = _open(runner)
	harness.key(KEY_R, 0, true)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.flow.top_screen() == harness.screen(), "Ctrl+R with an empty row does nothing")
	_close(harness)
	harness = _open(runner, NAMES)
	harness.key(KEY_R, 0, true)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.flow.top_screen() is RrkSignInRemoveScreen, "Ctrl+R with a selected name opens the remove dialog")
	harness.click(OUTSIDE_POINT)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.flow.top_screen() is RrkSignInRemoveScreen, "the remove dialog ignores clicks outside its buttons")
	harness.dialog_click("second")
	runner.assert_true(harness.module.flow.top_screen() == harness.screen() and harness.module.session.has_profile("Amy"), "No keeps the name")
	harness.key(KEY_R, 0, true)
	harness.step(CHANGE_TICKS)
	harness.dialog_click("first")
	runner.assert_true(harness.module.flow.top_screen() == harness.screen() and not harness.module.session.has_profile("Amy") and harness.screen().view.row_texts() == ["Bob", "Cat", "Dan"], "Yes deletes the name and its profile")
	harness.key(KEY_R, 0, true)
	harness.step(CHANGE_TICKS)
	harness.key(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.flow.top_screen() == harness.screen() and harness.module.session.has_profile("Bob"), "Escape in the remove dialog answers No")
	_close(harness)

func _test_leave(runner: Node) -> void:
	for method in ["button", "escape", "back"]:
		var harness = _open(runner, NAMES)
		if method == "button":
			harness.press_spot("leave")
		elif method == "escape":
			harness.key(KEY_ESCAPE)
		else:
			harness.module.handle_back()
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.top_name() == "quit_box", "Leave by " + method + " pushes the quit box")
		_close(harness)

func _test_exit_routes(runner: Node) -> void:
	for route in ["sign_in_leave", "sign_in_remove", "sign_in_replay"]:
		var harness = _open(runner)
		var routes = preload("res://testing/suites/rrk_exit_routes.gd").new()
		var portal_host = Node.new()
		portal_host.set_script(preload("res://testing/suites/rrk_exit_route_host.gd"))
		portal_host.module = harness.module
		portal_host.game_host = harness.host
		runner.assert_true(routes.leave(portal_host, route), "exit route " + route + " leaves the game")
		portal_host.free()
		_close(harness)
