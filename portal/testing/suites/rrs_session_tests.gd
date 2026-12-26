extends RefCounted

const RETAIL_PACK_PATH = "res://retail/rrs.tlczip"
const SAVE_DIRECTORY = "user://test_rrs_session"
const SEED = 20261225
const RANK_LIMITS = [3000, 6000, 10000, 13000, 17000, 99999]
const WALK_LIMIT = 200

var runner: Node = null

func run(test_runner: Node) -> void:
	runner = test_runner
	_test_new_player()
	_test_doors()
	_test_advance()
	_test_stops()
	_test_reward_and_points()
	_test_rooms_and_runways()
	_test_saving()
	if FileAccess.file_exists(RETAIL_PACK_PATH):
		_test_retail_walks()
	else:
		print("SKIP: the RRS retail pack is needed for the RRS order table walks")

func _check(condition: bool, message: String) -> void:
	runner.assert_true(condition, "RRS progress: " + message)

func _record(changes: Dictionary = {}) -> Dictionary:
	var random = RandomNumberGenerator.new()
	random.seed = SEED
	var record = RrsProgress.new_record(random)
	record.merge(changes, true)
	return record

func _order(names: Array) -> Array:
	return names.map(func(name): return {"skip": 3} if name == "skip" else {"screen": name})

func _door(region: int, from_stage: int, to_stage: int, place: int) -> Dictionary:
	return {"region": region, "open_from_stage": from_stage, "open_to_stage": to_stage, "leads_to": {"play_order_position": place, "skillway_position": 11, "runway": 4, "mirror": 5, "activity": 6}}

func _test_new_player() -> void:
	var record = _record()
	var zeroed = ["place", "world_view", "runway", "skillway", "mirror", "finished", "rewarded", "stage", "total_points", "rank"] + RrsProgress.RESULT_FIELDS
	_check(record.activity == -2 and zeroed.all(func(field): return record[field] == 0), "a new player has the values of the state table")
	_check(record.runway_seen.count(0) == 12 and record.skillway_sets.size() == 30 and record.skillway_sets.has(0) and record.skillway_sets.has(1), "a new player has seen no runway and has random room sets")
	_check(record.skillway_sets == _record().skillway_sets, "the room sets follow the seed")
	RrsProgress.world_opened(record)
	_check(record.activity == 0, "the world's opening sets the activity to 0")
	RrsProgress.returning_sign_in(record)
	_check(record.activity == -1, "a returning player at place 0 gets -1")
	var unopened = _record()
	RrsProgress.returning_sign_in(unopened)
	_check(unopened.activity == -2, "a player with -2 still counts as new")

func _test_doors() -> void:
	var doors = [_door(1001, 0, 3, 1), _door(1007, 8, 12, 53), {"region": 1003}]
	var record = _record()
	_check(RrsProgress.take_door(record, 1001, doors) and [record.skillway, record.runway, record.mirror, record.activity, record.place] == [11, 4, 5, 6, 1], "an open door sets the counters and raises the place")
	record.place = 40
	record.skillway = 2
	_check(RrsProgress.take_door(record, 1001, doors) and record.place == 40 and record.skillway == 11, "a higher place stays")
	var before = record.duplicate(true)
	_check(not RrsProgress.take_door(record, 1007, doors) and not RrsProgress.take_door(record, 1003, doors) and not RrsProgress.take_door(record, 1009, doors) and record == before, "a closed door changes nothing")
	record.stage = 12
	_check(RrsProgress.take_door(record, 1007, doors) and not RrsProgress.take_door(record, 1001, doors), "a door opens only at its stages")

func _test_advance() -> void:
	var order = _order(["runway_entrance", "skillway_entrance", "activity_room", "mirror", "world", "runway_entrance"])
	var record = _record({"activity": -1, "finished": 1})
	_check(not RrsProgress.advance(record, order) and record.runway == 1 and record.place == 1 and record.finished == 1, "a runway advances its counter")
	_check(RrsProgress.advance(record, order) and record.skillway == 2 and record.activity == 0 and record.finished == 0, "the first skillway skips a room and an activity room starts unfinished")
	record.activity = 3
	record.finished = 1
	_check(RrsProgress.advance(record, order) and record.activity == 4 and record.finished == 0, "an activity room advances the activity and a mirror starts unfinished")
	_check(not RrsProgress.advance(record, order) and record.mirror == 1, "a mirror advances its counter")
	var counters = [record.runway, record.skillway, record.mirror, record.activity]
	RrsProgress.advance(record, order)
	_check(counters == [record.runway, record.skillway, record.mirror, record.activity] and record.place == 5, "a world changes no counter")
	record = _record({"skillway": 3, "activity": 5})
	RrsProgress.advance(record, _order(["skillway_entrance", "activity_room"]))
	_check(record.skillway == 4 and record.stage == 5, "later skillways step by one and the stage rises to the activity")
	record = _record({"runway": 11, "skillway": 29, "mirror": 11, "activity": 11})
	for name in ["runway_entrance", "skillway_entrance", "mirror", "activity_room"]:
		record.place = 0
		RrsProgress.advance(record, _order([name, "world"]))
	_check([record.runway, record.skillway, record.mirror, record.activity] == [11, 29, 11, 11], "the counters stop at their last values")
	record = _record({"finished": 1, "stage": 2, "activity": 3})
	_check(not RrsProgress.advance(record, _order(["world", "skip", "world", "world", "activity_room"])) and record.place == 4 and record.finished == 1 and record.stage == 2, "after a skip the finished flag and the stage are left alone")

