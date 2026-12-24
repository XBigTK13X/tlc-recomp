extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrf_finale/"
const PACK_PATH = "res://retail/rrf.tlczip"
const PLAYER_NAME = "Amy"
const FINAL_HOUR = 12
const SEED = 7
const TICK_LIMIT = 1500
const BACKGROUND_POINT = Vector2(600, 450)
const State = RrfFinaleRules.State
const Region = RrfFinaleRules.Region

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule
	var played: Array = []
	var film_frame = 0

	func _module() -> TlcShellModule:
		return module

	func finale() -> RrfFinaleScreen:
		return module.flow.base_screen() as RrfFinaleScreen

	func box() -> RrfQuestionBox:
		return module.flow.top_screen() as RrfQuestionBox

	func hurry(count: int = 1) -> void:
		for ii in count:
			finish_voices()
			step()

	func until(condition: Callable) -> bool:
		for ii in TICK_LIMIT:
			if condition.call():
				return true
			hurry()
		return false

	func until_state(state: int) -> bool:
		return until(func(): return finale().state == state)

	func complete(rounds_short: int = 0, hour: int = FINAL_HOUR) -> void:
		var total = int(module.session.clock_table.total_rounds) - rounds_short
		for rule in module.session.clock_table.activities:
			for ii in int(rule.rounds):
				if module.session.total_rounds() < total:
					module.session.count_round(rule.activity)
		module.session.mark_hour_shown(hour)

	func enter_finale(is_first_visit: bool) -> RrfFinaleScreen:
		complete()
		if not is_first_visit:
			module.session.clear_first_visit("finale")
		module.replace_screen("finale")
		step()
		var screen = finale()
		screen.film.seconds = func(): return film_frame / float(RrfFinaleFilm.FRAMES_PER_SECOND)
		host.use_sound_pool().finished.connect(func(_handle, key): played.append(key))
		return screen

	func enter_waiting() -> RrfFinaleScreen:
		var screen = enter_finale(false)
		click(BACKGROUND_POINT)
		step()
		played.clear()
		return screen

	func point(region: int) -> Vector2:
		return Vector2(RrfAssets.FINALE_REGIONS[region].get_center())

	func press_region(region: int) -> void:
		click(point(region) if region != Region.BACKGROUND else BACKGROUND_POINT)

	func hover(spot: Vector2) -> void:
		var motion = InputEventMouseMotion.new()
		motion.position = spot
		module.flow.handle_input(motion)

	func finish_film() -> void:
		host.movie_player.player.finished.emit()

	func count_of(key: String) -> int:
		return played.count(key)

	func only(keys: Array) -> Array:
		return played.filter(func(key): return keys.has(key))

func run(runner: Node) -> void:
	_test_rules(runner)
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	for test_name in [
		"_test_triggers", "_test_start_and_opening", "_test_cut_opening", "_test_films", "_test_film_stages", "_test_singer_and_rabbit",
		"_test_reminders_and_blinks", "_test_hover", "_test_cord", "_test_back", "_test_replay", "_test_leaving",
	]:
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

func _test_rules(runner: Node) -> void:
	var rules = RrfFinaleRules.new()
	var top = ["tfb1", "tfb2", "tfb3", "tfb1"].map(func(_name): return rules.next_movie("top").get_file())
	var low = range(3).map(func(_index): return rules.next_movie("low").get_file())
	var middle = range(4).map(func(_index): return rules.next_movie("middle").get_file())
	runner.assert_true(top == ["tfb1", "tfb2", "tfb3", "tfb1"] and low == ["tfmat1", "tfmat2", "tfmat1"] and middle == ["foj2", "foj6", "toj3", "foj2"] and rules.next_movie("top").get_file() == "tfb2", "each figure goes round its own films")
	runner.assert_true(not RrfFinaleRules.curtain_must_close(344, 374) and RrfFinaleRules.curtain_must_close(345, 374), "the curtain closes near the end")
	runner.assert_true(RrfFinaleRules.film_may_stop(334, 374, false) and not RrfFinaleRules.film_may_stop(335, 374, false) and RrfFinaleRules.film_may_stop(373, 374, true), "a film cut late runs out")
	var random = RandomNumberGenerator.new()
	random.seed = SEED
	var appearances = [[], [], []]
	for tick in range(1, 400):
		for figure in rules.step_blinks(random):
			appearances[figure].append(tick)
	runner.assert_true(appearances[0][0] == 30 and appearances[1][0] == 80 and appearances[2][0] == 50, "blinks start at their own ticks")
	var gaps: Array = []
	for ticks in appearances:
		for ii in range(1, ticks.size()):
			gaps.append(ticks[ii] - ticks[ii - 1])
	runner.assert_true(gaps.min() >= 11 and gaps.max() <= 70, "later blinks come 11 to 70 ticks apart, got " + str([gaps.min(), gaps.max()]))

