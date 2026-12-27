extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const PACK_PATH = "res://retail/rr3.tlczip"
const SAVE_DIRECTORY = "user://test_rr3_sign_in/"
const MAIN_MENU_SCREEN = "res://game/rr3/screen/rr3_main_menu_screen.gd"
const SETTLE_TICKS = 6
const DISSOLVE_TICKS = 6
const LEAVE_TICKS = 8

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: Rr3Module

	func screen() -> Rr3SignInScreen:
		return module.flow.base_screen() as Rr3SignInScreen

	func dialog() -> TlcFormDialog:
		return module.flow.top_screen() as TlcFormDialog

	func message() -> String:
		return dialog().message_runs[0].text if dialog() != null else ""

	func key(keycode: Key, unicode: int = 0, control: bool = false) -> void:
		var event = EngineTestSupport.key_press(keycode)
		event.unicode = unicode
		event.ctrl_pressed = control
		module.flow.handle_input(event)

	func type(text: String) -> void:
		for ii in text.length():
			key(text.substr(ii, 1).to_upper().unicode_at(0) as Key, text.unicode_at(ii))

	func press_spot(spot_name: String) -> void:
		click(Vector2(screen().hotspots.spot_rect(spot_name).get_center()))
		step()

	func answer(button_name: String) -> void:
		click(Vector2(dialog().hotspots.spot_rect(dialog().button_spot(button_name)).get_center()))
		step(2)

	func row_point(row: int) -> Vector2:
		return Vector2(150, Rr3Assets.SIGN_IN_ROW_HIT_RECT.position.y + row * Rr3Assets.SIGN_IN_ROW_STRIDE + 5)

	func release(point: Vector2) -> void:
		var event = EngineTestSupport.mouse_press(point)
		event.pressed = false
		module.flow.handle_input(event)

	func states() -> Array:
		return screen().view.button_enabled

	func _module() -> TlcShellModule:
		return module

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_layout_and_empty_roster(runner)
	_test_typing(runner)
	_test_selection_and_scrolling(runner)
	_test_new_and_duplicate(runner)
	_test_cap(runner)
	_test_removal(runner)
	_test_sound_control(runner)
	_test_exits(runner)
	_test_start(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "RR3 Sign-In logs no errors " + str(errors))