func _test_stops() -> void:
	var order = _order(["mirror", "song", "world", "closing", "world"])
	var record = _record({"activity": 3, "finished": 1})
	_check(RrsProgress.current_stop(record, order).screen == "mirror_hall", "a mirror entry opens the hall")
	RrsProgress.advance(record, order)
	_check(record.finished == -1 and record.activity == -1, "a song entry is due")
	var songs: Array = []
	var rows: Array = []
	for world_view in 6:
		record.world_view = world_view
		var stop = RrsProgress.current_stop(record, order)
		songs.append(stop.song if stop.screen == "song" else stop.screen)
		rows.append(stop.tower_row)
	_check(songs == [1, 1, 2, 2, "closing", "closing"] and rows == [0, 0, 1, 1, 2, 2], "world views give the songs and tower rows")
	RrsProgress.song_started(record)
	_check(record.finished == 0 and RrsProgress.current_stop(record, order).screen == "tower_room", "a started song leads to the tower room")
	record.place = 3
	_check(RrsProgress.current_stop(record, order).screen == "closing", "a seen closing stays the closing")
	record.place = 4
	record.stage = 12
	_check(RrsProgress.take_door(record, 1007, [_door(1007, 8, 12, 2)]) and record.place == 4 and record.mirror == 5 and RrsProgress.current_stop(record, order).screen == "world", "after the closing a door leads back to the world")

func _test_reward_and_points() -> void:
	var record = _record({"activity": 3, "stage": 3})
	RrsProgress.mark_finished(record)
	RrsProgress.mark_rewarded(record)
	_check(record.finished == 1 and record.rewarded == 4 and record.stage == 3, "a reward raises rewarded before the stage")
	RrsProgress.store_result(record, 40, 60, 40, 100)
	var result = RrsProgress.commit_result(record, RANK_LIMITS)
	_check(record.stage == 4 and result.stage == 4 and result.old_total == 0 and result.total == 140 and result.points_earned == 40 and result.points_possible == 60, "committing adds the points and moves the stage")
	RrsProgress.commit_result(record, RANK_LIMITS)
	_check(record.total_points == 140 and RrsProgress.RESULT_FIELDS.all(func(field): return record[field] == 0), "committing twice adds once")
	record.activity = 0
	RrsProgress.mark_rewarded(record)
	RrsProgress.commit_result(record, RANK_LIMITS)
	_check(record.stage == 4 and record.rewarded == 4, "nothing lowers the stage or rewarded")
	var ranks: Array = []
	for total in [2999, 3000, 5999, 6000, 10000, 13000, 17000]:
		var ranked = _record({"activity_points": total})
		ranks.append(RrsProgress.commit_result(ranked, RANK_LIMITS).rank)
	_check(ranks == [0, 1, 1, 2, 3, 4, 5], "totals give their ranks")
	record = _record({"total_points": 99990, "activity_points": 50, "bonus_points": 200})
	_check(RrsProgress.commit_result(record, RANK_LIMITS).total == 99999 and record.stage == 0, "the total stops at 99,999 and points open nothing")

func _test_rooms_and_runways() -> void:
	var record = _record()
	record.skillway_sets[7] = 0
	RrsProgress.flip_skillway_set(record, 7)
	var first = record.skillway_sets[7]
	RrsProgress.flip_skillway_set(record, 7)
	_check(first == 1 and record.skillway_sets[7] == 0, "a room's set turns over each time")
	_check(not RrsProgress.mark_runway_seen(record, 2) and RrsProgress.mark_runway_seen(record, 2), "a runway's entrance is first once")

