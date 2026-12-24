extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrf_travel/"
const PACK_PATH = "res://retail/rrf.tlczip"
const PLAYER_NAME = "Amy"
const PLACES = ["treehouse", "store", "workshop", "studio"]
const SLOTS = {"treehouse": 1, "store": 2, "workshop": 0, "studio": 3}
const POSITIONS = {"treehouse": Vector2i(46, 40), "store": Vector2i(24, 20), "workshop": Vector2i(365, 22), "studio": Vector2i(365, 22)}
const OUTSIDE = {"treehouse": "picture_spelling", "store": "week_days", "workshop": "animal_map", "studio": "feelings"}
const ARRIVED = {"treehouse": "picture_spelling", "store": "week_days", "workshop": "animal_map", "studio": "feelings"}
const ACTIVITY = "missing_words"
const FINAL_HOUR = 12

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule
	var done_count = 0

	func _module() -> TlcShellModule:
		return module

	func travel() -> RrfTravelScreen:
		return module.flow.base_screen() as RrfTravelScreen

	func hub() -> RrfHubScreen:
		return module.flow.base_screen() as RrfHubScreen

	func table() -> Dictionary:
		return module.words().table(RrfAssets.TABLE_TRAVEL)

	func player() -> TlcMoviePlayer:
		return host.movie_player

	func movie() -> String:
		return player().player.stream.file

	func cached(movie_key: String) -> String:
		return pack.cache_entry(RrfAssets.movie_entry(movie_key))

	func finish_movie() -> void:
		player().player.finished.emit()
		step()

	func playing(handle: int) -> bool:
		return host.sound_pool.is_active(handle)

	func visit(screen_name: String) -> void:
		module.replace_screen(screen_name)
		step()

	func played_keys() -> Array:
		return host.sound_pool.playing_handles()

	func play_hour() -> void:
		module.play_hour_movie(func(): done_count += 1)
		step()

	func hour_movie() -> RrfHourMovie:
		return module.flow.top_screen() as RrfHourMovie

	func count_to(total: int) -> void:
		for rule in module.session.clock_table.activities:
			for ii in int(rule.rounds):
				if module.session.total_rounds() >= total:
					return
				module.session.count_round(rule.activity)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	for test_name in [
		"_test_trips", "_test_outbound", "_test_inside", "_test_homeward", "_test_skip_input", "_test_farewell_click",
		"_test_painting", "_test_leaving", "_test_hour_movies", "_test_hour_leaving", "_test_finale", "_test_completion",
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
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	harness.module.session.clear_first_visit("hub")
	return harness

func _test_trips(runner: Node, harness: Harness) -> void:
	var table = harness.table()
	var movies: Array = []
	for place in PLACES:
		var trips = [RrfTrip.outbound(table, place), RrfTrip.homeward(table, place, true), RrfTrip.homeward(table, place, false)]
		for trip in trips:
			runner.assert_true(trip.drawing_slot == SLOTS[place] and trip.drawing_position == POSITIONS[place] and trip.music != "", place + " trips carry music, slot and position")
			if not movies.has(trip.movie):
				movies.append(trip.movie)
		runner.assert_true(trips[0].destination == OUTSIDE[place] and trips[1].destination == "hub" and trips[1].origin == OUTSIDE[place] and trips[2].origin == place, place + " trips lead to the right screens")
		var inside = RrfTrip.inside(table, place)
		if place == "studio":
			runner.assert_true(inside.destination == "studio" and inside.drawing_slot == 3 and inside.drawing_position == POSITIONS.studio, "only the studio has a movie to the inside")
			movies.append(inside.movie)
		else:
			runner.assert_true(inside == null, place + " has no inside trip")
	var names = movies.map(func(key): return str(key).get_file())
	names.sort()
	runner.assert_true(names == ["btrunin", "btrunout", "otrunin", "otrunout", "ptrunin", "ptrunout", "rtrunina", "rtruninb", "rtrunotc", "rtrunout"], "the ten trips use the ten transit movies, got " + str(names))

func _test_outbound(runner: Node, harness: Harness) -> void:
	for place in PLACES:
		for is_skipped in [false, true]:
			harness.visit("hub")
			harness.module.travel_to(place)
			harness.step()
			var screen = harness.travel()
			var handle = screen.music_handle
			runner.assert_true(harness.movie() == harness.cached(screen.trip.movie) and harness.playing(handle) and harness.module.cursors.is_hidden, place + " plays its movie with music and no cursor")
			if is_skipped:
				harness.press(KEY_A)
				runner.assert_true(harness.player().shows_black(), place + " is black after a skip")
				harness.step()
			else:
				harness.finish_movie()
			runner.assert_true(harness.module.current_screen == ARRIVED[place] and not harness.playing(handle) and not harness.player().visible, place + " arrives outside with the music stopped")

func _test_inside(runner: Node, harness: Harness) -> void:
	harness.visit("feelings")
	harness.module.travel_inside("studio")
	harness.step()
	var handle = harness.travel().music_handle
	harness.finish_movie()
	runner.assert_true(harness.module.current_screen == "studio" and harness.module.previous_screen == "feelings" and not harness.playing(handle), "the studio trip goes inside")
	harness.module.travel_inside("store")
	harness.step()
	runner.assert_true(harness.module.current_screen == "store", "a place without a movie goes straight in")

func _test_homeward(runner: Node, harness: Harness) -> void:
	for place in PLACES:
		for is_skipped in [false, true]:
			var from_first_screen: bool = is_skipped
			harness.visit(OUTSIDE[place] if from_first_screen else place)
			harness.module.travel_home(place, from_first_screen)
			harness.step()
			var handle = harness.travel().music_handle
			if is_skipped:
				harness.press(KEY_SPACE)
				harness.step()
			else:
				harness.finish_movie()
			var hub = harness.hub()
			runner.assert_true(hub != null and hub.arrival == place and hub.return_handle == handle and harness.playing(handle) and not harness.playing(hub.loop_handle), place + " comes home with the return music still playing")

func _test_skip_input(runner: Node, harness: Harness) -> void:
	for keycode in [KEY_ENTER, KEY_LEFT, KEY_UP]:
		harness.visit("hub")
		harness.module.travel_to("treehouse")
		harness.step()
		harness.press(keycode)
		harness.step()
		runner.assert_true(harness.travel() != null and harness.player().is_playing(), OS.get_keycode_string(keycode) + " does not skip")
	var inputs = {
		"a click": func(): harness.click(Vector2(100, 100)),
		"the right button": func(): harness.module.flow.handle_input(EngineTestSupport.mouse_press(Vector2(100, 100), MOUSE_BUTTON_RIGHT)),
		"the letter A": func(): harness.press(KEY_A),
		"Escape": func(): harness.press(KEY_ESCAPE),
		"back": func(): harness.module.handle_back(),
	}
	for input_name in inputs:
		harness.visit("hub")
		harness.module.travel_to("treehouse")
		harness.step()
		inputs[input_name].call()
		harness.step()
		runner.assert_true(harness.module.current_screen == OUTSIDE.treehouse, input_name + " skips the movie")

func _test_farewell_click(runner: Node, harness: Harness) -> void:
	harness.visit("hub")
	var center = Vector2(harness.hub().hotspots.spot_rect("treehouse").get_center())
	harness.press(KEY_SPACE)
	harness.click(center)
	var handle = harness.hub().travel_handle
	harness.click(center)
	harness.step()
	var screen = harness.travel()
	runner.assert_true(screen != null and harness.player().is_playing(), "the click that ends the farewell does not skip the movie")
	runner.assert_true(screen != null and screen.music_handle == handle and harness.playing(handle), "the farewell music runs on into the movie")

func _test_painting(runner: Node, harness: Harness) -> void:
	var pixels = PackedByteArray()
	pixels.resize(TlcIndexedCanvas.HEADER_BYTE_COUNT)
	pixels.encode_u32(0, 2)
	pixels.encode_u32(TlcIndexedCanvas.HEIGHT_OFFSET, 2)
	pixels.append_array(PackedByteArray([200, 255, 200, 255, 200, 255, 0, 0]))
	harness.visit("hub")
	harness.module.travel_to("treehouse")
	harness.step()
	runner.assert_true(harness.travel().painting == null, "without a painting nothing is drawn")
	harness.module.session.set_painting(SLOTS.store, pixels)
	harness.visit("hub")
	harness.module.travel_to("treehouse")
	harness.step()
	runner.assert_true(harness.travel().painting == null, "another slot's painting is not drawn")
	harness.module.session.set_painting(SLOTS.treehouse, pixels)
	harness.visit("hub")
	harness.module.travel_to("treehouse")
	harness.step()
	var painting = harness.travel().painting
	var stage = harness.module.stage
	runner.assert_true(painting != null and painting.position == Vector2(POSITIONS.treehouse) and painting.sample(Vector2i.ZERO) == 200, "the painting of slot 1 is drawn at its place")
	runner.assert_true(painting != null and painting.get_parent() == stage.text_layer and stage.palette_key == RrfAssets.TRAVEL_PAINTING_PALETTE, "the painting is above the movie in the painting palette")
	harness.press(KEY_SPACE)
	runner.assert_true(painting != null and not painting.visible, "a skip leaves black without the painting")
	harness.step()
	runner.assert_true(not is_instance_valid(painting), "arriving frees the painting")

func _test_leaving(runner: Node, harness: Harness) -> void:
	harness.module.travel_to("workshop")
	harness.step()
	var handle = harness.travel().music_handle
	var player = harness.player()
	harness.visit("sign_in")
	runner.assert_true(not player.is_playing() and not player.visible and player.finished.get_connections().is_empty() and not harness.playing(handle), "leaving in mid-movie releases the player and stops the music")

func _test_hour_movies(runner: Node, harness: Harness) -> void:
	var movies: Array = harness.module.words().progress_clock()[RrfAssets.PROGRESS_CLOCK_FIELD_HOUR_MOVIES]
	harness.visit("missing_words")
	harness.play_hour()
	runner.assert_true(harness.hour_movie() == null and harness.done_count == 1, "no due hour plays nothing")
	var rounds_per_hour = int(harness.module.session.clock_table.rounds_per_hour)
	for hour in range(1, FINAL_HOUR):
		harness.count_to(hour * rounds_per_hour)
		harness.play_hour()
		runner.assert_true(harness.hour_movie() != null and harness.movie() == harness.cached(movies[hour - 1]) and harness.module.cursors.is_hidden, "hour " + str(hour) + " plays its movie")
		if hour % 2 == 0:
			harness.press(KEY_A)
			harness.step()
		else:
			harness.finish_movie()
		runner.assert_true(harness.hour_movie() == null and harness.done_count == hour + 1 and not harness.module.cursors.is_hidden, "hour " + str(hour) + " returns to the caller")
		runner.assert_true(harness.module.session.due_hour() == 0 and harness.module.current_screen == "missing_words", "hour " + str(hour) + " is stored as shown")

func _test_hour_leaving(runner: Node, harness: Harness) -> void:
	harness.visit("missing_words")
	harness.count_to(int(harness.module.session.clock_table.rounds_per_hour))
	harness.play_hour()
	harness.visit("hub")
	runner.assert_true(harness.module.session.due_hour() == 1 and harness.done_count == 0 and not harness.player().is_playing(), "leaving in the middle keeps the hour due")

func _test_finale(runner: Node, harness: Harness) -> void:
	harness.visit("missing_words")
	harness.count_to(int(harness.module.session.clock_table.total_rounds))
	harness.play_hour()
	harness.finish_movie()
	harness.step()
	runner.assert_true(harness.module.current_screen == "finale" and harness.done_count == 0, "the twelfth movie leads to the finale")

func _test_completion(runner: Node, harness: Harness) -> void:
	var rule = harness.module.session.clock_table.activities.filter(func(entry): return entry.activity == ACTIVITY)[0]
	for ii in int(rule.rounds) - 1:
		harness.module.session.count_round(ACTIVITY)
	runner.assert_true(RrfHourMovie.completion_sounds(harness.module.session, ACTIVITY).is_empty(), "no completion sounds below the cap")
	for ii in 2:
		harness.module.session.count_round(ACTIVITY)
		runner.assert_true(RrfHourMovie.completion_sounds(harness.module.session, ACTIVITY) == RrfAssets.ACTIVITY_SOUNDS, "completion sounds at the cap and after it")
