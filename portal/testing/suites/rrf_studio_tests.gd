extends "res://testing/suites/rrf_treehouse_tests.gd"

const STUDIO_DIRECTORY = "user://test_rrf_studio/"
const ARRIVAL_ORIGIN = "feelings"
const FIRST_ACTIVITY = "missing_notes"
const SECOND_ACTIVITY = "picture_painting"
const POINTED_ENTRIES = 2
const BOTH_STEPS_POINT = Vector2i(60, 120)
const SECOND_POINT = Vector2i(600, 50)
const AWAY_POINT = Vector2i(320, 440)
const ENTRY_LIMIT = 80
const IDLE_TOLERANCE = 2
const BESIDE_LINE = 5

class StudioHarness:
	extends Harness

	func arrive(origin: String = ARRIVAL_ORIGIN) -> void:
		module.replace_screen(origin)
		step(CHANGE_TICKS)
		module.replace_screen("studio")
		step(CHANGE_TICKS - 1)

	func wait(origin: String = ARRIVAL_ORIGIN) -> void:
		arrive(origin)
		press(KEY_SPACE)

	func table() -> Dictionary:
		return module.words().table(RrfAssets.TABLE_STUDIO)

	func pierre() -> RrfCharacter:
		return screen().talk.characters.pierre

func test_names() -> Array:
	return [
		"_test_first_visit", "_test_variants", "_test_done", "_test_regions", "_test_activities", "_test_farewell",
		"_test_idle", "_test_music", "_test_timer", "_test_ambient_pictures", "_test_pointer_entries", "_test_back",
	]

func _open(runner: Node) -> Harness:
	ShellTestSupport.clear_directory(STUDIO_DIRECTORY)
	var harness = StudioHarness.new()
	harness.attach(runner, "rrf", ShellTestSupport.SharedPacks.open_path(PACK_PATH), STUDIO_DIRECTORY, RrfAssets.NATIVE_SIZE)
	harness.module = RrfModule.new()
	harness.start_module()
	harness.module.random_pick.random.seed = SEED
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	return harness

func _visited(harness: Harness) -> void:
	harness.module.session.clear_first_visit("studio")

func _fresh_profile(harness: Harness) -> void:
	harness.module.session.delete_profile(PLAYER_NAME)
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)

func _test_first_visit(runner: Node, harness: Harness) -> void:
	harness.arrive()
	var screen = harness.screen()
	var lines: Array = harness.table().first_visit
	var first_clip = harness.module.clips().clip(str(lines[0].clip))
	runner.assert_true(screen.is_first_greeting and harness.lines() == lines, "the first visit plays its lines in table order")
	runner.assert_true(harness.pierre().pose == 0 and harness.rabbit().pose == first_clip.track.pose_at(0), "Pierre starts in pose 0 and the rabbit with its first clip")
	for region in RrfAssets.STUDIO_REGIONS:
		harness.click_spot(region.spot)
	harness.press(KEY_SPACE)
	harness.ctrl_p()
	runner.assert_true(screen.state == GREETING and screen.is_first_greeting and harness.module.flow.overlays().is_empty() and harness.module.current_screen == "studio", "the first greeting is locked")
	harness.move_to(BOTH_STEPS_POINT)
	screen.ambient.attempt()
	harness.speak_step()
	runner.assert_true(screen.ambient.last_index == -1 and screen.ambient.entries.all(func(entry): return entry.is_waiting()), "no entry reacts")
	var beside_alone = 0
	var beside_heard = false
	for ii in SPEECH_TICK_LIMIT:
		if screen.state == WAITING:
			break
		if screen.talk.beside_queue.is_busy():
			beside_heard = true
			if not screen.talk.main_queue.is_busy():
				beside_alone += 1
		harness.speak_step()
	runner.assert_true(lines[BESIDE_LINE].beside and beside_heard and beside_alone <= 1, "the line beside runs with the next line")
	runner.assert_true(screen.state == WAITING and not harness.module.session.is_first_visit("studio"), "the greeting clears the flag")
	runner.assert_true(harness.pierre().pose == 0 and harness.rabbit().pose == 1, "both characters rest")
	var reloaded = RrfSession.load_from(STUDIO_DIRECTORY, harness.module.session.clock_table)
	reloaded.sign_in(PLAYER_NAME)
	runner.assert_true(not reloaded.is_first_visit("studio"), "the cleared flag is saved")

func _test_variants(runner: Node, harness: Harness) -> void:
	_visited(harness)
	for origin in [ARRIVAL_ORIGIN, FIRST_ACTIVITY, SECOND_ACTIVITY]:
		var from_outside = origin == ARRIVAL_ORIGIN
		var variants: Array = harness.table().arrivals if from_outside else harness.table().returns
		var said: Array = []
		harness.module.random_pick = RrfRandomPick.new()
		for ii in 4:
			harness.arrive(origin)
			said.append(variants.find(harness.lines()))
			if from_outside:
				var first_clip = harness.module.clips().clip(str(harness.lines()[0].clip))
				runner.assert_true(harness.lines()[0].speaker == "rabbit" and harness.rabbit().pose == first_clip.track.pose_at(0) and harness.pierre().pose == 0, "an arrival starts with the rabbit coming in")
			else:
				runner.assert_true(harness.rabbit().pose == 1, "a return finds the rabbit standing")
		runner.assert_true(not said.has(-1) and said.slice(0, 3).all(func(index): return said.slice(0, 3).count(index) == 1) and said[3] == said[0], origin + " cycles its three variants " + str(said))

