extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrf_hub/"
const PACK_PATH = "res://retail/rrf.tlczip"
const CHANGE_TICKS = 2
const TALK_TICK_LIMIT = 200
const SEED = 7
const PLAYER_NAME = "Amy"
const PLACES = ["treehouse", "store", "studio", "workshop"]
const ARRIVALS = [["sign_in", "517"], ["progress_clock", "517"], ["treehouse", "513"], ["store", "514"], ["studio", "515"], ["workshop", "516"]]
const HOUR_CASES = [[0, 12], [4, 11], [47, 1], [48, 1]]
const WAITING = RrfHubScreen.State.WAITING
const GREETING = RrfHubScreen.State.GREETING
const HINT = RrfHubScreen.State.HINT
const FAREWELL = RrfHubScreen.State.FAREWELL
const IDLE_TICKS = 500
const AMBIENT_TICKS = 300

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrfHubScreen:
		return module.flow.base_screen() as RrfHubScreen

	func arrive(origin: String) -> void:
		module.replace_screen(origin)
		step(CHANGE_TICKS)
		module.session.sign_in(PLAYER_NAME)
		module.replace_screen("hub")
		step(CHANGE_TICKS - 1)

	func settle() -> bool:
		for ii in TALK_TICK_LIMIT:
			if screen().state == RrfHubScreen.State.WAITING:
				return true
			finish_voices([screen().loop_handle, screen().return_handle, screen().travel_handle])
			step()
		return false

	func press_spot(spot_name: String) -> void:
		click(Vector2(screen().hotspots.spot_rect(spot_name).get_center()))

	func point_at(point: Vector2) -> void:
		var event = InputEventMouseMotion.new()
		event.position = point
		module.flow.handle_input(event)

	func move_to(spot_name: String) -> void:
		var event = InputEventMouseMotion.new()
		event.position = Vector2(screen().hotspots.spot_rect(spot_name).get_center()) if spot_name != "" else Vector2(5, 5)
		module.flow.handle_input(event)

	func voices() -> Dictionary:
		return module.words().table(RrfAssets.TABLE_HUB_VOICES)

	func place_data(place: String) -> Dictionary:
		return screen().mouse_host.place_data(place)

	func playing(handle: int) -> bool:
		return host.sound_pool.is_active(handle)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	for test_name in [
		"_test_arrivals", "_test_first_visit", "_test_interrupts", "_test_hours", "_test_hints", "_test_regions",
		"_test_doors", "_test_farewell", "_test_idle", "_test_ambient", "_test_music", "_test_overlays", "_test_pointer_moves_elsewhere",
	]:
		var harness = _open(runner)
		call(test_name, runner, harness)
		harness.stop()

func _open(runner: Node, is_first_visit: bool = false) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrf", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrfAssets.NATIVE_SIZE)
	harness.module = RrfModule.new()
	harness.start_module()
	harness.module.random_pick.random.seed = SEED
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	if not is_first_visit:
		harness.module.session.clear_first_visit("hub")
	return harness

func _test_arrivals(runner: Node, harness: Harness) -> void:
	for arrival in ARRIVALS:
		var origin: String = arrival[0]
		harness.arrive(origin)
		var mouse_host = harness.screen().mouse_host
		var expected: Array = harness.place_data(origin).return_voices if PLACES.has(origin) else harness.voices().welcome
		var front = origin == "store" or origin == "studio"
		runner.assert_true(mouse_host.gesture_track == arrival[1] and expected.has(mouse_host.voice_keys[0]), origin + " greets with its gesture and voice")
		runner.assert_true(mouse_host.layer == (15 if front else 5), origin + " sets the mouse layer")
		runner.assert_true(harness.settle() and mouse_host.layer == 5 and mouse_host.mouse.pose == 0, origin + " greeting ends at rest")

