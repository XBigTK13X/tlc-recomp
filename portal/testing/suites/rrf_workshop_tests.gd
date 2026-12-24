extends "res://testing/suites/rrf_treehouse_tests.gd"

const WORKSHOP_DIRECTORY = "user://test_rrf_workshop/"
const MAP = "animal_map"
const POINTER_POINT = Vector2i(590, 90)
const PICTURE_ONLY_POINT = Vector2i(520, 100)
const TIMED_ENTRIES = [0, 1, 3, 4]
const RUNNING_ENTRY = 2
const ENTRY_LIMIT = 80
const IDLE_TOLERANCE = 2

class WorkshopHarness:
	extends Harness

	func arrive(origin: String = MAP) -> void:
		module.replace_screen(origin)
		step(CHANGE_TICKS)
		module.replace_screen("workshop")
		step(CHANGE_TICKS - 1)

	func wait(origin: String = MAP) -> void:
		arrive(origin)
		press(KEY_SPACE)

	func table() -> Dictionary:
		return module.words().table(RrfAssets.TABLE_WORKSHOP)

	func babs() -> RrfCharacter:
		return screen().talk.characters.babs

func test_names() -> Array:
	return [
		"_test_first_visit", "_test_variants", "_test_done", "_test_regions", "_test_entry_voice", "_test_farewell",
		"_test_idle", "_test_music", "_test_timer", "_test_ambient_pictures", "_test_running_entry", "_test_back",
	]

func _open(runner: Node) -> Harness:
	ShellTestSupport.clear_directory(WORKSHOP_DIRECTORY)
	var harness = WorkshopHarness.new()
	harness.attach(runner, "rrf", ShellTestSupport.SharedPacks.open_path(PACK_PATH), WORKSHOP_DIRECTORY, RrfAssets.NATIVE_SIZE)
	harness.module = RrfModule.new()
	harness.start_module()
	harness.module.random_pick.random.seed = SEED
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	return harness

func _visited(harness: Harness) -> void:
	harness.module.session.clear_first_visit("workshop")

func _fresh_profile(harness: Harness) -> void:
	harness.module.session.delete_profile(PLAYER_NAME)
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)

func _test_first_visit(runner: Node, harness: Harness) -> void:
	harness.arrive()
	var screen = harness.screen()
	var first_clip = harness.module.clips().clip(str(harness.table().first_visit[0].clip))
	runner.assert_true(screen.is_first_greeting and harness.lines() == harness.table().first_visit, "the first visit plays its lines in table order")
	runner.assert_true(harness.babs().pose == 0 and harness.rabbit().pose == first_clip.track.pose_at(0), "Babs starts in pose 0 and the rabbit with its first clip")
	for region in RrfAssets.WORKSHOP_REGIONS:
		harness.click_spot(region.spot)
	harness.press(KEY_SPACE)
	harness.ctrl_p()
	runner.assert_true(screen.state == GREETING and screen.is_first_greeting and harness.module.flow.overlays().is_empty() and harness.module.current_screen == "workshop", "the first greeting is locked")
	harness.move_to(POINTER_POINT)
	screen.ambient.attempt()
	harness.speak_step()
	runner.assert_true(screen.ambient.last_index == -1 and TIMED_ENTRIES.all(func(index): return screen.ambient.entries[index].is_waiting()), "no timed entry starts")
	var overlapped = false
	var running = screen.ambient.entries[RUNNING_ENTRY]
	for ii in SPEECH_TICK_LIMIT:
		if screen.state == WAITING:
			break
		overlapped = overlapped or screen.talk.beside_queue.is_busy()
		if ii == 10:
			runner.assert_true(running.step_index == 0 and running.frame == running.frame_count(), "the running entry plays one step and stands")
		harness.speak_step()
	runner.assert_true(not overlapped, "the clips play one at a time")
	runner.assert_true(screen.state == WAITING and not harness.module.session.is_first_visit("workshop"), "the greeting clears the flag")
	runner.assert_true(harness.babs().pose == 2 and harness.rabbit().pose == 0, "both characters rest")
	var reloaded = RrfSession.load_from(WORKSHOP_DIRECTORY, harness.module.session.clock_table)
	reloaded.sign_in(PLAYER_NAME)
	runner.assert_true(not reloaded.is_first_visit("workshop"), "the cleared flag is saved")
	screen.talk.pose_for_arrival(true, true)
	runner.assert_true(harness.rabbit().pose == RrfCharacter.NO_POSE, "the rabbit is hidden before its first clip")

