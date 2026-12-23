extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrf_week_days/"
const PACK_PATH = "res://retail/rrf.tlczip"
const SEED = 11
const PLAYER_NAME = "Amy"
const SCREEN_NAME = "week_days"
const TICK_LIMIT = 800
const IDLE_TICKS = 500
const CHANGE_TICKS = 2
const WILDLIFE_TICKS = 90
const HOP_FRAMES = [7, 17, 26, 36, 45, 55, 64]
const EMPTY_POINT = Vector2i(250, 40)
const EXIT_POINT = Vector2i(80, 420)
const GREETING = RrfOutsideScreen.State.GREETING
const WAITING = RrfOutsideScreen.State.WAITING
const TALKING = RrfOutsideScreen.State.TALKING
const SOLVING = RrfOutsideScreen.State.SOLVING
const FAREWELL = RrfOutsideScreen.State.FAREWELL
const OVERLAY = RrfOutsideScreen.State.OVERLAY
const LOCKED = RrfOutsideScreen.State.LOCKED

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrfOutsideScreen:
		return module.flow.base_screen() as RrfOutsideScreen

	func game() -> RrfWeekDaysGame:
		return screen().game

	func table() -> Dictionary:
		return module.words().table(RrfAssets.TABLE_WEEK_DAYS)

	func arrive() -> void:
		module.replace_screen("hub")
		step(CHANGE_TICKS)
		module.replace_screen(SCREEN_NAME)
		step()

	func wait() -> void:
		module.session.clear_first_visit(SCREEN_NAME)
		arrive()
		press(KEY_SPACE)

	func speak_step() -> void:
		finish_voices([screen().loop_handle])
		step()

	func settle() -> bool:
		for ii in TICK_LIMIT:
			if screen().state == RrfOutsideScreen.State.WAITING:
				return true
			speak_step()
		return false

	func playing_keys() -> Array:
		return host.sound_pool._voices.filter(func(voice): return voice != null).map(func(voice): return voice.key)

	func clip_keys() -> Array:
		return screen().talk.lines.map(func(line): return str(line.clip))

	func point_of(day: int) -> Vector2i:
		return game().board.hit_box(day).get_center()

	func click_day(day: int) -> void:
		click(Vector2(point_of(day)))

	func click_spot(spot_name: String) -> void:
		click(Vector2(screen().hotspots.spot_rect(spot_name).get_center()))

	func days() -> Array:
		var missing = game().rules.missing_days().filter(func(day): return not game().rules.is_placed(day))
		missing.sort()
		return missing

	func arrive_turtle() -> int:
		for ii in TICK_LIMIT:
			if screen().state != RrfOutsideScreen.State.LOCKED:
				return ii
			step()
		return TICK_LIMIT

	func solve() -> void:
		while not days().is_empty():
			click_day(days()[0])
			arrive_turtle()

	func ctrl_p() -> void:
		var chord = EngineTestSupport.key_press(KEY_P)
		chord.ctrl_pressed = true
		module.flow.handle_input(chord)
		step(CHANGE_TICKS)

	func go_to(screen_name: String) -> bool:
		for ii in TICK_LIMIT:
			if module.current_screen == screen_name:
				return true
			step()
		return false

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	for test_name in [
		"_test_door", "_test_first_visit", "_test_greetings", "_test_board_picture", "_test_wrong", "_test_right", "_test_water",
		"_test_solving", "_test_skip", "_test_regions", "_test_hints", "_test_exit", "_test_wildlife", "_test_board",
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

func _reloaded(harness: Harness) -> RrfSession:
	var session = RrfSession.load_from(SAVE_DIRECTORY, harness.module.session.clock_table)
	session.sign_in(PLAYER_NAME)
	return session

func _test_door(runner: Node, harness: Harness) -> void:
	harness.module.session.clear_first_visit("hub")
	harness.module.replace_screen("hub")
	harness.step(CHANGE_TICKS)
	harness.press(KEY_SPACE)
	harness.click(Vector2(harness.module.flow.base_screen().hotspots.spot_rect("store").get_center()))
	for ii in TICK_LIMIT:
		if harness.module.current_screen == SCREEN_NAME:
			break
		if harness.module.current_screen == "travel":
			harness.host.movie_player.player.finished.emit()
		harness.finish_voices()
		harness.step()
	harness.step()
	runner.assert_true(harness.screen() != null and harness.screen().state == GREETING, "the store door leads to the outside screen")
	runner.assert_true(harness.playing_keys().has(RrfAssets.WEEK_DAYS_LOOP_SOUND), "the river loops " + str(harness.playing_keys()))

func _test_first_visit(runner: Node, harness: Harness) -> void:
	harness.arrive()
	var screen = harness.screen()
	var expected: Array = harness.table().first_visit.map(func(line): return str(line.clip))
	runner.assert_true(screen.is_first_greeting and harness.clip_keys() == expected and expected.size() == 5, "the walk in and four lines")
	for day in harness.days():
		harness.click_day(day)
	harness.click_spot("exit")
	harness.press(KEY_SPACE)
	harness.ctrl_p()
	runner.assert_true(screen.state == GREETING and harness.module.flow.overlays().is_empty() and harness.module.current_screen == SCREEN_NAME, "the first greeting is locked")
	for ii in TICK_LIMIT:
		if screen.state != GREETING:
			break
		harness.speak_step()
	runner.assert_true(screen.state == TALKING and harness.clip_keys() == ["14442"], "the song starts by itself")
	runner.assert_true(not _reloaded(harness).is_first_visit(SCREEN_NAME), "the cleared flag is saved")
	var day = harness.days()[0]
	harness.click_day(day)
	runner.assert_true(screen.state == LOCKED and not screen.talk.is_speaking(), "a turtle press cuts the song and acts")

func _test_greetings(runner: Node, harness: Harness) -> void:
	harness.module.session.clear_first_visit(SCREEN_NAME)
	var said: Array = []
	for ii in 3:
		harness.arrive()
		said.append(harness.table().greetings.find(harness.screen().talk.lines))
	runner.assert_true(not said.has(-1) and said[0] != said[1] and said[2] == said[0], "the two greetings alternate " + str(said))
	var day = harness.days()[1]
	harness.click_day(day)
	var rabbit: RrfCharacter = harness.screen().talk.characters.rabbit
	runner.assert_true(harness.screen().state == TALKING and harness.game().rules.is_under(day), "a press cuts the greeting and acts")
	runner.assert_true(rabbit.pose == 0, "the rabbit stands at rest")

func _test_board_picture(runner: Node, harness: Harness) -> void:
	for solved in [0, 2]:
		for ii in solved:
			harness.module.session.count_solved("store")
		harness.wait()
		var board = harness.game().board
		var missing: Array = harness.days()
		runner.assert_true(missing.size() == (2 if solved == 0 else 3), str(solved) + " solved leaves its count of turtles out")
		for day in 7:
			var shown: Dictionary = board.shown[day]
			var waits = missing.has(day)
			var position = board.spot_position(day) if waits else board.place_position(day)
			runner.assert_true(shown.sheet == RrfAssets.WEEK_DAYS_RESTING_SHEETS[day] and shown.frame == (0 if waits else 3) and shown.position == position, "turtle " + str(day) + " " + str(shown))
		runner.assert_true(harness.screen().talk.characters.singer.shown_frames[0] == 2, "the birds hold their first part")

func _test_wrong(runner: Node, harness: Harness) -> void:
	harness.wait()
	var day = harness.days()[1]
	var point = harness.point_of(day)
	harness.host.sound_pool.stop_all()
	harness.click_day(day)
	var keys = harness.playing_keys()
	runner.assert_true(keys.has("14550") and keys.has("14551"), "the press and the splash sound " + str(keys))
	var variants: Array = harness.table().wrong[day]
	runner.assert_true(harness.screen().talk.lines in variants and harness.clip_keys().size() == 2, "two lines for its day")
	runner.assert_true(not harness.game().water.waiting_rings[day].is_active(), "its ring is gone")
	var dive: String = RrfAssets.WEEK_DAYS_DIVING_SHEETS[day]
	harness.step(10)
	runner.assert_true(harness.game().board.shown[day].sheet == dive and harness.game().board.actors[day].drawn_cels.is_empty(), "it dives to an empty frame")
	runner.assert_true(harness.settle() and harness.screen().cursor_at(point) == RrfAssets.CursorNumber.ARROW, "it stays under after the lines")
	harness.host.sound_pool.stop_all()
	harness.click_day(day)
	runner.assert_true(harness.playing_keys().is_empty() and harness.screen().state == WAITING, "a press on it does nothing")

func _test_right(runner: Node, harness: Harness) -> void:
	harness.wait()
	var days = harness.days()
	harness.click_day(days[1])
	harness.settle()
	harness.host.sound_pool.stop_all()
	harness.click_day(days[0])
	var screen = harness.screen()
	runner.assert_true(harness.playing_keys() == ["14550"] and screen.state == LOCKED, "the right turtle sounds and input locks")
	harness.click_day(days[1])
	harness.click_spot("exit")
	harness.press(KEY_SPACE)
	harness.press(KEY_ESCAPE)
	harness.ctrl_p()
	harness.module.handle_back()
	runner.assert_true(screen.state == LOCKED and harness.module.flow.overlays().is_empty() and harness.module.current_screen == SCREEN_NAME, "everything is lost while it swims")
	var ticks = harness.arrive_turtle()
	runner.assert_true(ticks > 25 and ticks < 45 and screen.state == WAITING, "it arrives " + str(ticks))
	var board = harness.game().board
	runner.assert_true(board.shown[days[0]].position == board.place_position(days[0]) and board.shown[days[0]].frame == 3, "it rests in its place with its head in")
	runner.assert_true(board.shown[days[1]].sheet == RrfAssets.WEEK_DAYS_RESTING_SHEETS[days[1]] and harness.game().rules.can_press(days[1]), "the sunk turtle is up again")
	runner.assert_true(harness.game().water.waiting_rings[days[1]].is_active(), "its ring is back")

func _test_water(runner: Node, harness: Harness) -> void:
	harness.wait()
	var water = harness.game().water
	var board = harness.game().board
	var days = harness.days()
	var at_next = func(): return water.place_rings.all(func(ring): return ring.base_position == board.place_position(harness.game().rules.next_day())) and water.bubbles.base_position == board.place_position(harness.game().rules.next_day())
	runner.assert_true(at_next.call() and harness.game().rules.next_day() == days[0], "the rings and bubbles mark the next place")
	var frames = [water.counter, water.bubble_frame]
	harness.step(5)
	runner.assert_true(water.counter == (frames[0] + 4) % 6 and water.bubble_frame == (frames[1] + 4) % 24, "a water step takes 125 ms")
	harness.click_day(days[0])
	harness.arrive_turtle()
	runner.assert_true(at_next.call() and harness.game().rules.next_day() == days[1], "they move on")

func _test_solving(runner: Node, harness: Harness) -> void:
	harness.wait()
	harness.solve()
	var screen = harness.screen()
	var game = harness.game()
	runner.assert_true(screen.state == SOLVING and harness.module.session.solved("store") == 1 and _reloaded(harness).solved("store") == 1, "the solve counts as the speech starts")
	runner.assert_true(not game.water.bubbles.is_active() and game.water.place_rings.all(func(ring): return not ring.is_active()), "no rings at a complete week")
	var said: Array = []
	var starts: Array = []
	var seen: Array = []
	for ii in TICK_LIMIT:
		if harness.module.current_screen != SCREEN_NAME:
			break
		if game.hop == null or game.hop.frame == 0:
			for voice in harness.playing_keys():
				if voice in ["11000", "11001"] and not said.has(voice):
					said.append(voice)
			harness.speak_step()
			continue
		for queue in game.hop.day_queues:
			for item in queue._items.filter(func(item): return not seen.has(item)):
				seen.append(item)
				starts.append([game.hop.frame - 1, item.clip.sound_key])
		harness.step()
	runner.assert_true(said == ["11000", "11001"], "two lines of praise " + str(said))
	var expected: Array = range(7).map(func(day): return [HOP_FRAMES[day], str(11043 + day)])
	runner.assert_true(starts == expected, "the hop names the seven days " + str(starts))
	runner.assert_true(harness.module.current_screen == "store" and harness.module.flow.base_screen() is RrfInsideScreen, "the store follows")

func _test_skip(runner: Node, harness: Harness) -> void:
	for during_hop in [false, true]:
		harness.wait()
		harness.solve()
		var game = harness.game()
		if during_hop:
			for ii in TICK_LIMIT:
				if game.hop.frame > 10:
					break
				harness.speak_step()
		harness.press(KEY_SPACE)
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.module.current_screen == "store", "one press reaches the store")

