extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const PACK_PATH = "res://retail/rr2.tlczip"
const SAVE_DIRECTORY = "user://test_rr2_sign_in/"
const SIGN_IN_SCREEN = "res://game/rr2/screen/sign_in_screen.gd"
const MESSAGE_DIALOG = "res://game/rr2/overlay/rr2_message_dialog.gd"
const QUIT_DIALOG = "res://game/rr2/overlay/rr2_quit_dialog.gd"
const MAIN_MENU_SCREEN = "res://game/rr2/screen/rr2_main_menu_screen.gd"
const TYPED_TEXT = "jO aNN"
const EXPECTED_NAME = "Jo Ann"
const IDLE_TICK_LIMIT = 400
const KEY_PRESS_TICKS = 14
const BUTTON_PRESS_TICKS = 8
const KEY_CLICK_OFFSET = Vector2(20, 20)
const BUTTON_CLICK_OFFSET = Vector2(50, 40)
const DIALOG_OK_POINT = Vector2(350, 230)
const DIALOG_CANCEL_POINT = Vector2(270, 230)
const QUIT_YES_POINT = Vector2(150, 190)
const QUIT_NO_POINT = Vector2(320, 190)

enum SignInButton { DELETE_LETTER, DELETE_NAME, PLAY, EXIT }

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: Rr2Module

	func _module() -> TlcShellModule:
		return module

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_layout_and_greeting(runner)
	_test_empty_roster(runner)
	_test_typing(runner)
	_test_name_limits_and_waits(runner)
	_test_roster_selection(runner)
	_test_delete_flow(runner)
	_test_roster_full(runner)
	_test_play(runner)
	_test_quit_dialog(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "RR2 Sign-In logs no errors " + str(errors))