func _sign_in(runner: Node, profile_names: Array = []) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var session = Rr3Session.load_from(SAVE_DIRECTORY)
	for profile_name in profile_names:
		session.create_profile(profile_name)
	session.save()
	var harness = Harness.new()
	harness.attach(runner, "rr3", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = Rr3Module.new()
	harness.start_module()
	harness.finishes_sounds = false
	harness.module.show_sign_in()
	harness.step(SETTLE_TICKS)
	return harness

func _test_layout_and_empty_roster(runner: Node) -> void:
	var harness = _sign_in(runner)
	var screen = harness.screen()
	runner.assert_true(screen != null and harness.module.stage.background_key == Rr3Assets.SIGN_IN_BACKGROUND and harness.module.stage.palette_key == Rr3Assets.SIGN_IN_PALETTE, "Sign-In shows its scene")
	runner.assert_true(harness.host.use_music_player().current_key() == Rr3Assets.MAIN_MENU_MUSIC and harness.host.sound.current_key() == Rr3Assets.SIGN_IN_PROMPT_SOUND, "the song and the instruction start")
	runner.assert_true(screen.view.button_labels.all(func(label): return label.text != ""), "the three buttons are labelled")
	runner.assert_true(screen.roster.has_pending() and screen.roster.pending_name() == "" and harness.states() == [true, false, false] and harness.host.text_entry_active, "an empty roster opens with a blank entry, Start disabled, and the keyboard")
	harness.key(KEY_ENTER)
	harness.step(2)
	runner.assert_true(harness.screen() == screen and not screen.leaving, "Enter does nothing without a name")
	runner.assert_true(harness.host.sound.current_key() != Rr3Assets.SIGN_IN_PROMPT_SOUND, "the first input cuts the instruction")
	harness.press_spot("cancel")
	runner.assert_true(screen.roster.is_empty() and harness.states() == [false, true, false], "Cancel discards the blank entry")
	harness.press_spot("new")
	runner.assert_true(screen.roster.has_pending() and harness.states() == [true, false, false], "New adds a blank entry")
	harness.stop()

func _test_typing(runner: Node) -> void:
	var harness = _sign_in(runner)
	var roster = harness.screen().roster
	harness.type(" 7")
	runner.assert_true(roster.typed == "", "a space or digit cannot start a name")
	harness.type("mCk 2")
	runner.assert_true(roster.selected_name() == "MCk 2" and harness.states() == [true, false, true], "only the first letter is forced to upper case " + roster.selected_name())
	harness.type("!abcdefghij")
	runner.assert_true(roster.typed == "MCk 2!abcdefghi", "the sixteenth character is ignored " + roster.typed)
	for ii in 14:
		harness.key(KEY_BACKSPACE)
	harness.key(KEY_DELETE)
	harness.key(KEY_DELETE)
	runner.assert_true(roster.typed == "" and roster.has_pending() and roster.pending_name() == "", "deleting every letter leaves the new entry blank")
	harness.stop()
	harness = _sign_in(runner, ["Zed", "amy", "Bob"])
	roster = harness.screen().roster
	runner.assert_true(roster.names == ["amy", "Bob", "Zed"] and roster.selected_name() == "amy", "names sort without regard to case and the first is highlighted " + str(roster.names))
	harness.type("bO")
	runner.assert_true(roster.selected_name() == "Bob" and not roster.has_pending() and harness.screen().roster_view.label_texts().has(["BO", Rr3Assets.SIGN_IN_TYPED_INK]), "a prefix highlights the saved name")
	harness.type("x")
	runner.assert_true(roster.has_pending() and roster.names == ["amy", "Bob", "BOx", "Zed"], "an unmatched name is inserted in order " + str(roster.names))
	harness.key(KEY_BACKSPACE)
	runner.assert_true(not roster.has_pending() and roster.selected_name() == "Bob", "deleting back to a prefix highlights it again")
	harness.key(KEY_ENTER)
	harness.step(LEAVE_TICKS + DISSOLVE_TICKS)
	runner.assert_true(harness.module.session.active_profile == "Bob" and harness.base_script() == MAIN_MENU_SCREEN, "Enter signs in as the highlighted name")
	harness.stop()

func _test_selection_and_scrolling(runner: Node) -> void:
	var profile_names: Array = range(12).map(ShellTestSupport.numbered_name)
	var harness = _sign_in(runner, profile_names)
	var roster = harness.screen().roster
	harness.key(KEY_DOWN)
	harness.key(KEY_DOWN)
	harness.key(KEY_UP)
	runner.assert_true(roster.selected == 1, "Up and Down move one name")
	var held = EngineTestSupport.key_press(KEY_DOWN)
	held.echo = true
	for ii in 9:
		harness.module.flow.handle_input(held)
	runner.assert_true(roster.selected == 10 and roster.top == 3, "a held arrow repeats and scrolls " + str([roster.selected, roster.top]))
	harness.click(harness.row_point(2))
	harness.release(harness.row_point(2))
	runner.assert_true(roster.selected == 5 and roster.typed == "", "a click on a row highlights that name " + str(roster.selected))
	var bar = harness.screen().scroll_bar
	var arrow = Vector2(bar.rect.position.x + bar.rect.size.x / 2, bar.rect.position.y + 3)
	harness.click(arrow)
	harness.release(arrow)
	runner.assert_true(roster.top == 2 and roster.selected == 5 and bar.value == 2, "the scroll arrow moves the list and not the highlight " + str([roster.top, bar.value]))
	harness.type("Zo")
	harness.click(harness.row_point(0))
	runner.assert_true(roster.has_pending() and roster.pending_name() == "Zo", "rows and arrows are refused while a new name is typed")
	harness.key(KEY_UP)
	runner.assert_true(roster.selected_name() == "Zo", "Up is refused while a new name is typed")
	harness.stop()

func _test_new_and_duplicate(runner: Node) -> void:
	var harness = _sign_in(runner, ["Mick"])
	var roster = harness.screen().roster
	runner.assert_true(harness.states() == [false, true, true], "a saved name enables New and Start")
	harness.press_spot("new")
	harness.type("mick")
	runner.assert_true(roster.pending_name() == "Mick" and roster.names == ["Mick", "Mick"] and roster.selected == 0, "after New the entry never completes to a saved name")
	harness.press_spot("start")
	runner.assert_true(harness.message() == harness.module.ui_text(Rr3Assets.UI_SIGN_IN_DUPLICATE) and harness.message() != "", "Start on a duplicate shows the message")
	harness.type("zz")
	runner.assert_true(roster.pending_name() == "Mick", "typing is ignored behind a message")
	harness.answer(Rr3QuestionDialog.OK)
	runner.assert_true(harness.dialog() == null and harness.screen() != null and harness.module.session.profile_count() == 1, "OK returns to typing")
	harness.press_spot("cancel")
	runner.assert_true(roster.names == ["Mick"] and harness.states() == [false, true, true], "Cancel drops the typed entry")
	harness.type("Mick ")
	harness.key(KEY_ENTER)
	runner.assert_true(harness.message() == harness.module.ui_text(Rr3Assets.UI_SIGN_IN_DUPLICATE), "trailing spaces do not make a new name")
	harness.stop()

func _test_cap(runner: Node) -> void:
	var profile_names: Array = range(TlcProfileStore.MAX_PROFILES).map(ShellTestSupport.numbered_name)
	var harness = _sign_in(runner, profile_names)
	var roster = harness.screen().roster
	harness.type("Z")
	var full = harness.module.ui_text(Rr3Assets.UI_SIGN_IN_FULL)
	runner.assert_true(full != "" and harness.message() == full and roster.count() == TlcProfileStore.MAX_PROFILES and roster.typed == "", "typing an unknown name on a full list shows the message and drops the letter")
	harness.answer(Rr3QuestionDialog.OK)
	harness.press_spot("new")
	runner.assert_true(harness.message() == full and roster.count() == TlcProfileStore.MAX_PROFILES, "New on a full list shows the message")
	harness.stop()

func _test_removal(runner: Node) -> void:
	var harness = _sign_in(runner, ["Amy", "Bob", "Cal"])
	var roster = harness.screen().roster
	harness.key(KEY_DOWN)
	for button_name in [Rr3QuestionDialog.NO, Rr3QuestionDialog.CANCEL]:
		harness.key(KEY_R, 0, true)
		harness.step()
		runner.assert_true(harness.message().begins_with(harness.module.ui_text(Rr3Assets.UI_SIGN_IN_REMOVE + Rr3Assets.UI_TITLE_SUFFIX)), "Ctrl-R asks before removing")
		harness.answer(button_name)
		runner.assert_true(harness.dialog() == null and roster.count() == 3 and roster.typed == "", button_name + " keeps the name")
	harness.key(KEY_R, 0, true)
	harness.step()
	harness.answer(Rr3QuestionDialog.YES)
	runner.assert_true(roster.names == ["Amy", "Cal"] and roster.selected_name() == "Cal" and Rr3Session.load_from(SAVE_DIRECTORY).profile_names() == ["Amy", "Cal"], "Yes removes the name, saves, and keeps the index")
	harness.click(harness.row_point(0))
	harness.step(3)
	harness.release(harness.row_point(0))
	harness.step(SETTLE_TICKS)
	runner.assert_true(harness.dialog() == null, "a short tap does not ask")
	harness.click(harness.row_point(0))
	harness.step(SETTLE_TICKS)
	runner.assert_true(harness.dialog() != null, "a long press asks")
	harness.answer(Rr3QuestionDialog.YES)
	runner.assert_true(roster.names == ["Cal"], "the long press removes the pressed name")
	harness.type("Q")
	harness.key(KEY_R, 0, true)
	harness.step()
	runner.assert_true(harness.dialog() == null, "a new entry cannot be removed")
	harness.stop()

func _test_sound_control(runner: Node) -> void:
	var harness = _sign_in(runner, ["Amy"])
	var screen = harness.screen()
	harness.press_spot("sound")
	runner.assert_true(not harness.module.session.sound_enabled() and (harness.host.music_player.player.volume_linear == 0.0) and not screen.view.sound_on, "the sound control turns sound and music off")
	harness.type("Z")
	runner.assert_true(screen.roster.typed == "", "input is ignored right after the sound control")
	harness.step(SETTLE_TICKS)
	harness.press_spot("sound")
	runner.assert_true(harness.module.session.sound_enabled() and not (harness.host.music_player.player.volume_linear == 0.0) and screen.view.sound_on and harness.dialog() == null, "a second press turns them on without a question")
	harness.module.session.set_sound_enabled(false)
	harness.module.apply_sound_settings()
	harness.module.show_sign_in()
	harness.step(SETTLE_TICKS)
	runner.assert_true(harness.host.sound.current_key() == Rr3Assets.SIGN_IN_PROMPT_SOUND and harness.host.sound.player.volume_linear == 0.0, "sound off runs the instruction in silence")
	harness.module.session.set_voice_enabled(false)
	harness.module.show_sign_in()
	harness.step(SETTLE_TICKS)
	runner.assert_true(harness.host.sound.current_key() != Rr3Assets.SIGN_IN_PROMPT_SOUND and harness.host.use_music_player().is_looping(), "voice off drops the instruction and the song loops")
	harness.stop()

func _test_exits(runner: Node) -> void:
	for route in ["control", "escape", "back"]:
		var harness = _sign_in(runner, ["Amy"])
		var screen = harness.screen()
		var title = harness.module.ui_text(Rr3Assets.UI_SAVE_AND_EXIT + Rr3Assets.UI_TITLE_SUFFIX)
		for button_name in [Rr3QuestionDialog.NO, Rr3QuestionDialog.CANCEL, Rr3QuestionDialog.YES]:
			match route:
				"control":
					harness.press_spot("exit")
				"escape":
					harness.key(KEY_ESCAPE)
					harness.step()
				"back":
					harness.module.handle_back()
					harness.step()
			runner.assert_true(title != "" and harness.message().begins_with(title) and screen.view.exit_pressed, route + " asks to save and exit")
			harness.answer(button_name)
			if button_name != Rr3QuestionDialog.YES:
				runner.assert_true(harness.exit_count == 0 and harness.screen() == screen and not screen.view.exit_pressed, button_name + " stays")
		runner.assert_true(harness.exit_count == 1, "Yes exits from " + route)
		harness.stop()

func _test_start(runner: Node) -> void:
	var harness = _sign_in(runner)
	harness.type("Nia")
	harness.press_spot("start")
	runner.assert_true(harness.screen().leaving and not harness.host.text_entry_active, "Start signs in and closes the keyboard")
	harness.key(KEY_ESCAPE)
	harness.step(2)
	runner.assert_true(harness.dialog() == null and harness.screen() != null, "input is ignored while leaving")
	harness.step(LEAVE_TICKS + DISSOLVE_TICKS)
	var stored = Rr3Session.load_from(SAVE_DIRECTORY)
	var untouched = Rr3Session.ACTIVITIES.all(func(activity): return stored.level("Nia", activity) == 0 and stored.round_count("Nia", activity) == 0 and not stored.is_finished("Nia", activity) and stored.story("Nia", activity).is_empty())
	runner.assert_true(harness.base_script() == MAIN_MENU_SCREEN and stored.active_profile == "Nia" and untouched and stored.level_instruction_mask("Nia") == 0, "a new profile is saved with no progress before the main menu")
	runner.assert_true(harness.host.use_music_player().current_key() == Rr3Assets.MAIN_MENU_MUSIC, "the main menu plays the song after Sign-In")
	harness.stop()
