extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const Support = preload("res://testing/suites/rrs_overlay_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrs_leaving/"
const YES_CORNER = Vector2i(221, 176)
const NO_CORNER = Vector2i(360, 160)
const YES_PICTURES = 6
const NO_PICTURES = 8
const PICTURE_MILLISECONDS = 125
const SLIDE_STEP = 34
const SLIDE_STEPS = 8
const PLAYER_SCREENS = ["tower_room", "activity_room", "runway_entrance", "skillway_entrance", "skillway", "mirror_hall", "mirror", "runway", "science", "journal", "email", "song", "closing", "world", "progress"]

func run(runner: Node) -> void:
	if not FileAccess.file_exists(Support.PACK_PATH):
		print("SKIP: no retail pack at " + Support.PACK_PATH)
		return
	var harness = _open(runner)
	_test_ways_in(runner, harness)
	_test_layout(runner, harness)
	_test_answers_no(runner, harness)
	_test_ignored_and_frozen(runner, harness)
	Support.close(harness)
	_test_yes(runner)
	_test_shutdown(runner)
	_test_return(runner)

func _open(runner: Node) -> Support.Harness:
	var harness = Support.open(runner, SAVE_DIRECTORY)
	harness.finishes_sounds = false
	return harness

func _ask(harness: Support.Harness, screen_name: String = "tower_room", fields: Dictionary = {}) -> RrsQuitQuestion:
	harness.enter_screen(screen_name, fields)
	harness.key(KEY_ESCAPE)
	return harness.module.flow.top_screen() as RrsQuitQuestion

func _test_ways_in(runner: Node, harness: Support.Harness) -> void:
	for screen_name in PLAYER_SCREENS:
		for way in ["Escape", "back"]:
			harness.enter_screen(screen_name)
			if way == "Escape":
				harness.key(KEY_ESCAPE)
			else:
				harness.back()
			runner.assert_eq(harness.top_name(), "quit_question", way + " asks in " + screen_name)
	harness.enter_screen("transition")
	harness.key(KEY_ESCAPE)
	harness.back()
	runner.assert_true(harness.module.current_route.name == "transition" and harness.module.flow.overlays().is_empty() and harness.exit_count == 0, "Escape and back do nothing in the transition")

func _test_layout(runner: Node, harness: Support.Harness) -> void:
	var question = _ask(harness)
	for wanted in [[question.yes_button, YES_CORNER, YES_PICTURES, "Yes"], [question.no_button, NO_CORNER, NO_PICTURES, "No"]]:
		var actor: TlcActor = wanted[0]
		runner.assert_eq(Vector2i(actor.drawn_cels.back().position), wanted[1], wanted[3] + " sits at its corner")
		runner.assert_eq(actor.sheet.cel_count, wanted[2], wanted[3] + " has its pictures")
		runner.assert_true(actor.frame_milliseconds == PICTURE_MILLISECONDS and actor.state == TlcActor.ActorState.PLAYING, wanted[3] + " runs by itself")
	var first_event = question.yes_button.event_index
	harness.advance(PICTURE_MILLISECONDS)
	runner.assert_true(question.yes_button.event_index != first_event, "the pictures move on")
	runner.assert_true(harness.host.sound.is_playing_key(question.question_line), "the question is spoken")
	harness.module.show_screen("quit_question")
	harness.step(2)
	runner.assert_eq(harness.module.flow.overlays().size(), 1, "the question never stacks over itself")

func _test_answers_no(runner: Node, harness: Support.Harness) -> void:
	for way in ["click", "N", "Escape", "back"]:
		var question = _ask(harness)
		var below = harness.base()
		var line = question.question_line
		match way:
			"click":
				harness.click_at(harness.point_on(question.no_button))
			"N":
				harness.key(KEY_N)
			"Escape":
				harness.key(KEY_ESCAPE)
			"back":
				harness.back()
		runner.assert_true(harness.module.flow.overlays().is_empty() and harness.base() == below and harness.exit_count == 0, way + " says no")
		runner.assert_true(not harness.host.sound.is_playing_key(line), way + " cuts the question")
	harness.enter_screen("tower_room")
	harness.module.show_screen("options")
	harness.step(2)
	var options = harness.top() as RrsOptions
	options._press("help")
	harness.advance(RrsAssets.OPTIONS_PRESS_MILLISECONDS, 2)
	harness.key(KEY_ESCAPE)
	runner.assert_eq(harness.module.flow.overlays().size(), 2, "the question opens over the options board")
	harness.key(KEY_N)
	runner.assert_true(harness.module.flow.top_screen() == options and options.pages.is_open and options.pages.pages.page == 1, "the options page is as before")

func _test_ignored_and_frozen(runner: Node, harness: Support.Harness) -> void:
	var question = _ask(harness, "world")
	var world = harness.base() as RrsWorldScreen
	var sam_event = world.sam.head.event_index
	var idle = world.idle_milliseconds
	harness.advance(1000, 40)
	runner.assert_true(world.idle_milliseconds == idle and world.sam.head.event_index == sam_event, "the screen stands still")
	for keycode in [KEY_ENTER, KEY_SPACE, KEY_TAB, KEY_A]:
		harness.key(keycode)
	harness.click_at(Vector2i(180, 135))
	harness.click_at(Vector2i(5, 5))
	runner.assert_true(harness.module.flow.top_screen() == question and not question.hotspots.input_locked and harness.exit_count == 0, "other keys and presses do nothing")
	var was_enabled = harness.session().music_enabled
	harness.key(KEY_M, true)
	runner.assert_true(harness.session().music_enabled != was_enabled and harness.module.flow.top_screen() == question, "Ctrl+M switches music")
	harness.enter_screen("tower_room")
	harness.module.show_screen("bezel")
	harness.step(2)
	harness.advance(SLIDE_STEP, SLIDE_STEPS)
	harness.key(KEY_ESCAPE)
	harness.advance(SLIDE_STEP, SLIDE_STEPS)
	harness.step(2)
	runner.assert_true(harness.top_name() == "quit_question" and harness.module.flow.overlays().size() == 1, "the board slides away before the question")

func _test_yes(runner: Node) -> void:
	for way in ["click", "Y"]:
		var harness = _open(runner)
		var question = _ask(harness, "activity_room", {"stage": 2, "total_points": 75})
		var kept: Dictionary = harness.session().record().duplicate(true)
		harness.session().unfinished = {"room": 1}
		if way == "click":
			harness.click_at(harness.point_on(question.yes_button))
		else:
			harness.key(KEY_Y)
		var line = question.goodbye_line
		runner.assert_true(harness.host.sound.is_playing_key(line) and harness.exit_count == 0, way + " plays the farewell first")
		harness.key(KEY_N)
		harness.key(KEY_ESCAPE)
		harness.back()
		var was_enabled = harness.session().music_enabled
		harness.key(KEY_M, true)
		runner.assert_true(harness.module.flow.top_screen() == question and harness.session().music_enabled == was_enabled, way + " locks all input")
		harness.host.sound.stop()
		for ii in 10:
			harness.step()
		runner.assert_eq(harness.exit_count, 1, way + " leaves when the farewell ends")
		var saved = RrsSession.load_from(SAVE_DIRECTORY, harness.module.words())
		saved.set_active_profile(Support.PLAYER)
		runner.assert_true(int(saved.record().total_points) == 75 and int(saved.record().activity) == int(kept.activity) and int(saved.record().place) == int(kept.place), way + " keeps the player's place")
		var stop = harness.session().current_stop()
		harness.module.shutdown()
		saved.drop_unfinished()
		saved.choose_player(Support.PLAYER)
		runner.assert_true(saved.current_stop() == stop and saved.unfinished.is_empty(), way + " opens the same stop again")
		Support.close(harness)

func _test_shutdown(runner: Node) -> void:
	for moment in ["question", "farewell"] + PLAYER_SCREENS + ["transition", "sign_in"]:
		var harness = _open(runner)
		if moment == "question" or moment == "farewell":
			_ask(harness)
			if moment == "farewell":
				harness.key(KEY_Y)
		else:
			harness.enter_screen(moment)
		harness.session().record().total_points = 90
		harness.module.shutdown()
		var saved = RrsSession.load_from(SAVE_DIRECTORY, harness.module.words())
		saved.set_active_profile(Support.PLAYER)
		runner.assert_eq(int(saved.record().get("total_points", 0)), 90, "shutdown saves during " + moment)
		Support.close(harness)
	var empty = Support.open(runner, SAVE_DIRECTORY)
	empty.module.shutdown()
	runner.assert_true(not FileAccess.file_exists(SAVE_DIRECTORY.path_join(TlcProfileStore.FILE_NAME)), "without a player nothing is saved")
	Support.close(empty)

func _test_return(runner: Node) -> void:
	var harness = Support.open(runner, SAVE_DIRECTORY)
	_ask(harness)
	harness.session().unfinished = {"room": 1}
	harness.module.shutdown()
	harness.stop()
	var again = Support.Harness.new()
	again.save_directory = SAVE_DIRECTORY
	again.attach(runner, "rrs", ShellTestSupport.SharedPacks.open_path(Support.PACK_PATH), SAVE_DIRECTORY, RrsAssets.NATIVE_SIZE)
	again.module = RrsModule.new()
	again.start_module()
	runner.assert_true(again.base() is RrsOpeningScreen and again.module.flow.overlays().is_empty() and again.session().unfinished.is_empty(), "a return starts at the opening with nothing left")
	Support.close(again)