func _test_variants(runner: Node, harness: Harness) -> void:
	_visited(harness)
	for origin in [MAP, "animal_riddles", "board_measure"]:
		var from_outside = origin == MAP
		var variants: Array = harness.table().arrivals if from_outside else harness.table().returns
		var said: Array = []
		harness.module.random_pick = RrfRandomPick.new()
		for ii in 4:
			harness.arrive(origin)
			said.append(variants.find(harness.lines()))
			if from_outside:
				var first_clip = harness.module.clips().clip(str(harness.lines()[0].clip))
				runner.assert_true(harness.lines()[0].speaker == "rabbit" and harness.rabbit().pose == first_clip.track.pose_at(0) and harness.babs().pose == 2, "an arrival starts with Babs resting and the rabbit coming in")
			else:
				runner.assert_true(harness.rabbit().pose == 0, "a return finds the rabbit standing")
		runner.assert_true(not said.has(-1) and said.slice(0, 3).all(func(index): return said.slice(0, 3).count(index) == 1) and said[3] == said[0], origin + " cycles its three variants " + str(said))

func _test_done(runner: Node, harness: Harness) -> void:
	for counts in [[8, 4, true], [8, 3, false], [7, 4, false]]:
		_fresh_profile(harness)
		_visited(harness)
		for ii in counts[0]:
			harness.module.session.count_round("animal_riddles")
		for ii in counts[1]:
			harness.module.session.count_round("board_measure")
		harness.arrive(MAP)
		runner.assert_true((harness.lines() == harness.table().arrivals_done) == counts[2], str(counts) + " arrival")
		harness.arrive("board_measure")
		runner.assert_true((harness.lines() == harness.table().returns_done) == counts[2], str(counts) + " return")

func _test_regions(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.arrive()
	var screen = harness.screen()
	runner.assert_true(screen.cursor_at(Vector2i(300, 100)) == RrfAssets.CursorNumber.ARROW, "the arrow shows while anyone speaks")
	harness.press(KEY_SPACE)
	for expected in [[Vector2i(470, 150), "rabbit", 3], [Vector2i(170, 150), "babs", 3], [Vector2i(20, 400), "second", 10], [Vector2i(300, 100), "first", 4], [Vector2i(580, 300), "exit", 6], [Vector2i(400, 400), "background", 2]]:
		runner.assert_true(screen.hotspots.spot_at(Vector2(expected[0])) == expected[1] and screen.cursor_at(expected[0]) == expected[2], expected[1] + " has its cursor")
	for character_name in ["babs", "rabbit"]:
		harness.click_spot(character_name)
		runner.assert_true(screen.state == TALKING and harness.lines() == harness.table().hints[character_name][0] and screen.cursor_at(Vector2i(300, 100)) == RrfAssets.CursorNumber.ARROW, character_name + " gives its hint")
		harness.settle()

func _test_entry_voice(runner: Node, harness: Harness) -> void:
	_visited(harness)
	for target in [["first", "animal_riddles", "first"], ["second", "board_measure", "exit"]]:
		harness.wait()
		var screen = harness.screen()
		harness.click_spot(target[0])
		runner.assert_true(screen.state == RrfInsideScreen.State.ENTERING and harness.lines() == harness.table().entries[target[1]], target[1] + " has an entry voice")
		for ii in SPEECH_TICK_LIMIT:
			if harness.module.current_screen != "workshop":
				break
			harness.speak_step()
		runner.assert_true(harness.module.current_screen == target[1], "after the voice comes " + target[1])
		harness.wait()
		harness.click_spot(target[0])
		harness.click_spot(target[2])
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.module.current_screen == target[1], "a second click opens " + target[1] + " at once")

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
	runner.assert_true(harness.module.current_screen == "workshop" and harness.rabbit().pose == RrfCharacter.NO_POSE, "the rabbit is hidden for one tick")
	harness.step()
	harness.step(CHANGE_TICKS)
	var trip = harness.module.trip
	var expected = RrfTrip.homeward(harness.module.words().table(RrfAssets.TABLE_TRAVEL), "workshop", false)
	runner.assert_true(harness.module.current_screen == "travel" and trip.destination == "hub" and trip.movie == expected.movie, "the way home is the return movie")
	harness.wait()
	harness.click_spot("exit")
	var rabbit = harness.rabbit()
	harness.click(Vector2(EMPTY_POINT))
	runner.assert_true(rabbit.pose != RrfCharacter.NO_POSE, "a click in the farewell does not hide the rabbit")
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
	var speakers: Array = [harness.lines()[0].speaker]
	harness.settle()
	for ii in 2:
		screen.on_idle()
		speakers.append(harness.lines()[0].speaker)
		harness.settle()
	runner.assert_true(speakers[0] != speakers[1] and speakers[1] != speakers[2], "idle alternates " + str(speakers))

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
	handle = screen.music_handle
	harness.click_spot("first")
	harness.click_spot("first")
	harness.step(CHANGE_TICKS)
	runner.assert_true(not harness.host.sound_pool.is_active(handle), "leaving stops it")