func _test_done(runner: Node, harness: Harness) -> void:
	for counts in [[8, 4, true], [8, 3, false], [7, 4, false]]:
		_fresh_profile(harness)
		_visited(harness)
		for ii in counts[0]:
			harness.module.session.count_round(FIRST_ACTIVITY)
		for ii in counts[1]:
			harness.module.session.count_round(SECOND_ACTIVITY)
		harness.arrive()
		runner.assert_true((harness.lines() == harness.table().arrivals_done) == counts[2], str(counts) + " arrival")
		harness.arrive(SECOND_ACTIVITY)
		runner.assert_true((harness.lines() == harness.table().returns_done) == counts[2], str(counts) + " return")

func _test_regions(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.arrive()
	var screen = harness.screen()
	runner.assert_true(screen.cursor_at(Vector2i(100, 300)) == RrfAssets.CursorNumber.ARROW, "the arrow shows while anyone speaks")
	harness.press(KEY_SPACE)
	for expected in [[Vector2i(470, 150), "rabbit", 3], [Vector2i(220, 150), "pierre", 3], [Vector2i(180, 200), "pierre", 3], [Vector2i(300, 100), "second", 4], [Vector2i(199, 300), "first", 10], [Vector2i(200, 100), "second", 4], [Vector2i(199, 100), "first", 10], [Vector2i(400, 420), "exit", 7], [Vector2i(560, 200), "background", 2]]:
		runner.assert_true(screen.hotspots.spot_at(Vector2(expected[0])) == expected[1] and screen.cursor_at(expected[0]) == expected[2], str(expected))
	for character_name in ["pierre", "rabbit", "pierre"]:
		harness.click_spot(character_name)
		runner.assert_true(screen.state == TALKING and harness.lines() == harness.table().hints[character_name][0] and screen.cursor_at(Vector2i(100, 300)) == RrfAssets.CursorNumber.ARROW, character_name + " gives its hint")
		harness.settle()

func _test_activities(runner: Node, harness: Harness) -> void:
	_visited(harness)
	for target in [["first", FIRST_ACTIVITY], ["second", SECOND_ACTIVITY]]:
		harness.wait()
		harness.click_spot(target[0])
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.module.current_screen == target[1], target[1] + " opens at once")
		harness.arrive(target[1])
		harness.click_spot(target[0])
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.module.current_screen == target[1], "one click cuts the greeting and opens " + target[1])

func _test_farewell(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	harness.click_spot("exit")
	var screen = harness.screen()
	runner.assert_true(screen.state == FAREWELL and harness.lines() == harness.table().farewell, "the exit says farewell")
	for ii in SPEECH_TICK_LIMIT:
		if not screen.talk.is_speaking():
			break
		harness.speak_step()
	runner.assert_true(harness.module.current_screen == "studio" and harness.rabbit().pose == RrfCharacter.NO_POSE, "the rabbit is hidden for one tick")
	harness.step()
	harness.step(CHANGE_TICKS)
	var trip = harness.module.trip
	var expected = RrfTrip.homeward(harness.module.words().table(RrfAssets.TABLE_TRAVEL), "studio", false)
	runner.assert_true(harness.module.current_screen == "travel" and trip.destination == "hub" and trip.movie == expected.movie, "the way home is the return movie")
	harness.wait()
	harness.click_spot("exit")
	harness.click(Vector2(EMPTY_POINT))
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "travel", "a click in the farewell leaves at once")

