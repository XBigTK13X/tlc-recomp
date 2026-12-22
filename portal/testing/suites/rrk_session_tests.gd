extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrk_session/"
const PLAYER = "Amy"
const FULL_SITE = 12
const SITE_COUNT = 5

func run(runner: Node) -> void:
	_test_levels(runner)
	_test_counters(runner)
	_test_bonus(runner)
	_test_completion(runner)
	_test_party(runner)
	_test_replay(runner)
	_test_story(runner)
	_test_lenny(runner)
	_test_announcement(runner)
	_test_save_and_reload(runner)
	_test_practice(runner)
	_test_names(runner)
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _session() -> RrkSession:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var session = RrkSession.load_from(SAVE_DIRECTORY)
	session.create_profile(PLAYER)
	session.set_active_profile(PLAYER)
	return session

func _fill_site(session: RrkSession, path: int, count: int) -> void:
	for ii in count:
		session.award_supply(path)

func _complete(session: RrkSession) -> void:
	for path in range(1, SITE_COUNT + 1):
		_fill_site(session, path, FULL_SITE)
		session.award_bonus(path)

func _test_levels(runner: Node) -> void:
	var session = _session()
	var expected: Array = []
	var actual: Array = []
	for supplies in range(0, FULL_SITE + 1):
		session.set_counter(1, supplies)
		actual.append(session.level(1))
		expected.append(supplies / 3 + 1 if supplies < FULL_SITE else 4)
	runner.assert_true(actual == expected and actual[FULL_SITE] == 4, "the site level is supplies/3+1 and 4 at twelve " + str(actual))
	session.set_practice_level(2, 3)
	session.practice = true
	runner.assert_true(session.level(2) == 3 and session.level(1) == 1, "practice returns the saved practice level")

func _test_counters(runner: Node) -> void:
	var session = _session()
	var awards = 0
	for ii in FULL_SITE + 3:
		if session.award_supply(2):
			awards += 1
	runner.assert_true(awards == FULL_SITE and session.counter(2) == FULL_SITE, "award_supply counts to twelve and refuses there")
	runner.assert_true(not session.set_counter(2, -1) and not session.set_counter(2, 14) and session.counter(2) == FULL_SITE, "set_counter rejects below 0 and above 13")
	runner.assert_true(session.set_counter(2, 13) and session.counter(2) == 13 and not session.award_supply(2), "set_counter accepts 13 and awards stay refused")
	runner.assert_true(not session.award_supply(0) and not session.award_supply(6) and session.counter(9) == 0, "unknown paths change nothing")

func _test_bonus(runner: Node) -> void:
	var session = _session()
	_fill_site(session, 1, 5)
	runner.assert_true(not session.bonus_due(1), "no bonus is due before six supplies")
	session.award_supply(1)
	runner.assert_true(session.bonus_due(1), "a bonus is due at counter six")
	runner.assert_true(session.award_bonus(1) and session.bonus(1) == 1 and session.counter(1) == 6 and not session.bonus_due(1), "the bonus sets the flag and keeps the counter")
	runner.assert_true(not session.award_bonus(1), "the bonus is awarded once")
	session.award_supply(1)
	runner.assert_true(session.counter(1) == 7, "the next award is supply seven")

func _test_completion(runner: Node) -> void:
	var session = _session()
	_complete(session)
	runner.assert_true(session.total_collected() == RrkAssets.SUPPLY_TOTAL and session.is_complete(), "twelve counters and five flags make 65 and complete")
	var almost = _session()
	for path in range(1, SITE_COUNT + 1):
		_fill_site(almost, path, FULL_SITE)
	runner.assert_true(almost.total_collected() == 60 and not almost.is_complete(), "sixty supplies alone are not complete")
	almost.set_counter(1, 13)
	almost.award_bonus(1)
	runner.assert_true(almost.total_collected() == 62 and not almost.is_complete(), "complete is exact equality")
	almost.set_counter(1, 12)
	for path in range(2, SITE_COUNT + 1):
		almost.award_bonus(path)
	runner.assert_true(almost.is_complete(), "the fifth flag completes the game")