func _test_triggers(runner: Node, harness: Harness) -> void:
	for unfinished in [[1, FINAL_HOUR], [0, FINAL_HOUR - 1]]:
		harness.module.session.delete_profile(PLAYER_NAME)
		harness.module.session.create_profile(PLAYER_NAME)
		harness.module.session.sign_in(PLAYER_NAME)
		harness.complete(unfinished[0], unfinished[1])
		runner.assert_true(not harness.module.session.is_finished(), "not finished with " + str(unfinished))
	harness.complete()
	harness.module.replace_screen("sign_in")
	harness.step()
	harness.module.flow.base_screen()._sign_in(PLAYER_NAME)
	harness.step()
	runner.assert_true(harness.finale() != null, "a finished player signs in to the finale")

func _test_start_and_opening(runner: Node, harness: Harness) -> void:
	var screen = harness.enter_finale(true)
	var rabbit_shown = screen.talk.rabbit.shown_frames.any(func(frame): return frame != RrfCharacter.HIDDEN_FRAME)
	runner.assert_true(harness.module.stage.palette_key == RrfAssets.FINALE_PALETTE and harness.module.stage.background_key == RrfAssets.FINALE_BACKGROUND, "the finale shows its picture")
	runner.assert_true(screen.scene.curtain.is_active() and screen.scene.cord.is_active() and not screen.scene.figures[0].is_active() and not screen.scene.figures[1].is_active() and not rabbit_shown, "the curtain and cord show before the figures and the rabbit")
	for region in Region.values():
		harness.press_region(region)
	harness.press(KEY_A)
	harness.press(KEY_SPACE)
	runner.assert_true(screen.state == State.OPENING and harness.box() == null, "the first opening cannot be cut")
	runner.assert_true(harness.until_state(State.WAITING), "the opening ends by itself")
	var effects = ["891", "844", "845", "840", "870", "878", "865", "892", "893", "866", "867", "868", "869"]
	var expected = ["891", "844", "845", "840", "870", "878", "865", "866", "867", "868", "869"]
	runner.assert_true(harness.only(effects) == expected, "the opening plays its clips in order, got " + str(harness.only(effects)))
	runner.assert_true(harness.count_of("853") == 1 and not harness.module.session.is_first_visit("finale"), "the singer opens and the flag is cleared")
	harness.module.session.sign_in(PLAYER_NAME)
	runner.assert_true(not harness.module.session.is_first_visit("finale"), "the flag is saved")

func _test_cut_opening(runner: Node, harness: Harness) -> void:
	var screen = harness.enter_finale(false)
	harness.step(3)
	harness.press_region(Region.TOP)
	runner.assert_true(screen.state == State.WAITING and not screen.talk.main.is_busy() and harness.count_of("853") == 1, "a press cuts a later opening and starts no film")
	runner.assert_true(screen.scene.figures.all(func(figure): return figure.is_active()), "the figures appear at once")
	harness.hurry(2)
	runner.assert_true(harness.count_of("854") >= 1 and RrfAssets.FINALE_SONG_SOUNDS.all(func(key): return harness.count_of(key) == 0), "the singer repeats the waiting song")

func _test_films(runner: Node, harness: Harness) -> void:
	var screen = harness.enter_waiting()
	harness.press_region(Region.TOP)
	runner.assert_true(screen.state == State.FIGURES_LEAVE and screen.film.player == null, "the figures leave before the film")
	harness.press_region(Region.CORD)
	runner.assert_true(screen.state == State.FIGURES_LEAVE, "presses wait while the figures leave")
	runner.assert_true(harness.until_state(State.CURTAIN_OPENS), "the curtain opens")
	runner.assert_true(harness.only(["891", "892", "893"]) == ["892", "893", "891"], "the figures leave top, middle, low")
	runner.assert_true(screen.film.movie_key.get_file() == "tfb1" and harness.module.host.sound_pool.playing_handles().is_empty(), "the film starts in silence")
	runner.assert_true(screen.talk.singer.pose == RrfCharacter.NO_POSE and screen.talk.audience.pose == RrfCharacter.NO_POSE and screen.talk.rabbit.pose == 0, "the listeners hide under the film")
	harness.press_region(Region.TOP)
	runner.assert_true(screen.state == State.CURTAIN_OPENS, "presses are thrown away while the curtain opens")
	runner.assert_true(harness.until_state(State.FILM) and not screen.scene.curtain.is_active(), "the curtain is gone during the film")
	harness.press(KEY_A)
	runner.assert_true(screen.state == State.FILM, "a key does not close the curtain")
	harness.press_region(Region.BACKGROUND)
	runner.assert_true(screen.state == State.CURTAIN_CLOSES, "a press closes the curtain")
	harness.press_region(Region.TOP)
	runner.assert_true(harness.until_state(State.FIGURES_COME), "a film cut early stops once the curtain is shut")
	runner.assert_true(screen.film.player == null and screen.scene.curtain.is_active() and screen.talk.singer.pose == 0 and screen.talk.song.is_busy(), "the stage returns with a song")
	harness.press_region(Region.TOP)
	runner.assert_true(screen.state == State.FIGURES_COME and harness.until_state(State.WAITING), "the figures come back and wait")
	runner.assert_true(screen.scene.figures.all(func(figure): return figure.is_active()) and RrfAssets.FINALE_SONG_SOUNDS.any(func(key): return harness.count_of(key) > 0), "a song of the three follows the film")

