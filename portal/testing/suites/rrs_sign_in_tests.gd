extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrs_sign_in/"
const PACK_PATH = "res://retail/rrs.tlczip"
const SEED = 7
const NAMES = ["Amy", "Bob", "Cat", "Dan", "Eve", "Fay", "Gus", "Hal", "Ivy", "Jo"]
const OUTSIDE_POINT = Vector2(10, 10)
const SIGN_IN = "sign_in"

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrsModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrsSignInScreen:
		return module.flow.base_screen() as RrsSignInScreen

	func roster() -> RrsSignInRoster:
		return screen().roster

	func session() -> RrsSession:
		return module.session

	func key(keycode: Key, unicode: int = 0, control: bool = false, settle: bool = true) -> void:
		var event = EngineTestSupport.key_press(keycode)
		event.unicode = unicode
		event.ctrl_pressed = control
		module.flow.handle_input(event)
		if settle:
			step()

	func type(text: String) -> void:
		for ii in text.length():
			key(text.substr(ii, 1).to_upper().unicode_at(0) as Key, text.unicode_at(ii))

	func pointer(point: Vector2, pressed: bool = true, double: bool = false, device: int = 0) -> void:
		var event = EngineTestSupport.mouse_press(point, MOUSE_BUTTON_LEFT, pressed)
		event.double_click = double
		event.device = device
		module.flow.handle_input(event)

	func row_point(row: int) -> Vector2:
		return Vector2(screen().row_rect(row).get_center())

	func press_row(row: int, double: bool = false) -> void:
		pointer(row_point(row), true, double)
		pointer(row_point(row), false)
		step()

	func press_spot(spot_name: String) -> void:
		click(Vector2(screen().hotspots.spot_rect(spot_name).get_center()))
		step()

	func dialog() -> TlcFormDialog:
		return module.flow.top_screen() as TlcFormDialog

	func dialog_click(button_name: String) -> void:
		var box = dialog()
		click(Vector2(box.hotspots.spot_rect(box.button_spot(button_name)).get_center()))
		step(2)

	func top_placeholder() -> String:
		if module.flow.top_screen() is RrsQuitQuestion:
			return "quit_question"
		var top = module.flow.top_screen() as RrsPlaceholderScreen
		return top.screen_name if top != null else ""

	func playing(handle: int) -> bool:
		return host.sound_pool.is_active(handle)

	func finish_instruction() -> void:
		host.sound_pool.stop(screen().instruction_handle)
		step()

	func drawn(sheet_key: String) -> Array:
		return screen().sheet_composition.actor(int(sheet_key.get_slice(":", 1))).drawn_cels.map(func(cel): return cel.cel)

	func texts(ink: int = -1) -> Array:
		return screen().rows.label_entries().filter(func(entry): return ink < 0 or entry.ink == ink).map(func(entry): return entry.text)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_layout(runner)
	_test_typing(runner)
	_test_matching(runner)
	_test_new_and_same_name(runner)
	_test_backspace(runner)
	_test_limit(runner)
	_test_scrolling(runner)
	_test_removal(runner)
	_test_sounds_and_welcome(runner)
	_test_leaving(runner)
	_test_quit_and_idle(runner)

