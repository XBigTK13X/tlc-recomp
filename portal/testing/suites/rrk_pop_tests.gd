extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrk_pop/"
const PACK_PATH = "res://retail/rrk.tlczip"
const CHANGE_TICKS = 3
const PATH = 1
const PLAYER_NAME = "Amy"
const FRAME_MILLISECONDS = 125
const FRAME_LIMIT = 40
const OUTSIDE_POINT = Vector2(8, 8)
const PAD_ART_POINT = Vector2(306, 210)
const ALLOWED_SCREENS = ["campsite", "gateway", "skill_site"]
const DENIED_SCREENS = ["intro", "sign_in", "practice", "trail", "entrance", "play_and_learn", "supplies_list", "level_set", "owl_ride", "progress", "dance_hall", "closing", "quit_box", "pop"]
const BOOK_PAGES = [6, 2, 4]
const TOPIC_BUTTONS = ["page_know", "page_about_school", "page_series"]

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func top():
		return module.flow.top_screen()

	func base():
		return module.flow.base_screen()

	func release() -> void:
		module.flow.handle_input(EngineTestSupport.mouse_press(OUTSIDE_POINT, MOUSE_BUTTON_LEFT, false))

	func press_spot(spot_name: String) -> void:
		click(Vector2(top().hotspots.spot_rect(spot_name).get_center()))
		step(3)

	func ctrl_p() -> void:
		var event = InputEventKey.new()
		event.keycode = KEY_P
		event.ctrl_pressed = true
		event.pressed = true
		module.flow.handle_input(event)
		step(CHANGE_TICKS)

	func play_until(condition: Callable) -> bool:
		for ii in FRAME_LIMIT:
			if condition.call():
				return true
			top().advance_animation(FRAME_MILLISECONDS)
			step(1)
		return condition.call()

	func finish_pending_clip() -> void:
		var pop = top()
		host.sound_pool.finished.emit(pop.pending_handle, "")
		step(CHANGE_TICKS)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_rules(runner)
	_test_entry(runner)
	_test_layout(runner)
	_test_toggles(runner)
	_test_close(runner)
	_test_destinations(runner)
	_test_stop(runner)
	_test_education(runner)
	_test_stop_saves(runner)

func _open(runner: Node, base_screen: String, prepare: Callable = Callable()) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrk", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = RrkModule.new()
	harness.start_module()
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.set_active_profile(PLAYER_NAME)
	if prepare.is_valid():
		prepare.call(harness.module.session)
	harness.module.replace_screen(base_screen, PATH if RrkModule.PATH_SCREENS.has(base_screen) else 0)
	harness.step(CHANGE_TICKS)
	return harness

func _open_pop(runner: Node, prepare: Callable = Callable()) -> Harness:
	var harness = _open(runner, "campsite", prepare)
	harness.ctrl_p()
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_rules(runner: Node) -> void:
	var session = RrkSession.new()
	var allowed = true
	for screen_name in ALLOWED_SCREENS:
		allowed = allowed and RrkPopRules.can_open(session, screen_name)
	var denied = false
	for screen_name in DENIED_SCREENS:
		denied = denied or RrkPopRules.can_open(session, screen_name)
	runner.assert_true(allowed and not denied, "POP opens over the campsite, gateways, and skill sites only")
	session.practice = true
	var blocked_in_practice = not RrkPopRules.can_open(session, "campsite")
	session.practice = false
	session.pop_allowed = false
	blocked_in_practice = blocked_in_practice and not RrkPopRules.can_open(session, "campsite")
	session.pop_allowed = true
	runner.assert_true(blocked_in_practice and RrkPopRules.can_open(session, "campsite"), "POP is off in practice and on again after sign-in")
	runner.assert_true(RrkPopRules.book_page(0, 6, -1) == 0 and RrkPopRules.book_page(5, 6, 1) == 5 and RrkPopRules.book_page(2, 4, 1) == 3, "book pages clamp at both ends")
	runner.assert_true(RrkPopRules.bar_cel(0) == 0 and RrkPopRules.bar_cel(5) == 1 and RrkPopRules.bar_cel(12) == 4, "bar cel is supplies divided by three")