func _test_first_visit(runner: Node, _harness: Harness) -> void:
	var harness = _open(runner, true)
	harness.arrive("sign_in")
	var screen = harness.screen()
	runner.assert_true(screen.is_first_greeting and screen.mouse_host.voice_keys[0] == harness.voices().first_visit, "the first visit has its own line")
	harness.press_spot("treehouse")
	harness.press_spot("mouse")
	harness.press(KEY_SPACE)
	screen.on_idle()
	runner.assert_true(screen.state == GREETING and screen.is_first_greeting, "the first greeting ignores places, the mouse, keys and idle")
	runner.assert_true(harness.settle() and not harness.module.session.is_first_visit("hub"), "the first greeting clears the flag")
	harness.arrive("sign_in")
	runner.assert_true(harness.voices().welcome.has(harness.screen().mouse_host.voice_keys[0]), "the next arrival is welcomed")
	harness.stop()

func _test_interrupts(runner: Node, harness: Harness) -> void:
	for start in [GREETING, HINT]:
		harness.arrive("sign_in")
		if start == HINT:
			harness.settle()
			harness.press_spot("mouse")
		runner.assert_true(harness.screen().state == start, "the talk is under way")
		harness.press_spot("treehouse")
		var screen = harness.screen()
		runner.assert_true(screen.state == FAREWELL and screen.mouse_host.gesture_track == "509" and screen.mouse_host.voice_keys.is_empty(), "a click cuts the talk and starts the farewell")

func _test_hours(runner: Node, harness: Harness) -> void:
	var hours: Array = harness.voices().hours_left
	var said: Array = []
	for ii in 8:
		harness.arrive(PLACES[ii % PLACES.size()])
		said.append(harness.screen().mouse_host.voice_keys.size() == 2)
	for ii in 5:
		runner.assert_true(said.slice(ii, ii + 4).count(true) == 1, "one in four arrivals tells the hours")
	for ii in 4:
		harness.arrive("sign_in")
		runner.assert_true(harness.screen().mouse_host.voice_keys.size() == 1, "sign-in never tells the hours")
	var rounds_done = 0
	for hour_case in HOUR_CASES:
		for rule in harness.module.session.clock_table.activities:
			while rounds_done < hour_case[0] and harness.module.session.rounds(rule.activity) < int(rule.rounds):
				harness.module.session.count_round(rule.activity)
				rounds_done += 1
		runner.assert_true(harness.screen().mouse_host.hours_voice() == hours[hour_case[1] - 1], str(hour_case[0]) + " rounds name " + str(hour_case[1]) + " hours")

func _test_hints(runner: Node, harness: Harness) -> void:
	harness.arrive("sign_in")
	harness.settle()
	var said: Array = []
	for ii in 4:
		harness.press_spot("mouse")
		said.append(harness.screen().mouse_host.voice_keys[0])
		harness.settle()
	var unique: Dictionary = {}
	for key in said:
		unique[key] = true
	runner.assert_true(unique.size() == 4, "four hints in a row differ: " + str(said))

func _test_regions(runner: Node, harness: Harness) -> void:
	harness.arrive("sign_in")
	harness.settle()
	var screen = harness.screen()
	for region in RrfAssets.HUB_REGIONS:
		var point = region.rect.get_center() if region.spot != "background" else Vector2i(5, 5)
		runner.assert_true(screen.hotspots.spot_at(Vector2(point)) == region.spot and screen.cursor_at(point) == region.cursor, region.spot + " has its cursor")
	runner.assert_true(screen.hotspots.spot_at(Vector2(300, 200)) == "mouse" and screen.hotspots.spot_at(Vector2(300, 60)) == "clock", "the mouse is above the clock")
	for region in RrfAssets.HUB_REGIONS:
		harness.arrive("sign_in")
		harness.settle()
		harness.click(Vector2(harness.screen().hotspots.spot_rect(region.spot).get_center() if region.target != "" else Vector2i(5, 5)))
		screen = harness.screen()
		if region.target == "":
			runner.assert_true(screen.state == WAITING, "the background does nothing")
		elif region.target == "options":
			runner.assert_true(screen.state == RrfHubScreen.State.OPENING_OPTIONS, "the button opens the board")
			harness.step(CHANGE_TICKS + 1)
			harness.module.handle_back()
			harness.step(CHANGE_TICKS)
		elif region.target == "mouse":
			runner.assert_true(screen.state == HINT and screen.cursor_at(Vector2i(5, 400)) == RrfAssets.CursorNumber.ARROW, "the mouse hints under the arrow")
		else:
			runner.assert_true(screen.state == FAREWELL and screen.destination == region.target, region.spot + " leads to " + region.target)
			runner.assert_true(harness.module.cursors.current_name == "2", "the farewell shows the arrow")

