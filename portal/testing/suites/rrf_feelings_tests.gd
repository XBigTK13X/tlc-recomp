extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrf_feelings/"
const PACK_PATH = "res://retail/rrf.tlczip"
const SEED = 11
const PLAYER_NAME = "Amy"
const SCREEN_NAME = "feelings"
const PLACE_NAME = "studio"
const TICK_LIMIT = 800
const IDLE_TICKS = 500
const BLINK_TICKS = 900
const CHANGE_TICKS = 2
const ENDING_TICKS = 60
const HAND_START = Vector2i(306, 274)
const ARM_START = Vector2i(525, 453)
const ASKER_POINT = Vector2i(250, 20)
const GROUND_POINT = Vector2i(20, 20)
const EXIT_POINT = Vector2i(100, 460)
const SHARED_EXIT_POINT = Vector2i(400, 460)
const HAND_POINT = Vector2i(500, 320)
const BIRDS_POINT = Vector2i(60, 90)
const FIRST_BOX = Rect2i(22, 140, 212, 211)
const SECOND_BOX = Rect2i(219, 101, 202, 201)
const THIRD_BOX = Rect2i(406, 74, 189, 188)
const GREETING = RrfOutsideScreen.State.GREETING
const WAITING = RrfOutsideScreen.State.WAITING
const ANSWERING = RrfOutsideScreen.State.ANSWERING
const TALKING = RrfOutsideScreen.State.TALKING
const SOLVING = RrfOutsideScreen.State.SOLVING
const FAREWELL = RrfOutsideScreen.State.FAREWELL
const OVERLAY = RrfOutsideScreen.State.OVERLAY

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrfOutsideScreen:
		return module.flow.base_screen() as RrfOutsideScreen

	func game() -> RrfFeelingsGame:
		return screen().game

	func table() -> Dictionary:
		return module.words().table(RrfAssets.TABLE_FEELINGS)

	func arrive() -> void:
		module.replace_screen("hub")
		step(CHANGE_TICKS)
		module.replace_screen(SCREEN_NAME)
		step()

	func visit_later() -> void:
		module.session.clear_first_visit(SCREEN_NAME)
		arrive()

	func wait() -> void:
		visit_later()
		press(KEY_SPACE)
		speak_until(WAITING)

	func speak_step() -> void:
		finish_voices([screen().loop_handle])
		step()

	func speak_until(state: int) -> bool:
		for ii in TICK_LIMIT:
			if screen().state == state:
				return true
			speak_step()
		return false

	func go_to(screen_name: String) -> bool:
		for ii in TICK_LIMIT:
			if module.current_screen == screen_name:
				return true
			if module.current_screen == "travel":
				host.movie_player.player.finished.emit()
			speak_step() if screen() != null else step()
		return false

	func playing_keys() -> Array:
		return host.sound_pool._voices.filter(func(voice): return voice != null).map(func(voice): return voice.key)

	func clip_keys() -> Array:
		return screen().talk.lines.map(func(line): return str(line.clip))

	func pose(speaker_name: String) -> int:
		return screen().talk.characters[speaker_name].pose

	func figure_point(figure: int) -> Vector2i:
		var box = game().board.boxes[figure]
		for yy in range(box.position.y, box.end.y):
			for xx in range(box.position.x, box.end.x):
				var point = Vector2i(xx, yy)
				if game().board.figure_at(point) == figure and screen().hotspots.spot_at(Vector2(point)) == "background":
					return point
		return Vector2i(-1, -1)

	func wanted() -> int:
		return game().rules.wanted_figure()

	func wrong() -> int:
		return (wanted() + 1) % 3

	func click_at(point: Vector2i) -> void:
		click(Vector2(point))

	func click_figure(figure: int) -> void:
		click_at(figure_point(figure))

	func ctrl_p() -> void:
		var chord = EngineTestSupport.key_press(KEY_P)
		chord.ctrl_pressed = true
		module.flow.handle_input(chord)
		step(CHANGE_TICKS)

	func cuts() -> Array:
		return [
			["a figure", click_at.bind(FIRST_BOX.get_center())], ["the exit region", click_at.bind(EXIT_POINT)],
			["a key", press.bind(KEY_A)], ["back", screen().handle_back], ["the board keys", ctrl_p],
		]

func test_names() -> Array:
	return [
		"_test_door", "_test_first_visit", "_test_greetings", "_test_greeting_cuts", "_test_game_scene",
		"_test_first_question", "_test_wrong", "_test_right", "_test_right_cuts",
	]

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	for test_name in test_names():
		var harness = _open(runner)
		call(test_name, runner, harness)
		harness.stop()

func _open(runner: Node) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrf", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrfAssets.NATIVE_SIZE)
	harness.module = RrfModule.new()
	harness.start_module()
	harness.module.random_pick.random.seed = SEED
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	return harness