func _open(runner: Node, names: Array = [], active: String = "", muted: bool = false) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrs", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrsAssets.NATIVE_SIZE)
	harness.module = RrsModule.new()
	harness.start_module()
	var session = harness.module.session
	for player_name in names:
		session.create_profile(player_name)
	session.set_active_profile(active)
	session.random.seed = SEED
	session.music_enabled = not muted
	harness.module.replace_screen(SIGN_IN)
	harness.step()
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_layout(runner: Node) -> void:
	var harness = _open(runner, ["Amy"])
	var screen = harness.screen()
	var rows_ok = true
	for row in 6:
		rows_ok = rows_ok and screen.row_rect(row) == Rect2i(68, 152 + 34 * row, 480, 32) and screen.rows.baseline(row) == 176 + 34 * row
	runner.assert_true(rows_ok, "six rows with baselines 176 to 346")
	runner.assert_true(screen.hotspots.spot_rect("up") == Rect2i(62, 114, 30, 53) and screen.hotspots.spot_rect("down") == Rect2i(62, 340, 30, 53), "the arrow regions")
	var corners = {"new": Vector2i(150, 365), "enter": Vector2i(440, 363), "quit": Vector2i(498, 362)}
	runner.assert_true(corners.keys().all(func(spot): return screen.hotspots.spot_rect(spot).position == corners[spot] and screen.controls[spot].drawn_cels.back().position.x >= corners[spot].x - 1), "the three controls at their corners")
	var points = screen.rows.label_entries()[1]
	runner.assert_true(points.text == "0" and points.position.x + screen.rows.font.measure("0") == 368 and points.position.y == 176, "points end at x 368")
	var record = harness.session().profiles["Amy"]
	for rank in 6:
		record.rank = rank
		record.total_points = 123456
		screen.refresh()
		var picture = screen.rows.rank_actors[0].drawn_cels
		runner.assert_true(picture.size() == 1 and picture[0].cel == rank + 1, "rank " + str(rank) + " shows picture " + str(rank + 1))
	runner.assert_true("99,999" in harness.texts() and RrsSignInRows.points_text(1234, 99999) == "1,234", "points show at most 99,999")
	runner.assert_true(screen.rows.rank_actors[1].drawn_cels.is_empty(), "an empty row has no rank picture")
	var control = screen.controls["new"]
	var pictures = [control.drawn_cels.back().cel]
	harness.press_spot("new")
	for ii in 5:
		harness.module.stage.advance_actors(125)
		pictures.append(control.drawn_cels.back().cel)
	runner.assert_true(pictures.slice(0, 5) == [0, 1, 2, 3, 0] and pictures[5] == 0, "a press plays the four pictures once and rests: " + str(pictures))
	_close(harness)

func _test_typing(runner: Node) -> void:
	var harness = _open(runner)
	runner.assert_true(harness.roster().is_lone_blank() and harness.host.text_entry_active, "an empty list begins a blank name with the keyboard")
	harness.key(KEY_SPACE, 32)
	runner.assert_true(harness.roster().typed == "", "a first space is refused")
	harness.type("aNN lEE")
	runner.assert_true(harness.roster().typed == "ANN LEE", "capitals at the start and after a space")
	_close(harness)
	harness = _open(runner)
	harness.type("o'neil 2")
	runner.assert_true(harness.roster().typed == "O'neil 2", "signs and digits are typed")
	_close(harness)
	harness = _open(runner)
	harness.type("iiiiiiiiiiiiiii")
	runner.assert_true(harness.roster().typed.length() == 15, "15 characters fit")
	harness.type("i")
	runner.assert_true(harness.roster().typed.length() == 15, "the 16th is refused")
	_close(harness)
	harness = _open(runner)
	harness.type("WWWWWWWWWWWWWWW")
	var typed = harness.roster().typed
	var font = harness.screen().rows.font
	runner.assert_true(typed.length() < 15 and font.measure(typed) <= 159 and font.measure(typed + "W") > 159, "a text wider than 159 pixels is refused")
	_close(harness)

func _test_matching(runner: Node) -> void:
	var harness = _open(runner, ["Amy", "Bob", "Cat"], "Amy")
	harness.type("bo")
	runner.assert_true(harness.roster().selected_name() == "Bob" and harness.texts(160) == ["Bo"], "a prefix chooses the first match and shows it typed")
	harness.key(KEY_ENTER)
	runner.assert_true(harness.session().active_profile == "Bob" and harness.session().profile_count() == 3, "the saved spelling signs in")
	_close(harness)
	harness = _open(runner, ["Amy", "Cat"], "Amy")
	harness.type("b")
	runner.assert_true(harness.roster().names == ["Amy", "B", "Cat"] and harness.roster().pending_index == 1, "an unmatched text is pending at its sorted place")
	runner.assert_true(harness.texts(147).count("0") == 2 and harness.screen().rows.rank_actors[1].drawn_cels.is_empty(), "a pending name has no points or rank")
	harness.press_row(0)
	harness.key(KEY_UP)
	harness.press_spot("down")
	runner.assert_true(harness.roster().pending_index == 1 and harness.roster().selected == 1, "rows and arrows are refused while pending")
	_close(harness)

