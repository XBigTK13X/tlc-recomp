extends "res://testing/suites/rrf_store_tests.gd"

const FIRST_POINT = Vector2i(475, 200)
const SECOND_POINT = Vector2i(565, 420)
const OVERLAP_POINT = Vector2i(539, 214)
const TIMED = [1, 3, 4]

func test_names() -> Array:
	return ["_test_pointer_entries", "_test_overlap", "_test_timer"]

func _test_pointer_entries(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	for visit in [[2, SECOND_POINT, ["923", "924", "925", "923"]], [0, FIRST_POINT, ["920", "920", "920", "920"]]]:
		var entry = harness.screen().ambient.entries[visit[0]]
		var played: Array = []
		for ii in 4:
			harness.move_to(visit[1])
			harness.step()
			runner.assert_true(entry.is_playing(), "coming in plays " + str(visit[0]))
			played.append(entry.sheet_key())
			harness.step_until(func(): return entry.is_waiting(), 60)
			harness.step(10)
			runner.assert_true(entry.is_waiting(), "resting plays nothing more " + str(visit[0]))
			harness.move_to(STORE_EMPTY_POINT)
			harness.step()
		runner.assert_true(played == visit[2], "visits play " + str(played))

func _test_overlap(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	var entries = harness.screen().ambient.entries
	harness.move_to(OVERLAP_POINT)
	var played: Array = []
	for ii in 150:
		harness.step()
		for index in [0, 2]:
			if entries[index].state == RrfAmbientEntry.State.PLAYING and entries[index].frame == 0:
				played.append(entries[index].sheet_key())
	runner.assert_true(played == ["920", "923", "920"], "the overlap plays " + str(played))

func _test_timer(runner: Node, harness: Harness) -> void:
	_visited(harness)
	harness.wait()
	var ambient = harness.screen().ambient
	var picked: Array = []
	for ii in 5:
		ambient.attempt()
		picked.append(ambient.last_index)
		runner.assert_true(ambient.is_playing() == TIMED.has(ambient.last_index), "only timed entries start, " + str(ambient.last_index))
		harness.step_until(func(): return not ambient.is_playing(), 60)
	runner.assert_true(picked.all(func(index): return picked.count(index) == 1), "five attempts pick five entries " + str(picked))
	var long_entry = ambient.entries[4]
	long_entry.step_index = 0
	var sheets: Array = []
	for ii in 5:
		long_entry.start()
		sheets.append(long_entry.sheet_key())
		harness.step_until(func(): return long_entry.is_waiting(), 60)
	runner.assert_true(sheets == ["929", "930", "931", "932", "929"], "the long entry goes through four steps " + str(sheets))
	runner.assert_true(long_entry.actor.layer == 25, "and stays in front")