func _test_door(runner: Node, harness: Harness) -> void:
	harness.module.session.clear_first_visit("hub")
	harness.module.replace_screen("hub")
	harness.step(CHANGE_TICKS)
	harness.press(KEY_SPACE)
	harness.click(Vector2(harness.module.flow.base_screen().hotspots.spot_rect(PLACE_NAME).get_center()))
	for ii in TICK_LIMIT:
		if harness.module.current_screen == SCREEN_NAME:
			break
		if harness.module.current_screen == "travel":
			harness.host.movie_player.player.finished.emit()
		harness.finish_voices()
		harness.step()
	harness.step()
	runner.assert_true(harness.screen() != null and harness.screen().state == GREETING, "the studio door leads to the outside screen")
	runner.assert_true(harness.screen().place_config.palette == RrfAssets.FEELINGS_GREETING_PALETTE, "it starts with the greeting scene")
	var music: Array = harness.table().music
	var heard: Array = []
	for ii in 3:
		harness.visit_later()
		var loop = harness.screen().loop_sound
		heard.append(loop)
		harness.press(KEY_SPACE)
		harness.step()
		runner.assert_true(harness.playing_keys().has(loop) and music.has(loop), "the music loops through the change of scene " + loop)
	heard.sort()
	var expected = music.duplicate()
	expected.sort()
	runner.assert_true(heard == expected, "three visits play three different clips " + str(heard))

func _test_first_visit(runner: Node, harness: Harness) -> void:
	harness.arrive()
	var screen = harness.screen()
	var none = RrfCharacter.NO_POSE
	runner.assert_true(screen.is_first_greeting and harness.clip_keys().size() == 6, "six clips on the first visit")
	runner.assert_true(harness.clip_keys()[0] == str(harness.table().first_visit[0].clip), "Pierre comes in by their own track")
	runner.assert_true(harness.pose("rabbit") == none and harness.pose("resting_birds") != none and harness.pose("singer") == none, "the rabbit is hidden, the birds are shown")
	var lines = harness.clip_keys()
	harness.click_at(FIRST_BOX.get_center())
	harness.press(KEY_A)
	harness.click_at(EXIT_POINT)
	harness.ctrl_p()
	runner.assert_true(screen.state == GREETING and harness.clip_keys() == lines and harness.module.current_screen == SCREEN_NAME and harness.module.flow.overlays().is_empty(), "nothing cuts the first greeting")
	runner.assert_true(harness.module.session.is_first_visit(SCREEN_NAME), "the flag is still set")
	runner.assert_true(harness.speak_until(TALKING) and not harness.module.session.is_first_visit(SCREEN_NAME), "the flag is cleared before the question")
	harness.module.session.save()
	var loaded = RrfSession.load_from(SAVE_DIRECTORY, harness.module.words().progress_clock())
	loaded.sign_in(PLAYER_NAME)
	runner.assert_true(not loaded.is_first_visit(SCREEN_NAME), "and saved")
	harness.arrive()
	harness.module.session.delete_profile(PLAYER_NAME)
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	harness.arrive()
	harness.screen().handle_back()
	harness.step()
	runner.assert_true(harness.module.is_asking(), "back in the first greeting asks to leave")

func _test_greetings(runner: Node, harness: Harness) -> void:
	var heard: Array = []
	for ii in 3:
		harness.visit_later()
		runner.assert_true(harness.pose("pierre") == RrfAssets.FEELINGS_PIERRE_REST_POSE or harness.screen().talk.is_speaking(), "Pierre stands there")
		runner.assert_true(harness.clip_keys().size() == 4, "four clips later")
		heard.append(harness.clip_keys()[2])
	heard.sort()
	runner.assert_true(heard[0] != heard[1] and heard[1] != heard[2], "the three greetings take turns " + str(heard))
	for ii in TICK_LIMIT:
		if harness.pose("rabbit") != RrfCharacter.NO_POSE:
			break
		harness.speak_step()
	runner.assert_true(harness.pose("rabbit") != RrfCharacter.NO_POSE and harness.screen().state == GREETING, "the rabbit comes in")
	runner.assert_true(harness.speak_until(TALKING) and harness.clip_keys().size() in [2, 3], "the question follows")

func _test_greeting_cuts(runner: Node, harness: Harness) -> void:
	for index in 5:
		harness.visit_later()
		var cut = harness.cuts()[index]
		cut[1].call()
		harness.step()
		var screen = harness.screen()
		var is_cut = harness.module.current_screen == SCREEN_NAME and screen.state == TALKING and harness.game().board != null
		is_cut = is_cut and harness.clip_keys()[-1] == harness.game().rules.question_clips()[-1] and harness.module.flow.overlays().is_empty()
		runner.assert_true(is_cut and harness.game().chosen_figure == RrfFeelingsBoard.NO_FIGURE, cut[0] + " only cuts a later greeting")

func _scene_is_clean(harness: Harness) -> bool:
	return ["pierre", "rabbit", "resting_birds"].all(func(speaker): return harness.pose(speaker) == RrfCharacter.NO_POSE)