func _test_regions(runner: Node, harness: Harness) -> void:
	harness.wait()
	var screen = harness.screen()
	for expected in [[Vector2i(580, 200), "turtle", 3], [Vector2i(30, 250), "rabbit", 3], [Vector2i(500, 50), "birds", 3], [EXIT_POINT, "exit", 10], [EMPTY_POINT, "background", 2]]:
		runner.assert_true(screen.hotspots.spot_at(Vector2(expected[0])) == expected[1] and screen.cursor_at(expected[0]) == expected[2], str(expected[0]) + " is " + expected[1])
	var board = harness.game().board
	var day = harness.days()[0]
	runner.assert_true(screen.cursor_at(harness.point_of(day)) == 3, "a waiting turtle points")
	var empty_place = harness.point_of(day) - board.spot_position(day) + board.place_position(day)
	harness.host.sound_pool.stop_all()
	harness.click(Vector2(empty_place))
	runner.assert_true(screen.state == WAITING and harness.playing_keys().is_empty(), "the empty place does nothing")
	harness.click_spot("rabbit")
	runner.assert_true(harness.clip_keys() == ["11042"], "the rabbit's line")
	harness.click_spot("birds")
	runner.assert_true(harness.clip_keys() == ["14442"], "the song")

func _test_hints(runner: Node, harness: Harness) -> void:
	harness.wait()
	var screen = harness.screen()
	harness.click_spot("turtle")
	runner.assert_true(harness.clip_keys() == ["11010"], "the turtle's hint")
	harness.settle()
	screen.restart_idle()
	screen.talk.lines = []
	harness.step(IDLE_TICKS - 2)
	runner.assert_true(screen.state == WAITING, "not idle yet")
	harness.step(2)
	runner.assert_true(screen.state == TALKING and harness.clip_keys() == ["11010"], "idle gives the hint")

