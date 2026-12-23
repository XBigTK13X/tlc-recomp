extends "res://testing/suites/rrf_treehouse_tests.gd"

const PICTURE_POINT = Vector2i(470, 200)
const ALWAYS_POINT = Vector2i(70, 120)

func test_names() -> Array:
	return ["_test_pointer_entries", "_test_running_entry", "_test_timer"]

func _test_pointer_entries(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	var ambient = harness.screen().ambient
	var clock_entry = ambient.entries[1]
	var played: Array = []
	for ii in 4:
		harness.move_to(CLOCK_POINT)
		harness.step()
		played.append(clock_entry.sheet_key())
		harness.move_to(EMPTY_POINT)
		harness.step_until(func(): return clock_entry.is_waiting(), 40)
	runner.assert_true(played == ["912", "913", "914", "912"], "four visits play the chain " + str(played))
	harness.move_to(CLOCK_POINT)
	var running = ambient.entries[5]
	var starts: Array = []
	var restarts: Array = []
	var was_waiting = true
	for ii in 120:
		harness.step()
		if running.step_index == 0 and running.frame == 0 and running.state == RrfAmbientEntry.State.PLAYING:
			restarts.append(ii)
		if was_waiting and not clock_entry.is_waiting():
			starts.append(ii)
		was_waiting = clock_entry.is_waiting()
	runner.assert_true(starts.size() >= 3 and starts.slice(1).all(func(tick): return restarts.any(func(other): return absi(tick - other) <= 1)), "a resting pointer plays again only when the running entry restarts " + str([starts, restarts]))
	harness.move_to(EMPTY_POINT)
	harness.step(40)
	var picture = ambient.entries[2]
	harness.move_to(PICTURE_POINT)
	harness.step(3)
	runner.assert_true(picture.step_index == 1 and picture.is_waiting() and picture.actor.drawn_cels.size() > 0, "the picture appears and stays")
	harness.move_to(EMPTY_POINT)
	harness.step()
	harness.move_to(PICTURE_POINT)
	harness.step(3)
	runner.assert_true(picture.step_index == 0 and picture.actor.drawn_cels.is_empty(), "the next visit hides it")
	var synthetic = RrfAmbient.create_entries(harness.screen(), [RrfAssets.TREEHOUSE_AMBIENT[1]], func(): return true)
	harness.move_to(CLOCK_POINT)
	harness.step(80)
	runner.assert_true(synthetic.entries[0].step_index == 1 and synthetic.entries[0].is_waiting(), "without a running entry a resting pointer plays once")

func _test_running_entry(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	var running = harness.screen().ambient.entries[5]
	var idle_ticks = 0
	var seen: Array = []
	for ii in 80:
		harness.step()
		idle_ticks += 1 if running.is_waiting() else 0
		if seen.is_empty() or seen.back() != running.sheet_key():
			seen.append(running.sheet_key())
	runner.assert_true(seen.slice(0, 4) == ["1904", "1905", "1904", "1905"] and idle_ticks <= 3, "the two steps alternate " + str(seen))
	harness.step_until(func(): return running.step_index == 0 and running.frame == 3, 80)
	harness.move_to(ALWAYS_POINT)
	harness.step(3)
	runner.assert_true(running.step_index == 1, "the pointer cuts 1904 short")
	harness.step_until(func(): return running.step_index == 0 and running.frame == 3, 80)
	runner.assert_true(running.step_index == 0 and running.frame == 3, "a resting pointer cuts nothing more")
	harness.move_to(EMPTY_POINT)
	harness.step_until(func(): return running.step_index == 1 and running.frame == 2, 80)
	harness.move_to(ALWAYS_POINT)
	harness.step()
	runner.assert_true(running.step_index == 1 and running.frame == 3, "coming in during 1905 cuts nothing")

func _test_timer(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	var ambient = harness.screen().ambient
	var started: Dictionary = {}
	for ii in 40:
		ambient.attempt()
		var index: int = ambient.last_index
		var is_timed = index == 0 or index == 4
		runner.assert_true(ambient.is_playing() == is_timed, "entry " + str(index) + " starts only when timed")
		if is_timed:
			started[index] = true
			ambient.attempt()
			runner.assert_true(ambient.last_index == index, "nothing starts while one plays")
			harness.step_until(func(): return not ambient.is_playing(), 60)
	runner.assert_true(started.has(0) and started.has(4), "both timed entries play")
	var long_entry = ambient.entries[4]
	long_entry.step_index = 0
	var sheets: Array = []
	for ii in 4:
		long_entry.start()
		sheets.append(long_entry.sheet_key())
		harness.step_until(func(): return long_entry.is_waiting(), 40)
	runner.assert_true(sheets == ["916", "917", "918", "916"], "the long entry goes through three steps " + str(sheets))