func _test_game_scene(runner: Node, harness: Harness) -> void:
	harness.wait()
	var game = harness.game()
	runner.assert_true(_scene_is_clean(harness), "Pierre, the rabbit and the resting birds are gone")
	for figure in 3:
		var actor = game.board.figures[figure]
		var cel = actor.sheet.frame_front_cel(0, game.rules.feeling_at(figure))
		runner.assert_true(actor.drawn_cels.size() == 1 and actor.drawn_cels[0].cel == cel.code, "figure " + str(figure) + " shows its feeling")
	runner.assert_true(game.board.boxes == [FIRST_BOX, SECOND_BOX, THIRD_BOX], "the boxes " + str(game.board.boxes))
	runner.assert_true(game.hand.hand.drawn_cels.size() == 1 and game.hand.arm.drawn_cels.size() == 1, "hand and arm are drawn")
	runner.assert_true(harness.screen().talk.characters.singer.shown_frames[0] == 2, "the singer holds part 0")
	harness.screen().on_idle()
	harness.speak_until(WAITING)
	runner.assert_true(_scene_is_clean(harness), "still gone after an idle line")
	harness.click_at(HAND_POINT)
	harness.speak_until(WAITING)
	runner.assert_true(_scene_is_clean(harness) and harness.screen().talk.characters.singer.shown_frames[0] == 2, "still gone after the rabbit's line")
	harness.click_at(EXIT_POINT)
	harness.step()
	runner.assert_true(harness.screen().state == FAREWELL and _scene_is_clean(harness), "still gone in the farewell")

func _test_first_question(runner: Node, harness: Harness) -> void:
	var song = [str(harness.table().hints.singer[0][0].clip)]
	for index in 3:
		harness.module.session.delete_profile(PLAYER_NAME)
		harness.module.session.create_profile(PLAYER_NAME)
		harness.module.session.sign_in(PLAYER_NAME)
		harness.arrive()
		harness.speak_until(TALKING)
		runner.assert_true(harness.clip_keys() != song, "the song does not come before the question")
		var lost = [harness.click_at.bind(FIRST_BOX.get_center()), harness.click_at.bind(EXIT_POINT), harness.ctrl_p][index]
		lost.call()
		harness.step()
		var screen = harness.screen()
		runner.assert_true(screen != null and screen.state == TALKING and harness.clip_keys() == song and harness.module.flow.overlays().is_empty(), "the press is lost and the song starts " + str(index))
		harness.click_figure(harness.wanted())
		runner.assert_true(screen.state == ANSWERING, "a figure answers during the song")
	harness.module.session.delete_profile(PLAYER_NAME)
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	harness.arrive()
	harness.speak_until(TALKING)
	for ii in TICK_LIMIT:
		if harness.clip_keys() == song:
			break
		harness.speak_step()
	runner.assert_true(harness.clip_keys() == song and harness.screen().state == TALKING, "the song follows the question by itself")

func _test_wrong(runner: Node, harness: Harness) -> void:
	var vanish = str(harness.table().vanish_sound)
	for is_cut in [false, true]:
		harness.wait()
		var game = harness.game()
		var figure = harness.wrong()
		var point = harness.figure_point(figure)
		harness.click_at(point)
		var screen = harness.screen()
		runner.assert_true(screen.state == ANSWERING and harness.clip_keys().size() == 4 and not game.board.removed[figure], "four clips for a wrong figure")
		if is_cut:
			harness.click_at(HAND_POINT)
			runner.assert_true(screen.state == TALKING, "the press that cuts it acts")
		else:
			harness.speak_until(WAITING)
		harness.step()
		runner.assert_true(game.board.removed[figure] and harness.playing_keys().has(vanish) and game.board.figures[figure].drawn_cels.is_empty(), "then the figure is gone")
		harness.speak_until(WAITING)
		harness.click_at(point)
		runner.assert_true(screen.state != ANSWERING or game.board.figure_at(point) != figure, "it no longer answers")
		runner.assert_true(harness.module.session.solved(PLACE_NAME) == 0, "the counter stays")

func _test_right(runner: Node, harness: Harness) -> void:
	harness.wait()
	harness.click_figure(harness.wanted())
	runner.assert_true(harness.screen().state == ANSWERING and harness.module.session.solved(PLACE_NAME) == 1, "the counter goes up as the speech starts")
	var loaded = RrfSession.load_from(SAVE_DIRECTORY, harness.module.words().progress_clock())
	loaded.sign_in(PLAYER_NAME)
	runner.assert_true(loaded.solved(PLACE_NAME) == 1, "and is saved")
	runner.assert_true(harness.speak_until(SOLVING), "the ending follows the voice")

func _test_right_cuts(runner: Node, harness: Harness) -> void:
	for index in 5:
		harness.wait()
		harness.click_figure(harness.wanted())
		var cut = harness.cuts()[index]
		cut[1].call()
		var screen = harness.screen()
		runner.assert_true(screen != null and screen.state == SOLVING and harness.module.current_screen == SCREEN_NAME and harness.module.flow.overlays().is_empty(), cut[0] + " cuts the voice and starts the hand")