func _test_entry(runner: Node) -> void:
	var harness = _open_pop(runner)
	runner.assert_true(harness.top() is RrkPopScreen and harness.base() is RrkCampsiteScreen, "Ctrl+P opens POP over the campsite")
	_close(harness)
	for screen_name in ["gateway", "skill_site"]:
		var other = _open(runner, screen_name)
		other.ctrl_p()
		runner.assert_true(other.top() is RrkPopScreen, "Ctrl+P opens POP over " + screen_name)
		_close(other)
	for screen_name in ["trail", "entrance", "play_and_learn", "dance_hall"]:
		var closed = _open(runner, screen_name)
		closed.ctrl_p()
		runner.assert_true(not closed.top() is RrkPopScreen, "Ctrl+P does nothing over " + screen_name)
		_close(closed)
	var practice = _open(runner, "campsite", func(session): session.practice = true)
	practice.ctrl_p()
	runner.assert_true(not practice.top() is RrkPopScreen, "Ctrl+P does nothing in practice")
	_close(practice)

func _test_layout(runner: Node) -> void:
	var harness = _open_pop(runner)
	var pop: RrkPopScreen = harness.top()
	var positions_match = pop.buttons.size() == RrkAssets.POP_BUTTON_POSITIONS.size()
	for button_name in RrkAssets.POP_BUTTON_POSITIONS:
		positions_match = positions_match and pop.buttons[button_name].placed_position() == RrkAssets.POP_BUTTON_POSITIONS[button_name]
	runner.assert_true(positions_match and pop.pad.placed_position() == Vector2i(126, 40) and pop.eyes.placed_position() == Vector2i(443, 42), "the pad and its buttons sit where the sheets place them")
	runner.assert_true(not pop.buttons.has("speech") and not pop.hotspots.has_spot("speech"), "Speech is not created")
	var stacked = pop.pad.z_index < pop.buttons["menu"].z_index and pop.buttons["menu"].z_index > pop.pad.z_index
	runner.assert_true(stacked and pop.freezes_screens_below, "buttons draw over the pad and the screen below is frozen")
	_close(harness)

func _test_toggles(runner: Node) -> void:
	var harness = _open_pop(runner)
	var pop: RrkPopScreen = harness.top()
	var session = harness.module.session
	var ok = pop.buttons["music"].current_cel == 0 and pop.buttons["print"].current_cel == 0
	harness.press_spot("music")
	ok = ok and pop.buttons["music"].current_cel == 3
	harness.release()
	ok = ok and not session.music_enabled() and pop.buttons["music"].current_cel == 2
	ok = ok and pop.played_clips.back() == RrkAssets.pop_button_sound(RrkAssets.POP_CLIP_MUSIC_OFF)
	harness.press_spot("music")
	harness.release()
	ok = ok and session.music_enabled() and pop.buttons["music"].current_cel == 0
	ok = ok and pop.played_clips.back() == RrkAssets.pop_button_sound(RrkAssets.POP_CLIP_MUSIC_ON)
	harness.press_spot("print")
	harness.release()
	ok = ok and not session.printing_enabled() and pop.buttons["print"].current_cel == 2
	ok = ok and pop.played_clips.back() == RrkAssets.pop_button_sound(RrkAssets.POP_CLIP_PRINT_OFF)
	runner.assert_true(ok and harness.top() is RrkPopScreen, "Music and Print toggle the stored value, the cel, and the clip, and the pad stays")
	var reloaded = RrkSession.load_from(SAVE_DIRECTORY)
	reloaded.set_active_profile(PLAYER_NAME)
	runner.assert_true(reloaded.music_enabled() and not reloaded.printing_enabled(), "the toggles survive save and reload")
	_close(harness)

