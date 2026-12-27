extends RefCounted

const Rr1TestSupport = preload("res://testing/suites/rr1_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const TYPED_TEXT = "aLEX smith"
const EXPECTED_NAME = "Alex Smith"
const IDLE_TICK_LIMIT = 400
const KEY_CLICK_OFFSET = Vector2(20, 20)
const BUTTON_CLICK_OFFSET = Vector2(50, 40)

enum SignInButton { DELETE_LETTER, DELETE_NAME, PLAY, EXIT }

func run(runner: Node) -> void:
	if Rr1TestSupport.EngineTestSupport.retail_pack() == null:
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_greeting_and_physical_typing(runner)
	_test_on_screen_typing(runner)
	_test_delete_confirmation(runner)
	_test_roster_full(runner)
	_test_rows_and_play(runner)
	_test_exit_dialog(runner)
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "Sign-In logs no errors " + str(errors))

func _sign_in(runner: Node, save_name: String, profile_names: Array = []):
	var harness = Rr1TestSupport.start(runner, save_name, profile_names)
	harness.goto_sign_in()
	return harness

func _wait_idle(harness) -> bool:
	return harness.step_until(func(): return harness.base().is_idle(), IDLE_TICK_LIMIT) >= 0

func _key_center(character: String) -> Vector2:
	var key_index = Rr1Assets.SIGN_IN_SPACE_KEY_INDEX if character == " " else character.to_upper().unicode_at(0) - "A".unicode_at(0)
	return Vector2(Rr1Assets.sign_in_key_position(key_index)) + KEY_CLICK_OFFSET

func _button_center(button: SignInButton) -> Vector2:
	return Vector2(Rr1Assets.sign_in_button_position(button)) + BUTTON_CLICK_OFFSET

func _keycode(character: String) -> Key:
	if character == " ":
		return KEY_SPACE
	return (KEY_A + character.to_upper().unicode_at(0) - "A".unicode_at(0)) as Key

func _play_track(harness) -> int:
	return harness.base().buttons[SignInButton.PLAY].track_index

func _sounds_match_letters(sounds: Array, text: String) -> bool:
	if sounds.size() != text.length():
		return false
	for ii in text.length():
		var character = text[ii]
		var expected: Array = [Rr1Assets.SIGN_IN_SPACE_KEY_SOUND]
		if character != " ":
			expected = range(Rr1Assets.LETTER_SOUND_VARIANTS).map(func(variant): return Rr1Assets.letter_sound(character, variant))
		if not expected.has(sounds[ii]):
			return false
	return true

func _test_greeting_and_physical_typing(runner: Node) -> void:
	var harness = Rr1TestSupport.start(runner, "physical")
	harness.finishes_sounds = false
	harness.goto_sign_in()
	var sign_in = harness.base()
	runner.assert_true(harness.module.stage.palette_key == Rr1Assets.SIGN_IN_PALETTE and sign_in.keys.size() == Rr1Assets.SIGN_IN_KEY_COUNT and sign_in.keys[0].base_position == Rr1Assets.SIGN_IN_KEY_ORIGIN and sign_in.buttons[SignInButton.EXIT].base_position == Rr1Assets.sign_in_button_position(SignInButton.EXIT), "Sign-In shows palette 800, 27 keys from (16,126), and the four buttons")
	runner.assert_true(sign_in.key_letters[0].text == "A" and sign_in.key_letters[Rr1Assets.SIGN_IN_SPACE_KEY_INDEX] == null and sign_in.key_letters[0].ink == Rr1Assets.SIGN_IN_KEY_LETTER_INK, "letter keys carry their capital letter and the space key has none")
	runner.assert_true(_play_track(harness) == Rr1Assets.SignInPlayButtonTrack.INACTIVE and sign_in.roster.is_empty(), "with no names Play is on its inactive track")
	runner.assert_true(harness.host.sound.current_key() == Rr1Assets.SIGN_IN_TYPE_NAME_PROMPT, "the type-your-name prompt plays on entry")
	harness.host.sound.notify_playback_finished()
	harness.step()
	runner.assert_true(harness.host.sound.current_key() == Rr1Assets.SIGN_IN_FOLLOW_UP, "the follow-up line plays after the prompt")
	harness.finishes_sounds = true
	harness.press(KEY_ENTER)
	harness.step(2)
	runner.assert_true(harness.base_script() == Rr1TestSupport.SIGN_IN_SCREEN and harness.sounds == [Rr1Assets.SIGN_IN_TYPE_NAME_PROMPT], "input stops the greeting and Play with no names replays the prompt " + str(harness.sounds))
	harness.sounds.clear()
	for character in TYPED_TEXT:
		harness.press(_keycode(character))
	harness.step()
	runner.assert_true(_play_track(harness) == Rr1Assets.SignInPlayButtonTrack.ACTIVE, "Play switches to its active track once a letter is typed")
	_wait_idle(harness)
	runner.assert_true(sign_in.roster.typed == EXPECTED_NAME and sign_in.roster.pending_name() == EXPECTED_NAME, "typing \"aLEX smith\" on the keyboard gives \"Alex Smith\" (" + sign_in.roster.typed + ")")
	runner.assert_true(_sounds_match_letters(harness.sounds, TYPED_TEXT), "each letter plays one of its letter sounds and space plays the space sound " + str(harness.sounds))
	runner.assert_true(sign_in.roster_view.label_texts() == [[EXPECTED_NAME, Rr1Assets.SIGN_IN_TYPED_INK]], "the typed name is drawn in the highlighted row")
	harness.press(KEY_ENTER)
	harness.step_until(func(): return harness.base_script() == Rr1TestSupport.STATION_HUB_SCREEN, IDLE_TICK_LIMIT)
	var saved = Rr1Session.load_from(harness.host.save_directory)
	runner.assert_true(harness.base_script() == Rr1TestSupport.STATION_HUB_SCREEN and saved.profile_names() == [EXPECTED_NAME] and saved.active_profile == EXPECTED_NAME, "Play creates and saves the new profile and goes on to the hub")
	harness.stop()