func _test_timer(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	var ambient = harness.screen().ambient
	var picked: Array = []
	for ii in 5:
		ambient.attempt()
		picked.append(ambient.last_index)
		runner.assert_true(ambient.is_playing() == TIMED_ENTRIES.has(ambient.last_index), "entry " + str(ambient.last_index) + " starts only when timed")
		harness.step_until(func(): return not ambient.is_playing(), ENTRY_LIMIT)
	picked.sort()
	runner.assert_true(picked == [0, 1, 2, 3, 4], "five attempts pick five entries " + str(picked))

func _test_ambient_pictures(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	var ambient = harness.screen().ambient
	for index in TIMED_ENTRIES:
		var entry = ambient.entries[index]
		var is_shown = index < RUNNING_ENTRY
		runner.assert_true(entry.actor.drawn_cels.is_empty() != is_shown, "entry " + str(index) + " waits " + ("shown" if is_shown else "hidden"))
		entry.start()
		harness.step_until(func(): return entry.is_waiting(), ENTRY_LIMIT)
		runner.assert_true(entry.is_waiting() and entry.actor.drawn_cels.is_empty() != is_shown, "entry " + str(index) + " returns to that")
	var front = ambient.entries[0].actor.layer
	var back = ambient.entries[3].actor.layer
	runner.assert_true(harness.babs().part_actors.all(func(actor): return actor.layer < front and actor.layer > back), "900 is in front of Babs and 904 behind")
	runner.assert_true(harness.rabbit().part_actors.all(func(actor): return actor.layer < front), "900 is in front of the rabbit")

func _test_running_entry(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	var ambient = harness.screen().ambient
	var running = ambient.entries[RUNNING_ENTRY]
	var seen: Array = []
	for ii in 80:
		if ii == 20:
			ambient.entries[0].start()
		harness.step()
		if seen.is_empty() or seen.back() != running.sheet_key():
			seen.append(running.sheet_key())
	runner.assert_true(seen.slice(0, 4) == ["906", "902", "906", "902"] or seen.slice(0, 4) == ["902", "906", "902", "906"], "the two steps alternate " + str(seen))
	harness.step_until(func(): return running.step_index == 0 and running.frame == 0, ENTRY_LIMIT)
	harness.move_to(PICTURE_ONLY_POINT)
	harness.step()
	runner.assert_true(running.step_index == 0 and running.frame == 1, "a pointer outside the rectangle cuts nothing")
	harness.move_to(EMPTY_POINT)
	harness.step_until(func(): return running.step_index == 0 and running.frame == 0, ENTRY_LIMIT)
	harness.move_to(POINTER_POINT)
	harness.step()
	runner.assert_true(running.step_index == 0 and running.frame == running.frame_count() - 1, "the pointer cuts 906 short")
	harness.step()
	runner.assert_true(running.step_index == 1, "and 902 follows")
	harness.step_until(func(): return running.step_index == 0 and running.frame == 1, ENTRY_LIMIT)
	runner.assert_true(running.step_index == 0 and running.frame == 1, "a resting pointer cuts nothing more")
	harness.move_to(EMPTY_POINT)
	harness.step_until(func(): return running.step_index == 1 and running.frame == 2, ENTRY_LIMIT)
	harness.move_to(POINTER_POINT)
	harness.step()
	runner.assert_true(running.step_index == 1 and running.frame == 3, "coming in during 902 cuts nothing")

func _test_back(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	harness.module.handle_back()
	runner.assert_true(harness.screen().state == FAREWELL, "back says farewell while waiting")
	harness.press(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "travel", "back in the farewell leaves")
	harness.wait()
	harness.click_spot("babs")
	harness.press(KEY_ESCAPE)
	runner.assert_true(harness.screen().state == FAREWELL and harness.lines() == harness.table().farewell, "back cuts a hint and says farewell")
	harness.wait()
	harness.click_spot("first")
	harness.press(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "animal_riddles", "back in the entry voice goes in")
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