func _sign_in(runner: Node, profile_names: Array = []) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var session = Rr2Session.load_from(SAVE_DIRECTORY)
	for profile_name in profile_names:
		session.create_profile(profile_name)
	session.save()
	var harness = Harness.new()
	harness.attach(runner, "rr2", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = Rr2Module.new()
	harness.start_module()
	harness.module.show_sign_in()
	harness.finishes_sounds = false
	harness.step(2)
	return harness

func _screen(harness: Harness):
	return harness.module.flow.base_screen()

func _wait_idle(harness: Harness) -> bool:
	harness.finishes_sounds = true
	return harness.step_until(func(): return harness.base_script() != SIGN_IN_SCREEN or _screen(harness).is_idle(), IDLE_TICK_LIMIT) >= 0

func _press_and_wait(harness: Harness, keycode: Key) -> void:
	harness.press(keycode)
	_wait_idle(harness)

func _click_and_wait(harness: Harness, point: Vector2) -> void:
	harness.click(point)
	_wait_idle(harness)

func _key_center(character: String) -> Vector2:
	var key_index = Rr2Assets.SIGN_IN_SPACE_KEY_INDEX if character == " " else character.to_upper().unicode_at(0) - "A".unicode_at(0)
	return Vector2(Rr2Assets.sign_in_key_position(key_index)) + KEY_CLICK_OFFSET

func _button_center(button: SignInButton) -> Vector2:
	return Vector2(Rr2Assets.sign_in_button_position(button)) + BUTTON_CLICK_OFFSET

func _row_center(row: int) -> Vector2:
	return Vector2(Rr2Assets.SIGN_IN_ROW_RECT.get_center() + Vector2i(0, row * Rr2Assets.SIGN_IN_ROW_HOTSPOT_PITCH))

func _keycode(character: String) -> Key:
	if character == " ":
		return KEY_SPACE
	return (KEY_A + character.to_upper().unicode_at(0) - "A".unicode_at(0)) as Key

func _type(harness: Harness, text: String) -> void:
	for ii in text.length():
		_press_and_wait(harness, _keycode(text[ii]))

func _tracks(harness: Harness) -> Array:
	return _screen(harness).buttons.map(func(button): return button.track_index)

func _cels(actor: TlcActor) -> Array:
	return actor.drawn_cels.map(func(drawn): return drawn.cel)

func _highlight(harness: Harness) -> Array:
	var roster = _screen(harness).roster
	return [roster.selected_name(), roster.top, roster.highlighted_row(), roster.typed]

func _sounds_match_letters(sounds: Array, text: String) -> bool:
	if sounds.size() != text.length():
		return false
	for ii in text.length():
		var character = text[ii]
		var expected: Array = [Rr2Assets.SIGN_IN_SPACE_KEY_SOUND]
		if character != " ":
			expected = range(Rr2Assets.LETTER_SOUND_VARIANTS).map(func(variant): return Rr2Assets.letter_sound(character, variant))
		if not expected.has(sounds[ii]):
			return false
	return true

func _test_layout_and_greeting(runner: Node) -> void:
	var harness = _sign_in(runner, ["Alex"])
	var screen = _screen(harness)
	var stage = harness.module.stage
	runner.assert_true(harness.base_script() == SIGN_IN_SCREEN and stage.palette_key == Rr2Assets.SIGN_IN_PALETTE and stage.background_key == Rr2Assets.SIGN_IN_BACKGROUND and stage.actor_step_milliseconds == Rr2Assets.SIGN_IN_STEP_TICKS * TlcSequence.MILLISECONDS_PER_TICK, "Sign-In shows its scene with a 2 tick actor step")
	var keys_placed = range(27).all(func(index): return screen.keys[index].base_position == Vector2i(16 + (index % 9) * 54, 126 + (index / 9) * 53) and screen.keys[index].layer == 10)
	var buttons_placed = range(4).all(func(index): return screen.buttons[index].base_position == Vector2i(16 + index * 122, 290) and screen.buttons[index].layer == 10)
	runner.assert_true(screen.keys.size() == 27 and screen.buttons.size() == 4 and keys_placed and buttons_placed and screen.key_letters.labels.size() == 26, "27 keys and 4 buttons sit on layer 10 with 26 letters")
	runner.assert_true(_tracks(harness) == [0, 0, 0, 0] and screen.buttons.all(func(button): return _cels(button) == [0]), "buttons with a roster hold cel 0 " + str(screen.buttons.map(_cels)))
	var first = harness.host.sound.current_key()
	harness.host.sound.notify_playback_finished()
	harness.step(2)
	runner.assert_true(first == Rr2Assets.SIGN_IN_ENTRY_SPEECH and harness.host.sound.current_key() == Rr2Assets.SIGN_IN_FOLLOW_UP_SPEECH, "the entry speech is followed by the follow-up speech")
	harness.press(KEY_BACKSPACE)
	runner.assert_true(not harness.host.sound.is_playing(), "the first input stops the speech")
	harness.stop()
	var early = _sign_in(runner, ["Alex"])
	early.press(KEY_BACKSPACE)
	early.step(5)
	runner.assert_true(not early.host.sound.is_playing(), "input during the entry speech cancels the follow-up")
	early.stop()

func _test_empty_roster(runner: Node) -> void:
	var harness = _sign_in(runner)
	var screen = _screen(harness)
	harness.step(2)
	runner.assert_true(_tracks(harness) == [1, 1, 1, 0] and _cels(screen.buttons[SignInButton.PLAY]) == [2], "an empty roster greys delete letter, delete name, and play " + str(_tracks(harness)))
	harness.host.sound.notify_playback_finished()
	harness.step(2)
	harness.host.sound.stop()
	harness.click(_button_center(SignInButton.PLAY))
	var from_button = harness.host.sound.current_key()
	harness.host.sound.stop()
	harness.press(KEY_ENTER)
	harness.step(2)
	var from_enter = harness.host.sound.current_key()
	harness.click(_button_center(SignInButton.DELETE_NAME))
	harness.click(_button_center(SignInButton.DELETE_LETTER))
	harness.step(BUTTON_PRESS_TICKS * 2)
	runner.assert_true(from_button == Rr2Assets.SIGN_IN_ENTRY_SPEECH and from_enter == Rr2Assets.SIGN_IN_ENTRY_SPEECH and harness.base_script() == SIGN_IN_SCREEN and harness.module.flow.overlays().is_empty(), "play and Enter replay the entry speech and greyed buttons do nothing")
	_type(harness, "a")
	runner.assert_true(_tracks(harness) == [0, 0, 0, 0] and not screen.greyed, "the first typed letter restores the buttons")
	_press_and_wait(harness, KEY_BACKSPACE)
	runner.assert_true(_tracks(harness) == [1, 1, 1, 0] and screen.roster.is_empty(), "removing the only new name greys the buttons again")
	harness.stop()

func _test_typing(runner: Node) -> void:
	for physical in [true, false]:
		var harness = _sign_in(runner)
		_wait_idle(harness)
		harness.sounds.clear()
		for ii in TYPED_TEXT.length():
			if physical:
				_press_and_wait(harness, _keycode(TYPED_TEXT[ii]))
			else:
				_click_and_wait(harness, _key_center(TYPED_TEXT[ii]))
		var path = "keyboard" if physical else "on-screen"
		runner.assert_true(_screen(harness).roster.pending_name() == EXPECTED_NAME, path + " input normalizes the name to " + str(_screen(harness).roster.pending_name()))
		var letter_sounds = harness.sounds.filter(func(key): return key != Rr2Assets.SIGN_IN_ENTRY_SPEECH)
		runner.assert_true(_sounds_match_letters(letter_sounds, TYPED_TEXT), path + " input plays a sound for each letter and space " + str(letter_sounds))
		_press_and_wait(harness, KEY_ENTER)
		harness.step(2)
		runner.assert_true(harness.module.session.active_profile == EXPECTED_NAME and harness.base_script() == MAIN_MENU_SCREEN, path + " input signs in " + EXPECTED_NAME)
		harness.stop()

func _test_name_limits_and_waits(runner: Node) -> void:
	var harness = _sign_in(runner)
	var screen = _screen(harness)
	var space_key: TlcActor = screen.keys[Rr2Assets.SIGN_IN_SPACE_KEY_INDEX]
	harness.step(2)
	harness.press(KEY_SPACE)
	var animated = space_key.state == TlcActor.ActorState.PLAYING
	harness.step(2)
	runner.assert_true(animated and screen.roster.typed == "" and not harness.host.sound.is_playing(), "a rejected keyboard space animates the key without a sound")
	_wait_idle(harness)
	harness.step(KEY_PRESS_TICKS)
	harness.finishes_sounds = false
	harness.press(KEY_A)
	harness.press(KEY_B)
	harness.step(KEY_PRESS_TICKS * 2)
	var waiting_for_sound = screen.roster.typed
	harness.host.sound.notify_playback_finished()
	harness.step(2)
	runner.assert_true(waiting_for_sound == "A" and screen.roster.typed == "Ab", "the next input waits for the letter sound")
	harness.host.sound.notify_playback_finished()
	_wait_idle(harness)
	harness.finishes_sounds = true
	harness.press(KEY_C)
	harness.press(KEY_D)
	harness.step(KEY_PRESS_TICKS - 4)
	var waiting_for_key = screen.roster.typed
	_wait_idle(harness)
	runner.assert_true(waiting_for_key == "Abc" and screen.roster.typed == "Abcd", "the next input waits for the key animation")
	_type(harness, "efghijklmnop")
	harness.sounds.clear()
	_type(harness, "q")
	runner.assert_true(screen.roster.typed == "Abcdefghijklmnop" and harness.sounds.is_empty(), "the 17th character is dropped silently")
	_press_and_wait(harness, KEY_F1)
	_press_and_wait(harness, KEY_7)
	runner.assert_true(screen.roster.typed.length() == 16 and harness.module.flow.overlays().is_empty() and harness.exit_count == 0, "F1 and digits do nothing")
	_click_and_wait(harness, _button_center(SignInButton.DELETE_LETTER))
	runner.assert_true(screen.roster.typed == "Abcdefghijklmno", "the delete letter button removes one character")
	harness.stop()

func _test_roster_selection(runner: Node) -> void:
	var harness = _sign_in(runner, ["Eve", "Amy", "Bob", "Cal", "Dee"])
	var screen = _screen(harness)
	runner.assert_true(_highlight(harness) == ["Amy", 0, 0, ""], "the first sorted name is highlighted")
	_type(harness, "d")
	runner.assert_true(_highlight(harness) == ["Dee", 3, 0, "D"], "a prefix match scrolls to the top row " + str(_highlight(harness)))
	_press_and_wait(harness, KEY_UP)
	runner.assert_true(_highlight(harness) == ["Cal", 2, 0, ""], "Up moves one name and clears the text")
	_press_and_wait(harness, KEY_DOWN)
	_click_and_wait(harness, Vector2(Rr2Assets.SIGN_IN_SCROLL_DOWN_RECT.get_center()))
	runner.assert_true(_highlight(harness) == ["Eve", 2, 2, ""], "Down and the arrow move without wrapping " + str(_highlight(harness)))
	_click_and_wait(harness, Vector2(Rr2Assets.SIGN_IN_SCROLL_UP_RECT.get_center()))
	_click_and_wait(harness, _row_center(0))
	runner.assert_true(_highlight(harness) == ["Cal", 2, 0, ""], "a row click highlights that name")
	_type(harness, "bz")
	var inserted = _highlight(harness)
	_press_and_wait(harness, KEY_UP)
	_click_and_wait(harness, _row_center(0))
	runner.assert_true(inserted[0] == "Bz" and screen.roster.count() == 6 and _highlight(harness) == inserted, "a new name is inserted in order and locks selection " + str(inserted))
	_press_and_wait(harness, KEY_BACKSPACE)
	runner.assert_true(screen.roster.count() == 5 and screen.roster.selected_name() == "Bob" and screen.roster.typed == "B", "backspace removes the new entry and highlights the match")
	harness.stop()

func _test_delete_flow(runner: Node) -> void:
	var harness = _sign_in(runner, ["Amy", "Bob"])
	var screen = _screen(harness)
	_wait_idle(harness)
	_click_and_wait(harness, _button_center(SignInButton.DELETE_NAME))
	harness.step(2)
	var dialog = harness.module.flow.top_screen()
	runner.assert_true(harness.top_script() == MESSAGE_DIALOG and dialog.box.sheet.key == Rr2Assets.DIALOG_CANCEL_AND_OK_BUTTONS and dialog.message.sheet.key == Rr2Assets.DIALOG_DELETE_NAME_MESSAGE and dialog.box.base_position == Vector2i(100, 110) and dialog.message.base_position == Vector2i(120, 130), "delete name opens its confirmation")
	harness.press(KEY_ESCAPE)
	harness.press(KEY_A)
	harness.step(2)
	runner.assert_true(harness.top_script() == MESSAGE_DIALOG, "Escape and letters do nothing in the delete dialog")
	harness.finishes_sounds = false
	harness.click(DIALOG_CANCEL_POINT)
	harness.press(KEY_ENTER)
	harness.step(3)
	var speaking = harness.top_script() == MESSAGE_DIALOG and harness.host.sound.current_key() == Rr2Assets.DIALOG_CANCEL_SPEECH
	harness.host.sound.notify_playback_finished()
	harness.step(3)
	runner.assert_true(speaking and harness.module.flow.overlays().is_empty() and screen.roster.count() == 2 and screen.roster.typed == "", "Cancel speaks its line, then closes and keeps the name")
	_click_and_wait(harness, _button_center(SignInButton.DELETE_NAME))
	harness.step(2)
	harness.press(KEY_ENTER)
	harness.step(2)
	runner.assert_true(harness.module.flow.overlays().is_empty() and screen.roster.names == ["Bob"] and Rr2Session.load_from(SAVE_DIRECTORY).profile_names() == ["Bob"], "Enter confirms the delete and saves")
	_click_and_wait(harness, _button_center(SignInButton.DELETE_NAME))
	harness.step(2)
	harness.click(DIALOG_OK_POINT)
	harness.step(2)
	runner.assert_true(screen.roster.is_empty() and screen.greyed and _tracks(harness) == [1, 1, 1, 0] and Rr2Session.load_from(SAVE_DIRECTORY).profile_names().is_empty(), "OK deletes the last name and greys the buttons")
	harness.stop()

func _test_roster_full(runner: Node) -> void:
	var names = range(TlcProfileStore.MAX_PROFILES).map(ShellTestSupport.numbered_name)
	var harness = _sign_in(runner, names)
	var screen = _screen(harness)
	_wait_idle(harness)
	harness.sounds.clear()
	harness.press(KEY_Z)
	harness.step(3)
	var dialog = harness.module.flow.top_screen()
	runner.assert_true(harness.top_script() == MESSAGE_DIALOG and dialog.box.sheet.key == Rr2Assets.DIALOG_OK_BUTTON and dialog.message.sheet.key == Rr2Assets.DIALOG_ROSTER_FULL_MESSAGE and screen.roster.count() == 99 and screen.roster.typed == "" and harness.sounds.is_empty(), "the 100th name opens the roster-full dialog silently")
	harness.press(KEY_ESCAPE)
	harness.press(KEY_ENTER)
	harness.step(2)
	var still_open = harness.top_script() == MESSAGE_DIALOG
	harness.click(DIALOG_OK_POINT)
	harness.step(3)
	runner.assert_true(still_open and harness.module.flow.overlays().is_empty() and harness.base_script() == SIGN_IN_SCREEN and screen.is_idle(), "only OK closes the roster-full dialog")
	harness.stop()

func _test_play(runner: Node) -> void:
	var harness = _sign_in(runner, ["Alexander", "Bob"])
	var session = harness.module.session
	for activity in Rr2Session.ACTIVITIES:
		for level_index in Rr2Assets.ACTIVITY_LEVEL_COUNT:
			session.set_activity_flags("Alexander", activity, level_index, 3)
	session.set_speech_enabled("Alexander", false)
	_wait_idle(harness)
	_type(harness, "al")
	harness.click(_button_center(SignInButton.PLAY))
	harness.step(BUTTON_PRESS_TICKS - 4)
	var held_back = harness.base_script() == SIGN_IN_SCREEN
	harness.step(BUTTON_PRESS_TICKS)
	runner.assert_true(held_back and harness.base_script() == MAIN_MENU_SCREEN and session.active_profile == "Alexander" and session.profile_count() == 2, "play signs in the highlighted name after the button holds")
	var cleared = Rr2Session.ACTIVITIES.all(func(activity): return range(Rr2Assets.ACTIVITY_LEVEL_COUNT).all(func(level_index): return session.activity_flags("Alexander", activity, level_index) == 2))
	runner.assert_true(cleared and harness.host.sound.is_category_muted(TlcSoundChannel.Category.SPEECH) and not harness.host.sound.is_category_muted(TlcSoundChannel.Category.EFFECT) and harness.module.stage.actor_step_milliseconds == Rr2Assets.MAIN_MENU_STEP_MILLISECONDS, "sign-in clears bit 0, applies the toggles, and hands over the actor step")
	harness.stop()

func _test_quit_dialog(runner: Node) -> void:
	for use_button in [true, false]:
		var harness = _sign_in(runner, ["Bob"])
		var screen = _screen(harness)
		_wait_idle(harness)
		_type(harness, "z")
		harness.finishes_sounds = false
		if use_button:
			harness.click(_button_center(SignInButton.EXIT))
		else:
			harness.press(KEY_ESCAPE)
		var animating = harness.module.flow.overlays().is_empty()
		harness.step(KEY_PRESS_TICKS + 4)
		var path = "EXIT" if use_button else "Escape"
		var dialog = harness.module.flow.top_screen()
		runner.assert_true(animating and harness.top_script() == QUIT_DIALOG and dialog.yes_button.sheet.key == Rr2Assets.QUIT_SIGN_IN_YES_BUTTON and dialog.no_button.sheet.key == Rr2Assets.QUIT_SIGN_IN_NO_BUTTON and harness.host.sound.current_key() == Rr2Assets.QUIT_QUESTION_SPEECH, path + " opens the quit dialog after the press")
		harness.press(KEY_ESCAPE)
		harness.press(KEY_ENTER)
		harness.click(QUIT_NO_POINT)
		harness.click(QUIT_YES_POINT)
		harness.step(2)
		var declining = harness.top_script() == QUIT_DIALOG and harness.host.sound.current_key() == Rr2Assets.QUIT_DECLINED_SPEECH
		harness.host.sound.notify_playback_finished()
		harness.step(3)
		runner.assert_true(declining and harness.module.flow.overlays().is_empty() and harness.exit_count == 0 and screen.roster.pending_name() == "Z", "No speaks, closes, and keeps the typed text")
		harness.press(KEY_ESCAPE)
		harness.step(KEY_PRESS_TICKS + 4)
		harness.click(QUIT_YES_POINT)
		harness.step(2)
		var goodbye = harness.exit_count == 0 and harness.host.sound.current_key() == Rr2Assets.QUIT_GOODBYE_SPEECH
		harness.host.sound.notify_playback_finished()
		harness.step(3)
		runner.assert_true(goodbye and harness.exit_count == 1 and Rr2Session.load_from(SAVE_DIRECTORY).profile_names() == ["Bob"], "Yes says goodbye, leaves, and saves no half-typed name")
		harness.stop()