func _test_on_screen_typing(runner: Node) -> void:
	var harness = _sign_in(runner, "on_screen")
	harness.click(_key_center(" "))
	_wait_idle(harness)
	runner.assert_true(harness.base().roster.typed == "", "the space key does nothing before the first letter")
	for character in TYPED_TEXT:
		harness.click(_key_center(character))
	_wait_idle(harness)
	runner.assert_true(harness.base().roster.typed == EXPECTED_NAME, "typing \"aLEX smith\" on the on-screen keys gives \"Alex Smith\" (" + harness.base().roster.typed + ")")
	harness.click(_button_center(SignInButton.DELETE_LETTER))
	_wait_idle(harness)
	harness.press(KEY_BACKSPACE)
	_wait_idle(harness)
	runner.assert_true(harness.base().roster.typed == "Alex Smi", "the Delete Letter button and Backspace each remove one letter")
	harness.stop()

func _open_delete_dialog(harness) -> bool:
	harness.click(_button_center(SignInButton.DELETE_NAME))
	return harness.step_until(func(): return harness.top_script() == Rr1TestSupport.MESSAGE_DIALOG, IDLE_TICK_LIMIT) >= 0

func _test_delete_confirmation(runner: Node) -> void:
	var harness = _sign_in(runner, "delete", ["Amy", "Bob"])
	var sign_in = harness.base()
	var opened = _open_delete_dialog(harness)
	var dialog = harness.top()
	runner.assert_true(opened and dialog.message_key == Rr1Assets.DIALOG_DELETE_NAME and dialog.has_cancel and dialog.box.base_position == Rr1Assets.DIALOG_BOX_POSITION and dialog.message.base_position == Rr1Assets.DIALOG_MESSAGE_POSITION, "Delete Name asks for confirmation in a Cancel/OK dialog")
	harness.click(Vector2(Rr1Assets.DIALOG_CANCEL_HOTSPOT.get_center()))
	harness.step(2)
	runner.assert_true(harness.top_script() == Rr1TestSupport.SIGN_IN_SCREEN and sign_in.roster.names == ["Amy", "Bob"], "Cancel closes the dialog and keeps the name")
	for expected in [["Bob"], []]:
		_open_delete_dialog(harness)
		harness.click(Vector2(Rr1Assets.DIALOG_OK_HOTSPOT.get_center()))
		_wait_idle(harness)
		runner.assert_true(sign_in.roster.names == expected and Rr1Session.load_from(harness.host.save_directory).profile_names() == expected, "OK deletes the highlighted name and saves " + str(expected))
	runner.assert_true(_play_track(harness) == Rr1Assets.SignInPlayButtonTrack.INACTIVE, "deleting down to zero names returns Play to its inactive track")
	harness.stop()

func _test_roster_full(runner: Node) -> void:
	var names: Array = []
	for ii in Rr1Session.MAX_PROFILES:
		names.append(Rr1TestSupport.numbered_name(ii))
	var harness = _sign_in(runner, "full", names)
	harness.press(KEY_Z)
	harness.step_until(func(): return harness.top_script() == Rr1TestSupport.MESSAGE_DIALOG, IDLE_TICK_LIMIT)
	var dialog = harness.top()
	runner.assert_true(harness.top_script() == Rr1TestSupport.MESSAGE_DIALOG and dialog.message_key == Rr1Assets.DIALOG_ROSTER_FULL and not dialog.has_cancel, "a 100th name shows the roster-full OK dialog")
	harness.click(Vector2(Rr1Assets.DIALOG_OK_HOTSPOT.get_center()))
	harness.step(2)
	runner.assert_true(harness.top_script() == Rr1TestSupport.SIGN_IN_SCREEN and harness.base().roster.count() == Rr1Session.MAX_PROFILES and harness.base().roster.typed == "", "OK closes it and the roster stays at 99 names")
	harness.stop()