func _test_film_stages(runner: Node, harness: Harness) -> void:
	var screen = harness.enter_waiting()
	harness.press_region(Region.LOW)
	runner.assert_true(harness.until_state(State.FILM) and screen.film.movie_key.get_file() == "tfmat1", "the low figure shows its film")
	harness.film_frame = screen.film.frame_count() - 29
	harness.hurry()
	runner.assert_true(screen.state == State.CURTAIN_CLOSES, "the curtain closes by itself")
	harness.hurry(40)
	runner.assert_true(screen.state == State.CURTAIN_CLOSES and screen.film.player != null and screen.scene.curtain.is_active(), "a film in its last seconds runs out behind the curtain")
	harness.finish_film()
	harness.hurry()
	runner.assert_true(screen.state == State.FIGURES_COME and screen.film.player == null, "the end of the film opens the stage")

func _test_singer_and_rabbit(runner: Node, harness: Harness) -> void:
	var screen = harness.enter_waiting()
	for ii in 3:
		harness.press_region(Region.SINGER)
		harness.until(func(): return not screen.talk.song.is_busy())
	var songs = harness.only(RrfAssets.FINALE_SONG_SOUNDS)
	songs.sort()
	runner.assert_true(songs == RrfAssets.FINALE_SONG_SOUNDS and screen.state == State.WAITING, "three presses sing all three songs, got " + str(songs))
	harness.played.clear()
	harness.press_region(Region.RABBIT)
	runner.assert_true(screen.state == State.TALKING, "the rabbit talks")
	harness.step()
	harness.press_region(Region.RABBIT)
	harness.until_state(State.WAITING)
	runner.assert_true(harness.only(RrfAssets.FINALE_REGION_SOUNDS) == ["861", "861", "862", "863"], "a second press starts again, got " + str(harness.only(RrfAssets.FINALE_REGION_SOUNDS)))
	harness.press_region(Region.RABBIT)
	harness.press_region(Region.BACKGROUND)
	harness.step()
	runner.assert_true(screen.state == State.WAITING and not screen.talk.main.is_busy(), "a background press ends the lines")
	var chord = EngineTestSupport.key_press(KEY_P)
	chord.ctrl_pressed = true
	harness.module.flow.handle_input(chord)
	harness.step()
	runner.assert_true(harness.module.flow.top_screen() == screen, "there is no options board")

func _test_reminders_and_blinks(runner: Node, harness: Harness) -> void:
	var screen = harness.enter_waiting()
	harness.hover(BACKGROUND_POINT)
	harness.step(200)
	harness.press_region(Region.SINGER)
	harness.step(RrfFinaleRules.REMINDER_TICKS - 202)
	runner.assert_true(not screen.talk.main.is_busy(), "no reminder before 25 seconds")
	harness.step(4)
	runner.assert_true(screen.talk.main.is_busy(), "a song does not delay the reminder")
	var reminders = ["871", "872", "876", "877"]
	for ii in 4:
		harness.until(func(): return not screen.talk.main.is_busy())
		harness.until(func(): return screen.talk.main.is_busy())
	harness.until(func(): return not screen.talk.main.is_busy())
	runner.assert_true(harness.only(reminders) == ["876", "871", "872", "877", "877", "876"], "the reminders go round, got " + str(harness.only(reminders)))

func _test_hover(runner: Node, harness: Harness) -> void:
	var screen = harness.enter_waiting()
	var regions = [Region.TOP, Region.MIDDLE, Region.LOW]
	for ii in regions.size():
		harness.hover(harness.point(regions[ii]))
		runner.assert_true(screen.scene.figures[ii].sheet.key == RrfAssets.FINALE_FIGURES[ii].hover and harness.module.cursors.current_name == str(RrfAssets.CursorNumber.POINTING), "a pointed figure shows its hover picture")
		harness.hover(BACKGROUND_POINT)
		runner.assert_true(screen.scene.figures[ii].sheet.key == RrfAssets.FINALE_FIGURES[ii].leaving and harness.module.cursors.current_name == str(RrfAssets.CursorNumber.ARROW), "and rests again")
	harness.played.clear()
	harness.hover(harness.point(Region.CORD))
	harness.hurry(3)
	harness.hover(harness.point(Region.CORD))
	harness.hover(BACKGROUND_POINT)
	harness.hurry(20)
	runner.assert_true(harness.count_of("888") == 1 and harness.count_of("890") == 1, "the cord sounds once each way")