func _test_doors(runner: Node, harness: Harness) -> void:
	harness.arrive("sign_in")
	var doors = harness.screen().doors
	harness.move_to("treehouse")
	runner.assert_true(harness.screen().cursor_at(harness.screen().pointer_position) == RrfAssets.CursorNumber.ARROW, "the greeting shows the arrow")
	harness.step(4)
	runner.assert_true(doors.frames.treehouse == 8, "a door opens in four ticks during the greeting")
	harness.move_to("store_part")
	harness.step(1)
	runner.assert_true(doors.frames.treehouse == 6 and doors.frames.store == 2, "two doors move at once")
	harness.move_to("")
	harness.step(4)
	runner.assert_true(doors.frames.values().all(func(frame): return frame == 0), "the doors close")

func _test_farewell(runner: Node, harness: Harness) -> void:
	harness.arrive("sign_in")
	harness.settle()
	harness.press_spot("store")
	var screen = harness.screen()
	runner.assert_true(screen.mouse_host.layer == 15, "the store farewell is in front")
	harness.step(8)
	runner.assert_true(harness.screen() == screen and screen.mouse_host.mouse.shown_frames[0] == RrfCharacter.HIDDEN_FRAME, "the mouse hides before leaving")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "travel" and harness.module.trip.place == "store", "the farewell leads to the store")
	harness.arrive("sign_in")
	harness.settle()
	harness.press_spot("clock")
	harness.press(KEY_SPACE)
	harness.step()
	runner.assert_true(harness.module.current_screen == "progress_clock", "a key leaves at once")
	harness.arrive("sign_in")
	harness.settle()
	harness.press_spot("treehouse")
	harness.press_spot("background")
	harness.step()
	runner.assert_true(harness.module.current_screen == "travel" and harness.module.trip.place == "treehouse", "a click leaves at once")
	harness.arrive("sign_in")
	harness.settle()
	harness.press_spot("workshop")
	harness.module.handle_back()
	harness.step()
	runner.assert_true(harness.module.current_screen == "hub" and harness.screen().state == FAREWELL and harness.module.flow.overlays().is_empty(), "back in a farewell does nothing")

func _test_idle(runner: Node, harness: Harness) -> void:
	harness.arrive("sign_in")
	harness.settle()
	harness.press(KEY_SPACE)
	harness.step(IDLE_TICKS - 1)
	runner.assert_true(harness.screen().state == WAITING, "no hint before the idle time")
	harness.press(KEY_SPACE)
	harness.step(IDLE_TICKS - 1)
	runner.assert_true(harness.screen().state == WAITING, "a key restarts the wait")
	harness.step()
	runner.assert_true(harness.screen().state == HINT, "the idle time gives a hint")

func _test_ambient(runner: Node, harness: Harness) -> void:
	harness.arrive("sign_in")
	var ambient = harness.screen().ambient
	harness.step(AMBIENT_TICKS)
	var first = ambient.last_index
	runner.assert_true(first >= 0 and ambient.actors[first].is_active(), "an ambient animation plays")
	harness.step(AMBIENT_TICKS)
	runner.assert_true(ambient.last_index != first, "the next one differs")
	harness.module.session.delete_profile(PLAYER_NAME)
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	harness.arrive("sign_in")
	ambient = harness.screen().ambient
	ambient.attempt()
	runner.assert_true(ambient.last_index == -1, "none plays during the first visit")