func _test_party(runner: Node) -> void:
	var session = _session()
	for path in range(1, SITE_COUNT + 1):
		_fill_site(session, path, FULL_SITE)
	for path in range(1, SITE_COUNT):
		session.award_bonus(path)
	runner.assert_true(not session.party_due(), "the party is not due at 64")
	session.award_bonus(SITE_COUNT)
	runner.assert_true(session.party_due(), "the party is due after the bonus that completes the game")
	var last_supply = _session()
	for path in range(1, SITE_COUNT + 1):
		last_supply.award_bonus(path)
		_fill_site(last_supply, path, FULL_SITE if path < SITE_COUNT else FULL_SITE - 1)
	runner.assert_true(not last_supply.party_due(), "the party waits for the last supply")
	last_supply.award_supply(SITE_COUNT)
	runner.assert_true(last_supply.party_due(), "the party is due after the last exit supply")

func _test_replay(runner: Node) -> void:
	var session = _session()
	_complete(session)
	session.mark_intro_played(1)
	session.mark_scene_e_intro_played(2)
	session.set_practice_level(3, 4)
	session.set_music_enabled(false)
	session.set_printing_enabled(false)
	session.set_spike_speed(2)
	session.record().factoid_id = 20
	session.set_library_book(0, [1, 2, 0, 1, 2])
	session.set_library_book(3, [0, 1, 2, 0, 1])
	session.reset_for_replay()
	var record = session.record()
	runner.assert_true(session.total_collected() == 0 and not session.intro_played(1) and record.bonus == [0, 0, 0, 0, 0], "replay zeroes counters, flags, and intro flags")
	runner.assert_true(session.scene_e_intro_played(2) and session.practice_level(3) == 4 and not session.music_enabled() and not session.printing_enabled() and session.spike_speed() == 2, "replay keeps scene E flags, practice levels, and settings")
	runner.assert_true(record.story_ver == 1 and record.factoid_ver == 1 and session.playthrough_is_second(), "replay adds one to both versions")
	runner.assert_true(record.story_id == 12 and record.story_limit == 23, "an odd story version starts at 12 with limit 23")
	runner.assert_true(record.trivia_limit == 20 and record.factoid_id == 0, "an even trivia position restarts at 0 with limit 20")
	runner.assert_true(record.library_books.size() == 16 and record.library_books[0] == [1, 2, 0, 1, 2] and record.library_books.slice(1).all(func(book): return book == [-1, -1, -1, -1, -1]), "replay clears library books 1 to 15 and keeps book 0")
	record.factoid_id = 7
	session.reset_for_replay()
	runner.assert_true(record.story_ver == 2 and record.story_id == 0 and record.story_limit == 11 and record.trivia_limit == 41 and record.factoid_id == 20, "an even story version restarts at 0 and an odd trivia position continues at 20 with limit 41")

func _test_story(runner: Node) -> void:
	var session = _session()
	_fill_site(session, 1, 5)
	runner.assert_true(session.story_due(), "even: story 0 is due at five supplies")
	runner.assert_true(session.next_story_clip() == 1 and not session.story_due(), "playing an update moves the position and clears the due state")
	_fill_site(session, 2, 5)
	runner.assert_true(session.story_due(), "even: story 1 is due at ten supplies")
	session.record().story_id = 11
	for path in range(3, SITE_COUNT + 1):
		_fill_site(session, path, FULL_SITE)
	runner.assert_true(not session.story_due(), "even: nothing is due at the limit")
	runner.assert_true(session.next_story_clip() == 1, "the story clip wraps above the limit")
	var odd = _session()
	odd.record().story_ver = 1
	odd.record().story_limit = 23
	odd.record().story_id = 12
	_fill_site(odd, 1, 5)
	runner.assert_true(odd.story_due(), "odd: position 0 of the second set is due at five supplies")
	runner.assert_true(odd.next_story_clip() == 13 and not odd.story_due(), "odd: the second set starts at clip 13")
	odd.record().story_id = 23
	_complete(odd)
	runner.assert_true(not odd.story_due() and odd.next_story_clip() == 1, "odd: nothing is due at 23 and the clip wraps")