func _test_idle(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.arrive()
	var screen = harness.screen()
	var spoken = 0
	while screen.state == GREETING and spoken < SPEECH_TICK_LIMIT:
		harness.speak_step()
		spoken += 1
	var waited = harness.step_until(func(): return screen.state == TALKING, IDLE_TICKS * 2)
	var total = CHANGE_TICKS - 1 + spoken + waited
	runner.assert_true(spoken > IDLE_TOLERANCE * 2 and absi(total - IDLE_TICKS) <= IDLE_TOLERANCE, "the idle wait runs from the entry " + str([spoken, waited]))
	var speakers: Array = []
	var pierre_clips: Array = []
	for ii in 6:
		if ii > 0:
			screen.on_idle()
		var line: Dictionary = harness.lines()[0]
		speakers.append(line.speaker)
		if line.speaker == "pierre" and not pierre_clips.has(line.clip):
			pierre_clips.append(line.clip)
		harness.settle()
	runner.assert_true(range(1, 6).all(func(index): return speakers[index] != speakers[index - 1]), "idle alternates " + str(speakers))
	runner.assert_true(pierre_clips.size() == 3, "Pierre goes through three lines")

func _test_music(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.arrive()
	harness.step()
	var screen = harness.screen()
	runner.assert_true(harness.song_plays(), "the song loops in the greeting")
	harness.press(KEY_SPACE)
	var handle = screen.music_handle
	harness.ctrl_p()
	runner.assert_true(screen.state == OVERLAY and not harness.host.sound_pool.is_active(handle), "the board stops it")
	harness.module.close_overlay_and_resume()
	harness.step(CHANGE_TICKS)
	runner.assert_true(screen.state == WAITING and harness.song_plays() and screen.music_handle != handle, "and it starts over")
	var last_handle = screen.music_handle
	harness.click_spot("first")
	harness.step(CHANGE_TICKS)
	runner.assert_true(not harness.host.sound_pool.is_active(last_handle), "leaving stops it")

func _test_timer(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	var ambient = harness.screen().ambient
	var picked: Array = []
	for ii in 4:
		ambient.attempt()
		picked.append(ambient.last_index)
		runner.assert_true(ambient.is_playing() == (ambient.last_index >= POINTED_ENTRIES), "entry " + str(ambient.last_index) + " starts only when timed")
		harness.step_until(func(): return not ambient.is_playing(), ENTRY_LIMIT)
	picked.sort()
	runner.assert_true(picked == [0, 1, 2, 3], "four attempts pick four entries " + str(picked))
	var entry = ambient.entries[3]
	entry.step_index = 0
	var played: Array = []
	for ii in 3:
		played.append(entry.sheet_key())
		entry.start()
		harness.step_until(func(): return entry.is_waiting(), ENTRY_LIMIT)
	runner.assert_true(played == ["938", "939", "941"], "entry 3 takes its next step each time " + str(played))

func _test_ambient_pictures(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	var ambient = harness.screen().ambient
	for index in ambient.entries.size():
		var entry = ambient.entries[index]
		var is_shown = index < POINTED_ENTRIES
		runner.assert_true(entry.actor.drawn_cels.is_empty() != is_shown, "entry " + str(index) + " waits " + ("shown" if is_shown else "hidden"))
		entry.start()
		harness.step_until(func(): return entry.is_waiting(), ENTRY_LIMIT)
		runner.assert_true(entry.is_waiting() and entry.actor.drawn_cels.is_empty() != is_shown, "entry " + str(index) + " returns to that")
	var front = ambient.entries[0].actor.layer
	runner.assert_true(harness.pierre().part_actors.all(func(actor): return actor.layer < front), "entry 0 is in front of Pierre")
	runner.assert_true(harness.rabbit().part_actors.all(func(actor): return actor.layer > front), "and behind the rabbit")
	runner.assert_true(ambient.entries[3].actor.layer == 12, "entry 3 stays on its layer")

func _visit(harness: Harness, entry: RrfAmbientEntry, point: Vector2i) -> String:
	harness.move_to(AWAY_POINT)
	harness.step()
	harness.move_to(point)
	harness.step()
	harness.step_until(func(): return entry.is_waiting(), ENTRY_LIMIT)
	return entry.sheet_key()

func _test_pointer_entries(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	var entries = harness.screen().ambient.entries
	var first = entries[0]
	harness.move_to(BOTH_STEPS_POINT)
	harness.step()
	harness.step_until(func(): return first.is_waiting(), ENTRY_LIMIT)
	harness.step(ENTRY_LIMIT)
	runner.assert_true(first.is_waiting() and first.step_index == 1, "a resting pointer plays one step")
	var seen: Array = [_visit(harness, first, BOTH_STEPS_POINT), _visit(harness, first, BOTH_STEPS_POINT)]
	runner.assert_true(seen == ["933", "934"], "933 and 934 take turns " + str(seen))
	var second = entries[1]
	seen = [second.sheet_key()]
	for ii in 4:
		seen.append(_visit(harness, second, SECOND_POINT))
	runner.assert_true(seen == ["935", "937", "936", "937", "935"], "entry 1 goes through its chain " + str(seen))

func _test_back(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	harness.module.handle_back()
	runner.assert_true(harness.screen().state == FAREWELL, "back says farewell while waiting")
	harness.press(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "travel", "back in the farewell leaves")
	harness.wait()
	harness.click_spot("pierre")
	harness.press(KEY_ESCAPE)
	runner.assert_true(harness.screen().state == FAREWELL and harness.lines() == harness.table().farewell, "back cuts a hint and says farewell")
	_fresh_profile(harness)
	harness.arrive()
	harness.module.handle_back()
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.is_asking() and harness.screen().state == OVERLAY and harness.host.sound_pool.playing_handles().is_empty(), "back in the first greeting asks and stops the song")
	harness.press(KEY_N)
	harness.step_until(func():
		harness.finish_voices([harness.screen().music_handle])
		return harness.module.flow.overlays().is_empty(), 100)
	runner.assert_true(harness.screen().state == GREETING and harness.song_plays(), "no goes on with the greeting and the song")