func _test_new_and_same_name(runner: Node) -> void:
	var harness = _open(runner, ["Amy", "Bobby"], "Amy")
	harness.type("bo")
	harness.press_spot("new")
	runner.assert_true(harness.roster().names == ["Amy", "Bo", "Bobby"] and harness.roster().new_flag, "New keeps the typed text before the saved name")
	harness.type("bb")
	runner.assert_true(harness.roster().has_pending() and harness.roster().typed == "Bobb", "a new name never matches")
	_close(harness)
	for entry in ["bOBBY", "bobby  "]:
		harness = _open(runner, ["Amy", "Bobby"], "Amy")
		harness.press_spot("new")
		harness.type(entry)
		harness.key(KEY_ENTER)
		runner.assert_true(harness.session().active_profile == "Bobby" and harness.session().profile_count() == 2, "a new name equal to a saved one signs in that player: " + entry)
		_close(harness)
	harness = _open(runner, ["Amy"], "Amy")
	harness.press_spot("new")
	harness.press_spot("enter")
	runner.assert_true(not harness.screen().locked and harness.screen().welcome_handle == TlcSoundPool.NO_HANDLE and harness.roster().is_lone_blank() == false, "a blank name is not accepted")
	_close(harness)

func _test_backspace(runner: Node) -> void:
	var harness = _open(runner, ["Amy", "Bob"], "Amy")
	harness.type("bz")
	harness.key(KEY_BACKSPACE)
	runner.assert_true(not harness.roster().has_pending() and harness.roster().selected_name() == "Bob" and harness.roster().typed == "B", "Backspace matches again")
	harness.key(KEY_BACKSPACE)
	runner.assert_true(harness.roster().typed == "" and harness.roster().selected_name() == "Bob", "a saved name stays chosen")
	harness.type("az")
	harness.key(KEY_BACKSPACE)
	harness.key(KEY_BACKSPACE)
	runner.assert_true(harness.roster().names == ["Amy", "Bob"] and not harness.roster().has_pending(), "the pending name leaves with its last letter")
	harness.press_spot("new")
	harness.key(KEY_BACKSPACE)
	runner.assert_true(harness.roster().names == ["Amy", "Bob"] and not harness.roster().new_flag, "a blank new name disappears")
	_close(harness)
	harness = _open(runner)
	harness.key(KEY_BACKSPACE)
	harness.key(KEY_R, 0, true)
	runner.assert_true(harness.roster().is_lone_blank() and harness.dialog() == null, "the lone blank name is kept")
	_close(harness)

func _test_limit(runner: Node) -> void:
	var names: Array = []
	for ii in 99:
		names.append(ShellTestSupport.numbered_name(ii))
	var harness = _open(runner, names, names[0])
	harness.press_spot("new")
	runner.assert_true(harness.dialog() != null, "New opens the full message at 99")
	harness.dialog_click("ok")
	harness.type("p")
	runner.assert_true(harness.dialog() == null and harness.roster().typed == "P", "matching letters still work")
	harness.type("z")
	runner.assert_true(harness.dialog() != null and harness.roster().typed == "P", "an unmatched letter is dropped with the message")
	harness.key(KEY_ENTER)
	harness.step()
	runner.assert_true(harness.dialog() == null, "Enter closes the message")
	_close(harness)
	harness = _open(runner, names.slice(0, 98), names[0])
	harness.type("zz")
	harness.press_spot("new")
	runner.assert_true(harness.dialog() != null, "New opens the message at 98 saved and one pending")
	_close(harness)