func _test_exit(runner: Node, harness: Harness) -> void:
	harness.wait()
	harness.click_day(harness.days()[1])
	harness.settle()
	harness.click(Vector2(EXIT_POINT))
	var screen = harness.screen()
	runner.assert_true(screen.state == FAREWELL and harness.clip_keys() == ["2044"], "the rabbit walks off")
	var rabbit: RrfCharacter = screen.talk.characters.rabbit
	for ii in TICK_LIMIT:
		if not screen.talk.is_speaking():
			break
		harness.speak_step()
	runner.assert_true(rabbit.pose == RrfCharacter.NO_POSE and harness.module.current_screen == SCREEN_NAME, "he is hidden before the change")
	runner.assert_true(harness.go_to("travel") and harness.module.trip.destination == "hub", "then the hub with its movie")
	harness.wait()
	runner.assert_true(range(2).all(func(index): return harness.game().rules.can_press(harness.days()[index])), "nothing of the round is kept")
	harness.click(Vector2(EXIT_POINT))
	harness.press(KEY_SPACE)
	runner.assert_true(harness.go_to("travel"), "a press cuts the walk")

func _test_wildlife(runner: Node, harness: Harness) -> void:
	harness.arrive()
	var sounds: Array = harness.table().wildlife_sounds.map(func(key): return str(key))
	var heard = func(): return harness.playing_keys().any(func(key): return sounds.has(key))
	harness.step()
	runner.assert_true(heard.call(), "a wildlife sound plays at once")
	harness.host.sound_pool.stop_all()
	var ticks = 0
	while ticks < WILDLIFE_TICKS and not heard.call():
		harness.step()
		ticks += 1
	runner.assert_true(heard.call() and ticks >= 38, "the next follows " + str(ticks))

func _test_board(runner: Node, harness: Harness) -> void:
	harness.wait()
	harness.ctrl_p()
	runner.assert_true(harness.screen().state == OVERLAY and harness.module.flow.top_screen() is RrfOptionsBoard and not harness.playing_keys().has("14552"), "the board opens and the river stops")
	harness.module.close_overlay_and_resume()
	harness.step()
	runner.assert_true(harness.screen().state == WAITING and harness.playing_keys().has("14552"), "the river starts again")