func _test_music(runner: Node, harness: Harness) -> void:
	harness.arrive("sign_in")
	runner.assert_true(harness.playing(harness.screen().loop_handle), "the loop starts at once from sign-in")
	harness.arrive("treehouse")
	var screen = harness.screen()
	runner.assert_true(harness.playing(screen.return_handle) and not harness.playing(screen.loop_handle), "the return music comes first")
	harness.host.sound_pool.stop(screen.return_handle)
	harness.step()
	runner.assert_true(harness.playing(screen.loop_handle), "the loop follows the return music")
	harness.settle()
	harness.press_spot("store")
	runner.assert_true(harness.playing(screen.travel_handle) and not harness.playing(screen.loop_handle), "the travel music stops the loop")

func _test_pointer_moves_elsewhere(runner: Node, harness: Harness) -> void:
	harness.arrive("sign_in")
	harness.settle()
	var screen = harness.screen()
	harness.press_spot("options")
	harness.step(CHANGE_TICKS + 1)
	harness.point_at(Vector2(screen.hotspots.spot_rect("treehouse").get_center()))
	harness.module.handle_back()
	harness.step(CHANGE_TICKS)
	runner.assert_true(screen.options_button.pose == RrfAssets.HubOptionsPose.REST, "the options button rests when the pointer left it on the board")
	runner.assert_true(harness.module.cursors.current_name == "5" and screen.doors.frames.treehouse > 0, "the hub sees the pointer where the board left it")
	harness.point_at(Vector2(RrfAssets.QUESTION_RIGHT_REGION.get_center()))
	harness.module.handle_back()
	harness.step()
	var box = harness.module.flow.top_screen() as RrfQuestionBox
	runner.assert_true(box != null and box.choice_named("no").actor.drawn_cels.back().cel == box.choice_named("no").actor.sheet.frame_front_cel(0, RrfAssets.QuestionButtonFrame.PRESSED).code, "a box that opens under the pointer shows its button pressed")
	harness.press(KEY_N)
	harness.finish_voices()
	harness.step(CHANGE_TICKS)
	harness.module.travel_home("treehouse", true)
	harness.step()
	harness.point_at(Vector2(_spot_center("store")))
	harness.module.handle_back()
	harness.step(CHANGE_TICKS + 2)
	runner.assert_true(harness.screen() != null and harness.screen().doors.frames.store > 0, "the hub sees where the pointer went during the movie")

func _spot_center(spot_name: String) -> Vector2i:
	for region in RrfAssets.HUB_REGIONS:
		if region.spot == spot_name:
			return region.rect.get_center()
	return Vector2i.ZERO

func _test_overlays(runner: Node, harness: Harness) -> void:
	harness.arrive("treehouse")
	harness.press_spot("options")
	harness.step(CHANGE_TICKS + 1)
	var screen = harness.screen()
	runner.assert_true(not harness.module.flow.overlays().is_empty() and not harness.playing(screen.return_handle) and not harness.playing(screen.loop_handle), "the board stops the sounds")
	harness.module.handle_back()
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.screen() == screen and screen.state == WAITING and harness.playing(screen.loop_handle), "leaving the board starts the loop over")
	for by_key in [true, false]:
		if by_key:
			harness.press(KEY_ESCAPE)
		else:
			harness.module.handle_back()
		harness.step(CHANGE_TICKS)
		var box = harness.module.flow.top_screen() as RrfQuestionBox
		runner.assert_true(box != null and not harness.playing(screen.loop_handle), "the question stops the loop")
		harness.press(KEY_N)
		harness.finish_voices()
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.module.flow.overlays().is_empty() and harness.playing(screen.loop_handle), "no resumes the hub")
	harness.press(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	harness.press(KEY_Y)
	harness.finish_voices()
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.exit_count == 1, "yes quits")