func _test_scrolling(runner: Node) -> void:
	for expected in [[0, 0], [2, 0], [3, 1], [9, 4]]:
		var harness = _open(runner, NAMES, NAMES[expected[0]])
		runner.assert_true(harness.roster().selected == expected[0] and harness.roster().top == expected[1], "entry at place " + str(expected[0]) + " starts at row " + str(expected[1]))
		_close(harness)
	var harness = _open(runner, NAMES, "Amy")
	var down_tops: Array = []
	for ii in 10:
		harness.key(KEY_DOWN)
		down_tops.append(harness.roster().top)
	runner.assert_true(harness.roster().selected == 9 and down_tops == [0, 0, 0, 0, 1, 2, 3, 4, 4, 4], "down keeps one more name visible: " + str(down_tops))
	var up_tops: Array = []
	for ii in 10:
		harness.press_spot("up")
		up_tops.append(harness.roster().top)
	runner.assert_true(harness.roster().selected == 0 and up_tops == [4, 4, 4, 4, 3, 2, 1, 0, 0, 0], "up keeps one more name visible: " + str(up_tops))
	harness.press_row(5)
	runner.assert_true(harness.roster().selected == 5 and harness.roster().top == 0, "a press on a row does not scroll")
	_close(harness)
	harness = _open(runner, ["Amy", "Bob", "Cat"], "Cat")
	runner.assert_true(harness.roster().top == 0, "a short list does not scroll")
	_close(harness)

func _test_removal(runner: Node) -> void:
	var harness = _open(runner, ["Amy", "Bob", "Cat"], "Bob")
	for way in ["click", "enter", "escape", "back"]:
		harness.key(KEY_R, 0, true)
		runner.assert_true(harness.dialog() != null, "Ctrl+R asks, then " + way)
		match way:
			"click":
				harness.dialog_click("no")
			"enter":
				harness.key(KEY_ENTER)
			"escape":
				harness.key(KEY_ESCAPE)
			"back":
				harness.module.handle_back()
		harness.step(2)
		runner.assert_true(harness.dialog() == null and harness.session().profile_count() == 3, way + " keeps the name")
	harness.pointer(harness.row_point(2), true, false, InputEvent.DEVICE_ID_EMULATION)
	harness.step(5)
	runner.assert_true(harness.dialog() == null and harness.roster().selected_name() == "Bob", "a touch chooses nothing before release or hold")
	harness.step(3)
	runner.assert_true(harness.dialog() != null and harness.roster().selected_name() == "Cat", "a 600 ms hold asks")
	harness.dialog_click("yes")
	var stored = JSON.parse_string(FileAccess.get_file_as_string(SAVE_DIRECTORY.path_join(TlcProfileStore.FILE_NAME)))
	runner.assert_true(not harness.session().has_profile("Cat") and not stored.profiles.has("Cat") and harness.roster().selected_name() == "Bob", "Yes deletes, saves, and chooses the next name")
	for ii in 2:
		harness.key(KEY_R, 0, true)
		harness.dialog_click("yes")
	runner.assert_true(harness.session().profile_count() == 0 and harness.roster().is_lone_blank(), "removing the only name begins a blank one")
	_close(harness)