func _test_lenny(runner: Node) -> void:
	var session = _session()
	var clips: Array = []
	for ii in 42:
		clips.append(session.lenny_next(RrkSession.CAMPSITE_TRIVIA_LIMIT))
	runner.assert_true(clips.slice(0, 41) == range(1, 42) and clips[41] == 1, "lenny runs 1 to 41 and wraps")
	var short = _session()
	var short_clips: Array = []
	for ii in 21:
		short_clips.append(short.lenny_next(20))
	runner.assert_true(short_clips.slice(0, 20) == range(1, 21) and short_clips[20] == 1, "lenny wraps at 20 with limit 20")

func _test_announcement(runner: Node) -> void:
	var session = _session()
	runner.assert_true(session.announcement_code() == RrkProgress.ANNOUNCE_NONE, "a missing snapshot announces nothing")
	session.take_departure_snapshot(3)
	runner.assert_true(session.announcement_code() == RrkProgress.ANNOUNCE_NONE, "nothing new announces nothing")
	session.award_supply(3)
	runner.assert_true(session.announcement_code() == 3, "a gained supply announces the path")
	session.take_departure_snapshot(2)
	session.award_bonus(2)
	runner.assert_true(session.announcement_code() == 2 + RrkProgress.ANNOUNCE_BONUS_OFFSET, "a bonus change announces path plus five")
	_fill_site(session, 4, FULL_SITE)
	session.take_departure_snapshot(4)
	runner.assert_true(session.announcement_code() == RrkProgress.ANNOUNCE_SITE_FULL, "a full site announces eleven")

func _test_save_and_reload(runner: Node) -> void:
	var session = _session()
	_fill_site(session, 1, 7)
	session.award_bonus(2)
	session.mark_intro_played(5)
	runner.assert_true(session.clear_intro_played(5) and not session.intro_played(5), "an intro flag can be cleared")
	session.mark_intro_played(3)
	session.mark_scene_e_intro_played(4)
	session.set_practice_level(5, 2)
	session.set_music_enabled(false)
	session.set_printing_enabled(false)
	session.set_spike_speed(3)
	session.lenny_next(20)
	session.record().story_ver = 1
	session.record().story_limit = 23
	session.record().story_id = 15
	session.record().trivia_limit = 41
	session.record().visited[4] = 1
	session.record().library_books[2] = [1, 2, 3, 4, 5]
	session.save()
	var before = session.record().duplicate(true)
	var loaded = RrkSession.load_from(SAVE_DIRECTORY)
	loaded.set_active_profile(PLAYER)
	var after = loaded.record()
	var same = true
	for key in before:
		if key != "created_at" and not _equal(before[key], after.get(key)):
			same = false
	runner.assert_true(same and loaded.counter(1) == 7 and loaded.bonus(2) == 1, "save and reload keeps every key")
	runner.assert_true(after.story_limit == 23 and loaded.story_id() == 15, "load recomputes the story limit from the story version")

func _equal(first: Variant, second: Variant) -> bool:
	if first is Array and second is Array:
		if first.size() != second.size():
			return false
		for ii in first.size():
			if not _equal(first[ii], second[ii]):
				return false
		return true
	return first == second

func _test_practice(runner: Node) -> void:
	var session = _session()
	_fill_site(session, 1, 6)
	session.lenny_next(20)
	session.next_story_clip()
	var before = session.record().duplicate(true)
	session.practice = true
	var changed = session.award_supply(1) or session.award_bonus(1) or session.set_counter(1, 9) or session.lenny_next(20) != 0 or session.next_story_clip() != 0 or session.story_due() or session.bonus_due(1)
	session.set_practice_level(1, 4)
	var after = session.record().duplicate(true)
	runner.assert_true(not changed and after.practice_levels[0] == 4, "practice refuses progress writes and keeps the practice level")
	after.practice_levels[0] = before.practice_levels[0]
	runner.assert_true(_equal(before, after), "practice leaves counters, flags, trivia, and story positions alone")

func _test_names(runner: Node) -> void:
	var session = _session()
	runner.assert_true(session.create_profile("Fifteen letters!") == false and session.create_profile("Fifteen letters") and session.create_profile("Ann Lee"), "names hold at most fifteen characters and may hold spaces")
	runner.assert_true(not session.create_profile(PLAYER), "a repeated name is refused")