func _row_center(row: int) -> Vector2:
	return Vector2(Rr1Assets.SIGN_IN_ROSTER_HOTSPOT.position + Vector2i(100, row * Rr1Assets.SIGN_IN_ROSTER_HOTSPOT_STRIDE + 10))

func _test_rows_and_play(runner: Node) -> void:
	var harness = _sign_in(runner, "rows", ["Amy", "Bob", "Cat", "Dan"])
	var session: Rr1Session = harness.module.session
	session.set_active_profile("Cat")
	session.sound_enabled = false
	session.set_active_profile("Amy")
	session.hub_greeted = true
	var sign_in = harness.base()
	runner.assert_true(sign_in.roster_view.label_texts() == [["Amy", Rr1Assets.SIGN_IN_COMPLETION_INK], ["Bob", Rr1Assets.SIGN_IN_ROSTER_INK], ["Cat", Rr1Assets.SIGN_IN_ROSTER_INK]], "three rows show with the first name highlighted")
	harness.click(_row_center(2))
	_wait_idle(harness)
	runner.assert_true(sign_in.roster.selected_name() == "Cat", "clicking the third row selects its name")
	harness.press(KEY_DOWN)
	_wait_idle(harness)
	runner.assert_true(sign_in.roster.selected_name() == "Dan" and sign_in.roster.visible_names() == ["Bob", "Cat", "Dan"], "Down scrolls to the next name")
	harness.click(Vector2(Rr1Assets.SIGN_IN_SCROLL_UP_HOTSPOT.get_center()))
	_wait_idle(harness)
	harness.click(_row_center(0))
	_wait_idle(harness)
	runner.assert_true(sign_in.roster.selected_name() == "Bob", "the scroll arrow and row clicks select names")
	harness.press(KEY_C)
	_wait_idle(harness)
	runner.assert_true(sign_in.roster.selected_name() == "Cat" and sign_in.roster_view.label_texts().has(["C", Rr1Assets.SIGN_IN_TYPED_INK]) and sign_in.roster_view.label_texts().has(["at", Rr1Assets.SIGN_IN_COMPLETION_INK]), "typing highlights the closest match with the typed part and the rest in separate inks")
	harness.click(_button_center(SignInButton.PLAY))
	harness.step_until(func(): return harness.base_script() == Rr1TestSupport.STATION_HUB_SCREEN, IDLE_TICK_LIMIT)
	harness.step(2)
	harness.settle_hub()
	runner.assert_true(harness.sounds.has(Rr1Assets.HUB_FIRST_VISIT_GREETING) and harness.host.sound.is_category_muted(TlcSoundChannel.Category.EFFECT) and not harness.host.sound.is_category_muted(TlcSoundChannel.Category.SPEECH), "Play applies the child's own sound toggles and greets them even after another child was greeted")
	runner.assert_true(harness.module.session.active_profile == "Cat" and harness.module.session.profile_count() == 4, "Play signs in the highlighted profile without adding one")
	harness.stop()

func _test_exit_dialog(runner: Node) -> void:
	var harness = _sign_in(runner, "exit", ["Amy"])
	for answer in ["no", "yes"]:
		if answer == "no":
			harness.press(KEY_ESCAPE)
		else:
			harness.click(_button_center(SignInButton.EXIT))
		harness.finishes_sounds = false
		harness.step_until(func(): return harness.top_script() == Rr1TestSupport.QUIT_DIALOG, IDLE_TICK_LIMIT)
		runner.assert_true(harness.top_script() == Rr1TestSupport.QUIT_DIALOG and harness.host.sound.current_key() == Rr1Assets.QUIT_QUESTION, "the Exit button and Escape open the quit dialog, which asks its question")
		harness.finishes_sounds = true
		var hotspot = Rr1Assets.QUIT_NO_HOTSPOT if answer == "no" else Rr1Assets.QUIT_YES_HOTSPOT
		harness.click(Vector2(hotspot.get_center()))
		harness.step(3)
	runner.assert_true(harness.sounds.has(Rr1Assets.QUIT_GOODBYE) and harness.exit_count == 1, "NO closes the dialog; YES says goodbye and asks the portal to leave the game")
	harness.stop()