func _test_sounds_and_welcome(runner: Node) -> void:
	var harness = _open(runner)
	var table = harness.screen().table
	var music = harness.host.music_player
	runner.assert_true(harness.screen().instruction_key == table.empty_list.sound, "the empty list instruction")
	harness.type("kim")
	runner.assert_true(harness.playing(harness.screen().instruction_handle) and music.is_idle(), "typing does not cut the instruction")
	harness.key(KEY_ENTER)
	var screen = harness.screen()
	runner.assert_true(screen.welcome_key == table.new_player.sound and screen.curtain == null and not harness.playing(screen.instruction_handle), "a new player keeps the picture")
	harness.step()
	runner.assert_true(music.is_idle(), "music does not start after acceptance")
	harness.key(KEY_ESCAPE)
	harness.key(KEY_R, 0, true)
	harness.press_row(0)
	harness.press_spot("new")
	harness.press_spot("quit")
	harness.module.handle_back()
	harness.step(2)
	runner.assert_true(harness.screen() == screen and harness.module.flow.overlays().is_empty() and harness.roster().typed == "Kim", "everything is locked")
	var record = harness.session().profiles["Kim"]
	runner.assert_true(record.activity == -2 and record.place == 0 and record.total_points == 0 and record.rank == 0, "a new profile")
	harness.host.sound_pool.stop(screen.welcome_handle)
	harness.step(2)
	runner.assert_true(harness.module.current_route.name == "transition" and FileAccess.file_exists(SAVE_DIRECTORY.path_join(TlcProfileStore.FILE_NAME)), "the stop opens through transition")
	_close(harness)
	harness = _open(runner, ["Amy"], "Amy")
	music = harness.host.music_player
	runner.assert_true(harness.screen().instruction_key == table.returning_list.sound, "the returning list instruction")
	harness.finish_instruction()
	runner.assert_true(music.current_key() == table.music and music.is_looping(), "music loops after the instruction")
	harness.session().profiles["Amy"].activity = 3
	harness.press_row(0, true)
	runner.assert_true(harness.screen().welcome_key in table.welcome_back.sounds and harness.screen().curtain != null, "a double click welcomes back on black")
	runner.assert_true(harness.session().profiles["Amy"].activity == -1 and not music.is_idle(), "a returning player at place 0 gets counter -1")
	_close(harness)
	harness = _open(runner, ["Amy"], "Amy", true)
	harness.finish_instruction()
	runner.assert_true(harness.host.music_player.is_paused(), "music starts silent when turned off")
	harness.key(KEY_ENTER)
	runner.assert_true(harness.screen().welcome_key == harness.screen().table.new_player.sound and harness.screen().curtain == null and harness.session().profiles["Amy"].activity == -2, "counter -2 counts as new again")
	_close(harness)

func _test_leaving(runner: Node) -> void:
	var harness = _open(runner, ["Amy", "Bob"], "Amy")
	harness.pointer(harness.row_point(1), true, false, InputEvent.DEVICE_ID_EMULATION)
	harness.pointer(harness.row_point(1), false, false, InputEvent.DEVICE_ID_EMULATION)
	runner.assert_true(harness.roster().selected_name() == "Bob" and not harness.host.text_entry_active, "a tap chooses on release")
	harness.pointer(harness.row_point(1), true, false, InputEvent.DEVICE_ID_EMULATION)
	harness.pointer(harness.row_point(1), false, false, InputEvent.DEVICE_ID_EMULATION)
	runner.assert_true(harness.host.text_entry_active, "a tap on the chosen row opens the keyboard")
	harness.session().profiles["Bob"].place = 2
	harness.pointer(harness.row_point(1), true, true, InputEvent.DEVICE_ID_EMULATION)
	runner.assert_true(harness.screen().locked and not harness.host.text_entry_active and harness.session().profiles["Bob"].activity == -2, "a second tap signs in and closes the keyboard")
	harness.host.sound_pool.stop(harness.screen().welcome_handle)
	harness.step(2)
	runner.assert_true(harness.module.current_route.name == "transition" and harness.session().current_stop() == RrsProgress.current_stop(harness.session().profiles["Bob"], harness.module.words().play_order()), "the stop at the player's place")
	_close(harness)

func _test_quit_and_idle(runner: Node) -> void:
	var harness = _open(runner, ["Amy"], "Amy")
	harness.type("zed")
	for way in ["control", "escape", "back"]:
		match way:
			"control":
				harness.press_spot("quit")
			"escape":
				harness.key(KEY_ESCAPE)
			"back":
				harness.module.handle_back()
		harness.step()
		runner.assert_true(harness.top_placeholder() == "quit_question" and not harness.playing(harness.screen().instruction_handle), way + " asks to quit and stops the instruction")
		harness.module.go_back()
		harness.step(2)
		runner.assert_true(harness.module.flow.overlays().is_empty() and harness.roster().typed == "Zed", way + " returns with the typed text")
	runner.assert_true(not harness.host.music_player.is_idle(), "music follows the closed question")
	harness.key(KEY_TAB)
	harness.key(KEY_P, 0, true)
	harness.key(KEY_F1)
	var sounds = harness.host.sound_pool.playing_handles()
	harness.step(3000)
	runner.assert_true(harness.module.flow.overlays().is_empty() and harness.host.sound_pool.playing_handles() == sounds and harness.module.current_route.name == SIGN_IN, "no idle line and no bezel or options")
	_close(harness)