func _test_saving() -> void:
	DirAccess.remove_absolute(SAVE_DIRECTORY.path_join(TlcProfileStore.FILE_NAME))
	var words = RrsWords.create({RrsAssets.TABLE_PLAY_ORDER: _order(["activity_room", "mirror", "world"]), RrsAssets.TABLE_PROGRESS: {"rank_limits": RANK_LIMITS}})
	var session = RrsSession.load_from(SAVE_DIRECTORY, words)
	session.random.seed = SEED
	_check(session.add_player("Ada") and session.add_player("Ben") and not session.add_player("Ben") and not session.add_player("abcdefghijklmnop"), "names are unique and at most 15 characters")
	var kept = session.record().duplicate(true)
	session.choose_player("Ada")
	session.mark_finished()
	session.store_result(1, 2, 3, 4)
	session.mark_runway_seen(1)
	session.set_music_enabled(false)
	session.save()
	var saved = session.record().duplicate(true)
	var loaded = RrsSession.load_from(SAVE_DIRECTORY, words)
	_check(loaded.active_profile == "Ada" and loaded.record() == saved and loaded.profiles["Ben"] == kept and loaded.music_enabled, "save and reload keep every field, finished included")
	loaded.unfinished = {"blanks": 2}
	loaded.advance()
	_check(loaded.unfinished.is_empty(), "reaching a mirror drops unfinished work")
	loaded.unfinished = {"blanks": 2}
	loaded.choose_player("Ada")
	_check(loaded.unfinished.is_empty() and loaded.record().place == 1, "signing in drops unfinished work and does not advance")
	loaded.remove_player("Ada")
	var reloaded = RrsSession.load_from(SAVE_DIRECTORY, words)
	_check(not reloaded.has_profile("Ada") and reloaded.profiles["Ben"] == kept, "removing a player erases only their data")

func _test_retail_walks() -> void:
	var words = RrsWords.from_pack(TlcPack.open_path(RETAIL_PACK_PATH))
	var first = _walk(words, [1001, 1004, 1007])
	_check(first.skillway == [0] + range(2, 10) + [10] + range(12, 20) + [20] + range(22, 30), "the first doors give their skillways")
	_check(first.mirror == range(0, 5) + range(4, 9) + range(8, 12), "the first doors give their mirrors")
	_check(first.runway == range(1, 4) + range(5, 8) + range(9, 12), "the first doors give their runways")
	var second = _walk(words, [1002, 1005, 1008])
	_check(second.skillway == range(1, 10) + range(11, 20) + range(21, 30), "the second doors give their skillways")
	_check(second.mirror == range(0, 4) + range(4, 8) + range(8, 11), "the second doors give their mirrors")
	_check(second.runway == range(0, 4) + range(4, 8) + range(8, 12), "the second doors give their runways")
	for walk in [first, second]:
		_check(walk.activity == range(0, 12), "every walk has the twelve activities")
		_check(walk.songs == [25, 51, 76] and walk.stages == [4, 8, 12] and walk.record.place == 77, "the songs and closing come at their places and stages")
	var record: Dictionary = first.record
	var opened = [1001, 1002, 1003, 1004, 1005, 1006, 1007, 1008, 1009].filter(func(region): return RrsProgress.door_is_open(record, RrsProgress.find_door(words.doors(), region)))
	_check(opened == [1007, 1008], "doors 1007 and 1008 stay open at stage 12")
	for stage in [0, 3, 4, 7, 8, 11]:
		record.stage = stage
		opened = words.doors().filter(func(door): return RrsProgress.door_is_open(record, door)).map(func(door): return int(door.region))
		var expected = [1001, 1002] if stage < 4 else ([1004, 1005] if stage < 8 else [1007, 1008])
		_check(opened == expected, "the doors open at stage " + str(stage))

func _walk(words: RrsWords, regions: Array) -> Dictionary:
	var record = _record()
	var visited = {"skillway": [], "mirror": [], "runway": [], "activity": [], "songs": [], "stages": [], "record": record}
	var fields = {"skillway_entrance": "skillway", "mirror_hall": "mirror", "runway_entrance": "runway", "activity_room": "activity"}
	var doors_taken = 0
	for ii in WALK_LIMIT:
		var stop = RrsProgress.current_stop(record, words.play_order())
		if stop.screen == "world":
			if doors_taken == regions.size():
				break
			record.world_view = doors_taken * 2
			RrsProgress.take_door(record, regions[doors_taken], words.doors())
			doors_taken += 1
			continue
		if fields.has(stop.screen):
			visited[fields[stop.screen]].append(record[fields[stop.screen]])
		if stop.screen == "activity_room":
			RrsProgress.mark_rewarded(record)
		if stop.screen == "song" or stop.screen == "closing":
			visited.songs.append(record.place)
			visited.stages.append(record.stage)
			RrsProgress.song_started(record)
		RrsProgress.advance(record, words.play_order())
		RrsProgress.commit_result(record, words.rank_limits())
	return visited