func _test_cord(runner: Node, harness: Harness) -> void:
	var screen = harness.enter_waiting()
	harness.press_region(Region.CORD)
	runner.assert_true(screen.state == State.CORD_PULLED and harness.box() == null, "the cord is pulled first")
	harness.press_region(Region.BACKGROUND)
	harness.step()
	runner.assert_true(harness.box() != null and harness.module.is_asking(), "a press shortens the pull")
	harness.press(KEY_N)
	harness.hurry(3)
	runner.assert_true(harness.box() == null and screen.state == State.WAITING and screen.talk.song.is_busy() and harness.module.session.total_rounds() > 0, "no returns to waiting")
	harness.played.clear()
	harness.press_region(Region.CORD)
	runner.assert_true(harness.until(func(): return harness.box() != null), "the pull ends in the question")
	harness.press(KEY_Y)
	runner.assert_true(harness.until(func(): return harness.box() == null) and screen.state == State.FAREWELL and harness.exit_count == 0, "yes starts the farewell")
	harness.press_region(Region.BACKGROUND)
	harness.press(KEY_A)
	runner.assert_true(harness.until(func(): return screen.film.player != null), "the farewell film follows the lines")
	runner.assert_true(harness.only(["889", "880", "881"]) == ["889", "880", "881"] and screen.film.movie_key == RrfAssets.FINALE_FAREWELL_MOVIE and screen.actors().is_empty(), "the film plays alone after both lines")
	harness.press_region(Region.BACKGROUND)
	runner.assert_true(harness.host.movie_player.is_playing(), "the farewell film cannot be cut")
	harness.finish_film()
	harness.step(3)
	runner.assert_true(harness.exit_count == 1, "the game ends once")

func _test_back(runner: Node, harness: Harness) -> void:
	var screen = harness.enter_finale(true)
	harness.module.handle_back()
	harness.step()
	runner.assert_true(harness.box() != null, "back asks during the first opening")
	harness.press(KEY_N)
	harness.hurry(3)
	runner.assert_true(screen.state == State.WAITING and screen.talk.main.is_busy() and harness.module.session.is_first_visit("finale"), "no keeps the flag and the rest of the opening")
	harness.press_region(Region.BACKGROUND)
	harness.module.handle_back()
	runner.assert_true(screen.state == State.CORD_PULLED, "back pulls the cord")
	harness.module.handle_back()
	harness.step()
	harness.press(KEY_N)
	harness.hurry(3)
	harness.press_region(Region.TOP)
	harness.module.handle_back()
	runner.assert_true(screen.state == State.FIGURES_LEAVE, "back does nothing while things move")
	harness.until_state(State.FILM)
	harness.press(KEY_ESCAPE)
	runner.assert_true(screen.state == State.CURTAIN_CLOSES, "back closes the curtain")
	harness.until_state(State.WAITING)
	harness.module.handle_back()
	harness.until(func(): return harness.box() != null)
	harness.press(KEY_Y)
	harness.until(func(): return harness.box() == null)
	harness.module.handle_back()
	harness.step(2)
	runner.assert_true(harness.exit_count == 1, "back leaves during the farewell")

func _test_replay(runner: Node, harness: Harness) -> void:
	harness.complete()
	var before = harness.module.session.record().duplicate(true)
	harness.enter_finale(true)
	harness.module.handle_back()
	harness.step()
	harness.press(KEY_Y)
	harness.until(func(): return harness.exit_count > 0)
	var screen = harness.finale()
	runner.assert_true(harness.exit_count == 1 and screen.state == State.OPENING and harness.count_of("880") == 0 and screen.film.player == null, "yes to the first opening leaves at once")
	runner.assert_true(harness.module.session.record() == before and harness.module.session.is_finished(), "nothing is reset")

func _test_leaving(runner: Node, harness: Harness) -> void:
	var screen = harness.enter_waiting()
	harness.press_region(Region.MIDDLE)
	harness.until_state(State.FILM)
	var player = harness.host.movie_player
	harness.module.replace_screen("hub")
	harness.step()
	runner.assert_true(not is_instance_valid(screen) and not player.is_playing() and not player.visible and player.finished.get_connections().is_empty(), "leaving releases the film")
