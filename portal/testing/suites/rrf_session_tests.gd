extends RefCounted

const ShellHarness = preload("res://testing/suites/shell_test_support.gd")
const SAVE_DIRECTORY = "user://testing/rrf_session/"
const LONG_ACTIVITIES = ["missing_words", "word_problems", "animal_riddles", "missing_notes"]
const SHORT_ACTIVITIES = ["word_blends", "coin_counter", "board_measure", "picture_painting"]

var _runner: Node

func run(runner: Node) -> void:
	_runner = runner
	_test_new_profile()
	_test_levels()
	_test_hours()
	_test_paintings()
	_test_finished()
	_test_saving()
	_test_projects()

func _check(condition: bool, message: String) -> void:
	_runner.assert_true(condition, "RRF session: " + message)

func _table() -> Dictionary:
	var activities = []
	for activity in LONG_ACTIVITIES:
		activities.append({"activity": activity, "rounds": 8, "level_2_rounds": 2, "level_3_rounds": 6})
	for activity in SHORT_ACTIVITIES:
		activities.append({"activity": activity, "rounds": 4, "level_2_rounds": 1, "level_3_rounds": 3})
	return {"activities": activities, "rounds_per_hour": 4, "total_rounds": 48, "final_hour": 12}

func _progress() -> RrfProgress:
	return RrfProgress.create(RrfProgress.new_record(), _table())

func _with_total(total: int) -> RrfProgress:
	var progress = _progress()
	for activity in LONG_ACTIVITIES + SHORT_ACTIVITIES:
		while progress.total_rounds() < total and not progress.is_complete(activity):
			progress.count_round(activity)
	return progress

func _test_new_profile() -> void:
	var progress = _progress()
	_check(progress.level("missing_words") == 1 and progress.rounds("missing_words") == 0 and progress.hour_shown() == 0, "a new profile starts at level 1, no rounds, hour 0")
	_check(progress.is_first_visit("hub") and progress.is_first_visit("progress_clock"), "first visit flags start set")
	_check(progress.clear_first_visit("hub") and not progress.is_first_visit("hub") and not progress.clear_first_visit("hub"), "a first visit flag clears once")

func _levels_after(activity: String, count: int) -> Array:
	var progress = _progress()
	var levels = []
	for ii in count:
		progress.count_round(activity)
		levels.append(progress.level(activity))
	return levels

func _test_levels() -> void:
	_check(_levels_after("missing_words", 8) == [1, 2, 2, 2, 2, 3, 3, 3], "levels at cap 8")
	_check(_levels_after("word_blends", 4) == [2, 2, 3, 3], "levels at cap 4")
	var progress = _progress()
	for ii in 8:
		progress.count_round("missing_words")
	_check(not progress.count_round("missing_words") and progress.rounds("missing_words") == 8 and progress.level("missing_words") == 3, "the ninth round changes nothing")
	_check(progress.is_complete("missing_words") and not progress.is_complete("word_blends"), "complete at the cap")
	_check(progress.level("word_problems") == 1 and progress.rounds("word_problems") == 0, "other activities stay")
	_check(not progress.count_round("unknown") and progress.total_rounds() == 8, "an unknown activity counts nothing")

func _test_hours() -> void:
	var progress = _progress()
	var due = []
	var activities = LONG_ACTIVITIES + SHORT_ACTIVITIES
	for activity in activities:
		while not progress.is_complete(activity):
			progress.count_round(activity)
			if progress.due_hour() != 0:
				due.append([progress.total_rounds(), progress.due_hour()])
				progress.mark_hour_shown(progress.due_hour())
				_check(progress.due_hour() == 0, "a shown hour is not due again")
	var expected = []
	for ii in range(1, 13):
		expected.append([ii * 4, ii])
	_check(due == expected, "each hour is due once, at totals 4 to 48")
	var left = [0, 4, 44, 48].map(func(total): return _with_total(total).hours_left())
	_check(left == [12, 11, 1, 1], "hours left")
	progress = _with_total(8)
	progress.count_solved("treehouse")
	_check(progress.solved("treehouse") == 1 and progress.total_rounds() == 8 and progress.hour() == 2, "solved outside games change neither total nor hour")