func _test_close(runner: Node) -> void:
	var open_pad = _open_pop(runner)
	open_pad.click(PAD_ART_POINT)
	open_pad.step(1)
	var stays = not open_pad.top().closing
	open_pad.step(140)
	runner.assert_true(stays and open_pad.top().eyes.sequence_name == RrkAssets.SEQUENCE_EYES_BLINK, "a click on the pad art keeps POP open, and the eyes blink when nobody plays")
	_close(open_pad)
	for how in ["outside", "eyes", "escape", "back"]:
		var harness = _open_pop(runner)
		match how:
			"outside":
				harness.click(OUTSIDE_POINT)
			"eyes":
				harness.press_spot("eyes")
			"escape":
				harness.press(KEY_ESCAPE)
			"back":
				harness.module.handle_back()
		harness.step(1)
		var squeezing = harness.top() is RrkPopScreen and harness.top().eyes.sequence_name == RrkAssets.SEQUENCE_EYES_SQUEEZE
		var closed = harness.play_until(func(): return harness.top() is RrkCampsiteScreen)
		runner.assert_true(squeezing and closed, "POP closes after Squeeze: " + how)
		_close(harness)

func _test_destinations(runner: Node) -> void:
	var cases = [["menu", 0, RrkCampsiteScreen], ["menu", 3, RrkCampsiteScreen], ["sign_in", 0, RrkSignInScreen], ["progress", 0, RrkProgressScreen]]
	for case in cases:
		var harness = _open_pop(runner)
		harness.module.session.last_sign_path = case[1]
		harness.press_spot(case[0])
		var pop: RrkPopScreen = harness.top()
		var locked = pop.hotspots.input_locked and harness.top() is RrkPopScreen
		harness.finish_pending_clip()
		var arrived = is_instance_of(harness.top(), case[2]) and harness.module.flow.overlays().is_empty()
		if case[0] == "menu":
			arrived = arrived and harness.top().mode == case[1]
		runner.assert_true(locked and arrived, case[0] + " waits for its clip, then goes to the destination " + str(case[1]))
		_close(harness)

func _test_stop(runner: Node) -> void:
	var harness = _open_pop(runner)
	harness.press_spot("stop")
	var quit_shown = harness.top() is RrkQuitScreen and harness.top().yes_head.z_index > harness.top().box.z_index
	harness.module.go_back()
	harness.step(CHANGE_TICKS)
	runner.assert_true(quit_shown and harness.top() is RrkPopScreen, "Stop pushes the quit box and No returns to the pad")
	_close(harness)

func _test_education(runner: Node) -> void:
	var harness = _open_pop(runner)
	harness.press_spot("education")
	harness.finish_pending_clip()
	var pop: RrkPopScreen = harness.top()
	var pages: RrkPopPages = pop.pages
	var topics = pages.state == RrkPopPages.STATE_TOPICS and not pop.buttons["menu"].visible
	topics = topics and pages.visible_buttons().size() == 4 and pages.art.current_cel == 0
	runner.assert_true(topics, "Education shows the topics page and hides the pad buttons")
	for book in 3:
		harness.press_spot(TOPIC_BUTTONS[book])
		var ok = pages.state == RrkPopPages.FIRST_BOOK_STATE + book and pages.page_count() == BOOK_PAGES[book]
		for ii in BOOK_PAGES[book] + 2:
			harness.press_spot("page_next")
		ok = ok and pages.page == BOOK_PAGES[book] - 1
		for ii in BOOK_PAGES[book] + 2:
			harness.press_spot("page_back")
		ok = ok and pages.page == 0
		harness.press_spot("page_done")
		ok = ok and pages.state == RrkPopPages.STATE_TOPICS
		runner.assert_true(ok, "book " + str(book + 1) + " pages clamp and Done returns to the topics page")
	harness.press_spot("page_done")
	runner.assert_true(not pages.is_active() and pop.buttons["menu"].visible and harness.top() is RrkPopScreen, "Done again returns to the pad")
	harness.press_spot("education")
	harness.finish_pending_clip()
	harness.press(KEY_ESCAPE)
	harness.step(2)
	runner.assert_true(pop.pages.state == RrkPopPages.STATE_PAD, "Escape leaves the topics page")
	_close(harness)

func _test_stop_saves(runner: Node) -> void:
	var harness = _open_pop(runner)
	harness.module.session.record()["music"] = 0
	harness.click(OUTSIDE_POINT)
	harness.play_until(func(): return harness.top() is RrkCampsiteScreen)
	var reloaded = RrkSession.load_from(SAVE_DIRECTORY)
	reloaded.set_active_profile(PLAYER_NAME)
	runner.assert_true(not reloaded.music_enabled(), "closing the pad writes the profile")
	_close(harness)