func _test_paintings() -> void:
	var progress = _with_total(3)
	_check(progress.raise_paintings(4) and progress.total_rounds() == 7 and progress.due_hour() == 1, "paintings raise the total and the hour follows")
	progress.mark_hour_shown(1)
	progress.record.rounds["word_problems"] = 5
	_check(progress.total_rounds() == 12 and progress.due_hour() == 3, "only the hour reached is due")
	progress = _progress()
	progress.count_round("picture_painting")
	progress.record.levels["picture_painting"] = 1
	_check(progress.raise_paintings(3) and progress.rounds("picture_painting") == 3 and progress.level("picture_painting") == 1, "raising leaves the level")
	_check(not progress.raise_paintings(1) and progress.rounds("picture_painting") == 3, "raising never lowers")
	progress.count_round("picture_painting")
	_check(progress.level("picture_painting") == 3, "the next counted round gives the level")

func _test_finished() -> void:
	var progress = _with_total(48)
	progress.mark_hour_shown(11)
	_check(not progress.is_finished() and progress.due_hour() == 12, "48 rounds at hour 11 is not finished")
	progress.mark_hour_shown(12)
	_check(progress.is_finished(), "48 rounds at hour 12 is finished")
	_check(not progress.mark_hour_shown(3) and progress.hour_shown() == 12, "the hour shown never goes back")
	progress = _with_total(47)
	progress.mark_hour_shown(12)
	_check(not progress.is_finished(), "47 rounds is not finished")

func _reload() -> RrfSession:
	return RrfSession.load_from(SAVE_DIRECTORY, _table())

func _test_saving() -> void:
	ShellHarness.clear_directory(SAVE_DIRECTORY)
	var session = _reload()
	_check(not session.count_round("missing_words") and session.painting(0).is_empty() and not session.is_finished(), "nothing changes without a player")
	_check(session.create_profile("Robin") and session.sign_in("Robin") and _reload().active_profile == "Robin", "signing in is saved")
	var changes = [
		func(): return session.count_round("word_blends"),
		func(): return session.count_solved("store"),
		func(): return session.clear_first_visit("hub"),
		func(): return session.set_painting(2, PackedByteArray([1, 2, 3])),
		func(): return session.raise_paintings(),
		func(): return session.mark_hour_shown(1),
	]
	for change in changes:
		_check(change.call() and _reload().to_dictionary() == session.to_dictionary(), "a change is on disk at once and reads back the same")
	var loaded = _reload()
	_check(loaded.level("word_blends") == 2 and loaded.rounds("word_blends") == 1 and loaded.solved("store") == 1 and not loaded.is_first_visit("hub"), "progress reads back")
	_check(loaded.saved_painting_slots() == [2] and loaded.painting(2) == PackedByteArray([1, 2, 3]) and loaded.rounds("picture_painting") == 1, "paintings read back")
	_check(not session.set_painting(4, PackedByteArray([1])), "there are four painting slots")
	session.delete_profile("Robin")
	session.create_profile("Robin")
	session.sign_in("Robin")
	_check(session.saved_painting_slots().is_empty() and session.total_rounds() == 0, "removing a name starts it over")
	ShellHarness.clear_directory(SAVE_DIRECTORY)

func _test_projects() -> void:
	ShellHarness.clear_directory(SAVE_DIRECTORY)
	var session = _reload()
	_check(not session.finish_project() and session.finished_projects() == 0, "no project without a player")
	session.create_profile("Robin")
	session.sign_in("Robin")
	for ii in 6:
		session.finish_project()
	var loaded = _reload()
	_check(loaded.finished_projects() == 6 and loaded.rounds("board_measure") == 4, "projects go on past the rounds and read back")
	var stored = session.to_dictionary()
	_check(RrfProgress.restored({}).projects == 0 and not stored.is_empty(), "a profile without the field starts at 0")
