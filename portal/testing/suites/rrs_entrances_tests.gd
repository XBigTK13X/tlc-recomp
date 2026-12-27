extends RefCounted

const Support = preload("res://testing/suites/rrs_overlay_test_support.gd")
const SAVE_DIRECTORY = "user://test_rrs_entrances/"
const PRESS_POINT = Vector2(320, 240)
const PICTURE_MILLISECONDS = 125
const SEQUENCE_LIMIT = 40
const TRIPS = [
	["world", 0, {"activity": -1}, "world_first_visit"],
	["world", 0, {"activity": 0}, "world"],
	["skillway_entrance", 0, {}, "skillway_entrance"],
	["runway_entrance", 0, {}, "runway_entrance"],
	["mirror_hall", 0, {}, "mirror"],
	["activity_room", 0, {"activity": 4}, "science_room"],
	["activity_room", 0, {"activity": 1}, "journal_room"],
	["activity_room", 0, {"activity": 10}, "science_room"],
	["activity_room", 0, {"activity": 7}, "email_room"],
	["song", 1, {"world_view": 0}, "songs"],
	["song", 2, {"world_view": 2}, "songs"],
	["progress", 0, {}, "progress"],
	["runway", 0, {}, "other"],
	["skillway", 0, {}, "other"],
	["science", 0, {"activity": 0}, "other"],
	["journal", 0, {"activity": 1}, "other"],
	["email", 0, {"activity": 3}, "other"],
]
const STEP_MILLISECONDS = 84
const STEP_LIMIT = 800
const IDLE_STEPS = 730
const SCIENCE_VISITOR_POINT = Vector2i(263, 261)
const SCIENCE_DOOR_POINT = Vector2i(500, 200)
const SCIENCE_SAM_CORNER = Vector2i(361, 301)
const LANGUAGE_DOOR_POINT = Vector2i(30, 200)
const LANGUAGE_WAY_IN_POINT = Vector2i(300, 250)
const FIRST_SONG_POINT = Vector2i(470, 150)
const SECOND_SONG_POINT = Vector2i(250, 150)
const FLOOR_POINT = Vector2i(400, 420)
const KINDS = {0: "science", 1: "journal", 3: "email"}

func run(runner: Node) -> void:
	if not FileAccess.file_exists(Support.PACK_PATH):
		print("SKIP: no retail pack at " + Support.PACK_PATH)
		return
	var harness = Support.open(runner, SAVE_DIRECTORY)
	_test_trips(runner, harness)
	_test_falling_start(runner, harness)
	_test_silent_picture(runner, harness)
	_test_input(runner, harness)
	_test_order(runner, harness)
	_test_room_openings(runner, harness)
	_test_reward(runner, harness)
	_test_ways_in(runner, harness)
	_test_room_lines(runner, harness)
	_test_open_door(runner, harness)
	_test_waiting(runner, harness)
	_test_tower_room(runner, harness)
	_test_broken_floor(runner, harness)
	Support.close(harness)

func _travel(harness: Support.Harness, destination: String, argument: int = 0, fields: Dictionary = {}) -> RrsTransitionScreen:
	harness.enter_screen("progress", fields)
	harness.module.travel(destination, argument)
	harness.step()
	return harness.top() as RrsTransitionScreen

func _finish(harness: Support.Harness, transition: RrsTransitionScreen) -> void:
	if transition.sound_key != "":
		harness.module.host.sound_pool.stop(harness.module.sound_handles[transition.sound_key])
	harness.advance(PICTURE_MILLISECONDS, SEQUENCE_LIMIT)
	harness.step()

func _test_trips(runner: Node, harness: Support.Harness) -> void:
	var table: Dictionary = harness.module.words().table(RrsAssets.TABLE_TRANSITIONS)
	var wrong: Array = []
	for trip in TRIPS:
		var transition = _travel(harness, trip[0], trip[1], trip[2])
		if transition == null:
			wrong.append([trip[0], "no transition"])
			continue
		var row = table[trip[3]][trip[1] - 1] if trip[3] == "songs" else table[trip[3]]
		var sounds: Array = row.get("sounds", [row.sound] if row.has("sound") else [])
		if not sounds.is_empty() and not (transition.sound_key in sounds and harness.playing(transition.sound_key)):
			wrong.append([trip[0], "sound", transition.sound_key])
		if _shown_pictures(transition) != [row.get("picture", ""), row.get("sequence", "")].filter(func(key): return key != ""):
			wrong.append([trip[0], "picture", _shown_pictures(transition)])
		_finish(harness, transition)
		if harness.module.current_route.name != trip[0] or int(harness.module.current_route.argument) != trip[1]:
			wrong.append([trip[0], "arrival", harness.module.current_route])
	runner.assert_eq(wrong, [], "every trip shows its picture, plays its sound, and arrives")
	harness.enter_screen("progress")
	harness.module.travel("tower_room")
	harness.step()
	runner.assert_eq(harness.top_name(), "tower_room", "a trip without picture and sound is direct")

func _shown_pictures(transition: RrsTransitionScreen) -> Array:
	var shown: Array = []
	if transition.stage.background.texture != null:
		shown.append(transition.stage.background_key)
	for actor in transition.actors():
		if not actor.drawn_cels.is_empty():
			shown.append(actor.sheet.key)
	return shown

func _test_falling_start(runner: Node, harness: Support.Harness) -> void:
	var transition = _travel(harness, "world", 0, {"activity": -1})
	var fall_start = Vector2i(transition.sequence_actor.drawn_cels.back().position)
	runner.assert_true(Rect2i(160, 80, 320, 240).has_point(fall_start), "the fall starts in the middle of the picture")
	harness.advance(PICTURE_MILLISECONDS, SEQUENCE_LIMIT)
	runner.assert_true(harness.top() == transition and not transition.has_left, "the picture stands until the sound has ended")
	transition = _travel(harness, "world", 0, {"activity": -1})
	harness.module.host.sound_pool.stop(harness.module.sound_handles[transition.sound_key])
	harness.advance(PICTURE_MILLISECONDS, 20)
	var early = transition.has_left
	harness.advance(PICTURE_MILLISECONDS, 10)
	runner.assert_true(not early and transition.has_left, "the fall is seen to its end without the sound")

func _test_silent_picture(runner: Node, harness: Support.Harness) -> void:
	var transition = _travel(harness, "runway")
	harness.advance(100, 4)
	var early = transition.has_left
	harness.advance(100, 1)
	runner.assert_true(not early and transition.has_left, "a picture without a sound can be seen before it leaves")

func _test_input(runner: Node, harness: Support.Harness) -> void:
	var transition = _travel(harness, "mirror_hall")
	var sound_key = transition.sound_key
	for keycode in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE, KEY_TAB]:
		harness.key(keycode)
	harness.key(KEY_P, true)
	harness.back()
	runner.assert_true(harness.module.flow.top_screen() == transition and not transition.has_left and harness.exit_count == 0 and harness.playing(sound_key), "keys and back do nothing")
	harness.screens.clear()
	harness.click(PRESS_POINT)
	harness.click(PRESS_POINT)
	harness.advance(PICTURE_MILLISECONDS, 3)
	harness.step(2)
	runner.assert_true(harness.top() is RrsMirrorHallScreen and harness.screens.size() == 1 and not harness.playing(sound_key), "a tap cuts the sound and arrives once")

func _test_order(runner: Node, harness: Support.Harness) -> void:
	harness.enter_screen("progress", {"activity": 4, "world_view": 1})
	var play_order = harness.module.words().play_order()
	var session = harness.session()
	session.record().place = play_order.find_custom(func(entry): return entry.get("screen", "") == RrsProgress.ENTRY_SONG) - 1
	session.advance()
	harness.module.open_stop()
	harness.step()
	var song = harness.top() as RrsTransitionScreen
	runner.assert_true(song != null and song.destination == "song" and song.argument == 1, "the order table leads to the first song")
	_finish(harness, song)
	harness.module.replace_screen("tower_room")
	harness.step()
	session.advance()
	harness.module.open_stop()
	harness.step()
	var world = harness.top() as RrsTransitionScreen
	runner.assert_true(world != null and world.destination == "world" and world.sequence_actor != null, "the next part opens with the falling start")

func _run_until(harness: Support.Harness, condition: Callable) -> bool:
	for ii in STEP_LIMIT:
		if condition.call():
			return true
		harness.advance(STEP_MILLISECONDS)
	return condition.call()

func _open_room(harness: Support.Harness, activity: int, fields: Dictionary = {}, has_work: bool = false) -> RrsActivityRoomScreen:
	var record = {"activity": activity, "stage": activity}
	record.merge(fields)
	harness.enter_screen("tower_room", record)
	if has_work:
		harness.session().unfinished[KINDS[activity]] = {}
	harness.module.replace_screen("activity_room")
	harness.step(2)
	harness.advance(STEP_MILLISECONDS)
	return harness.base() as RrsActivityRoomScreen

func _speech(harness: Support.Harness) -> Dictionary:
	return harness.module.words().table(RrsAssets.TABLE_ROOM_SPEECH)

func _sounds_of(steps: Array) -> Array:
	return steps.filter(func(entry): return entry.has("sound")).map(func(entry): return entry.sound)

func _hear(harness: Support.Harness, room: RrsActivityRoomScreen) -> Array:
	var queue = room.talker.line_queue
	var heard: Array = []
	for ii in STEP_LIMIT:
		if not queue.is_running():
			break
		if queue.current_key != "":
			heard.append(queue.current_key)
			harness.module.host.sound_pool.stop(queue.current_handle)
		harness.advance(STEP_MILLISECONDS)
	return heard

func _music(harness: Support.Harness) -> String:
	return harness.host.use_music_player().current_key()

func _test_room_openings(runner: Node, harness: Support.Harness) -> void:
	var wrong: Array = []
	var speech = _speech(harness)
	var rooms: Array = harness.module.words().table(RrsAssets.TABLE_ACTIVITY_ROOMS).activities
	for activity in KINDS:
		var lines: Dictionary = speech.activities[activity]
		var unfinished = _sounds_of(lines.unfinished_lines[0]) if lines.has("unfinished_lines") else []
		var cases = [
			["fresh", {}, false, _sounds_of(lines.introduction), true],
			["unfinished", {}, true, unfinished, true],
			["finished", {"finished": 1}, false, _sounds_of(speech.reward), false],
			["finished before", {"finished": 1, "rewarded": activity + 1}, false, [], false],
		]
		for entry in cases:
			var room = _open_room(harness, activity, entry[1], entry[2])
			_run_until(harness, func(): return room.reward.phase in [RrsRoomReward.Phase.WAITING, RrsRoomReward.Phase.LINE, RrsRoomReward.Phase.DONE])
			var heard = _hear(harness, room)
			var visitor_waits = room.visitor.state == RrsWorldVisitor.State.WAITING
			harness.advance(STEP_MILLISECONDS)
			if heard != entry[3] or visitor_waits != entry[4] or _music(harness) != rooms[activity].music:
				wrong.append([KINDS[activity], entry[0], heard, visitor_waits, _music(harness)])
	runner.assert_eq(wrong, [], "every room opens with its own lines, visitor, and music")

func _test_reward(runner: Node, harness: Support.Harness) -> void:
	var wrong: Array = []
	for activity in KINDS:
		var room = _open_room(harness, activity, {"finished": 1})
		var reward = room.reward
		harness.click_at(Vector2i(600, 20))
		if not _run_until(harness, func(): return reward.phase == RrsRoomReward.Phase.LINE):
			wrong.append([activity, "a click stops the reward", reward.phase])
		var piece_shown = reward.piece.visible and not reward.piece.drawn_cels.is_empty()
		harness.advance(STEP_MILLISECONDS)
		var line = room.talker.line_queue.current_key
		harness.click_at(Vector2i(600, 20))
		if not piece_shown or reward.phase != RrsRoomReward.Phase.FLIGHT or harness.playing(line):
			wrong.append([activity, "a click on the line starts the flight", piece_shown, reward.phase])
		var last_corner = Vector2i.ZERO
		for ii in STEP_LIMIT:
			if reward.phase != RrsRoomReward.Phase.FLIGHT:
				break
			last_corner = Vector2i(reward.piece.drawn_cels.back().position)
			harness.advance(STEP_MILLISECONDS)
		if (last_corner - RrsAssets.BEZEL_BUTTON_POSITION).length() > 40 or not reward.piece.drawn_cels.is_empty():
			wrong.append([activity, "the piece ends at the button", last_corner])
		if int(harness.session().record().rewarded) != activity + 1:
			wrong.append([activity, "rewarded", harness.session().record().rewarded])
	runner.assert_eq(wrong, [], "the reward plays through and is counted once")

func _test_ways_in(runner: Node, harness: Support.Harness) -> void:
	var wrong: Array = []
	var ways = [[0, SCIENCE_VISITOR_POINT, 0], [1, LANGUAGE_WAY_IN_POINT, 0], [3, LANGUAGE_WAY_IN_POINT, 0], [1, LANGUAGE_WAY_IN_POINT, 1], [3, LANGUAGE_WAY_IN_POINT, 1], [0, null, 0], [1, null, 0], [3, null, 0]]
	for way in ways:
		_open_room(harness, way[0], {"finished": way[2]})
		if way[1] == null:
			harness.key(KEY_ENTER)
		else:
			harness.click_at(way[1])
			if way[0] != 0:
				harness.click_at(LANGUAGE_DOOR_POINT)
				harness.finish_voices()
				harness.advance(STEP_MILLISECONDS)
			harness.step(2)
		var transition = harness.top() as RrsTransitionScreen
		if transition == null:
			wrong.append([way, "transition", harness.top_name()])
			continue
		_finish(harness, transition)
		if harness.top_name() != KINDS[way[0]]:
			wrong.append([way, "arrival", harness.top_name()])
	runner.assert_eq(wrong, [], "each room opens its activity by mouse and by Enter")
	var science = _open_room(harness, 0, {"finished": 1, "rewarded": 1})
	harness.click_at(SCIENCE_VISITOR_POINT)
	runner.assert_true(harness.base() == science and not science.is_locked, "a finished science room does not open again")

func _test_room_lines(runner: Node, harness: Support.Harness) -> void:
	var speech = _speech(harness)
	var lines: Dictionary = speech.activities[0]
	var room = _open_room(harness, 0)
	var spots = {"greetings": SCIENCE_DOOR_POINT, "reward_lines": harness.point_on(room.reward.holder), "sam_lines": SCIENCE_SAM_CORNER}
	var wrong: Array = []
	for field in spots:
		harness.click_at(spots[field])
		var heard = _hear(harness, room)
		if not lines[field].any(func(steps): return _sounds_of(steps) == heard):
			wrong.append([field, heard])
	runner.assert_eq(wrong, [], "door, holder, and Sam answer with their own lines")
	room = _open_room(harness, 0, {"finished": 1, "rewarded": 1})
	harness.click_at(SCIENCE_SAM_CORNER)
	var after = _hear(harness, room)
	runner.assert_true(speech.sam_lines_after_finishing.any(func(steps): return _sounds_of(steps) == after), "Sam has other lines after finishing")
	var plain: Array = []
	for ii in 12:
		harness.click_at(SCIENCE_VISITOR_POINT)
		plain.append(_hear(harness, room)[0])
	var repeats = range(1, plain.size()).filter(func(index): return plain[index] == plain[index - 1])
	runner.assert_true(repeats.is_empty() and plain.all(func(key): return key in speech.already_finished.sounds), "the plain lines never repeat at once")

func _test_open_door(runner: Node, harness: Support.Harness) -> void:
	var wrong: Array = []
	for way in [[0, SCIENCE_DOOR_POINT], [1, LANGUAGE_DOOR_POINT], [3, LANGUAGE_DOOR_POINT], [0, null]]:
		var play_order = harness.module.words().play_order()
		var place = play_order.find_custom(func(entry): return entry.get("screen", "") == RrsProgress.ENTRY_ACTIVITY_ROOM)
		_open_room(harness, way[0], {"finished": 1, "rewarded": way[0] + 1, "place": place})
		if way[1] == null:
			harness.key(KEY_ENTER)
		else:
			harness.click(Vector2(way[1]))
			harness.click_at(way[1])
		var transition = harness.top() as RrsTransitionScreen
		if transition == null or transition.destination != "progress" or int(harness.session().record().activity) != way[0] + 1:
			wrong.append([way, harness.top_name(), harness.session().record().activity])
	runner.assert_eq(wrong, [], "the open door advances once and leads to progress")

func _test_waiting(runner: Node, harness: Support.Harness) -> void:
	var room = _open_room(harness, 1)
	harness.key(KEY_F1)
	runner.assert_true(not room.talker.line_queue.is_running(), "F1 only stops the line")
	harness.advance(STEP_MILLISECONDS, IDLE_STEPS)
	var heard = _hear(harness, room)
	runner.assert_true(_speech(harness).activities[1].reminders.any(func(steps): return _sounds_of(steps) == heard), "a minute of waiting brings a reminder")
	room = _open_room(harness, 0)
	harness.click_at(SCIENCE_SAM_CORNER)
	var mouths: Dictionary = {}
	for ii in 20:
		harness.advance(STEP_MILLISECONDS)
		mouths[room.sam.head.event_index] = true
	harness.key(KEY_SPACE)
	runner.assert_true(mouths.size() > 2 and room.sam.head.event_index == RrsSam.HEAD_REST_EVENT, "Sam's mouth moves with his line and rests when it is cut")

func _enter_tower(harness: Support.Harness, world_view: int) -> RrsTowerRoomScreen:
	var place = harness.module.words().play_order().find_custom(func(entry): return entry.get("screen", "") == RrsProgress.ENTRY_SONG)
	harness.enter_screen("tower_room", {"world_view": world_view, "place": place, "activity": -1, "finished": 0})
	harness.advance(STEP_MILLISECONDS)
	return harness.base() as RrsTowerRoomScreen

func _test_tower_room(runner: Node, harness: Support.Harness) -> void:
	var wrong: Array = []
	var rooms: Array = harness.module.words().table(RrsAssets.TABLE_ACTIVITY_ROOMS).tower
	for world_view in 4:
		var tower = _enter_tower(harness, world_view)
		if tower.row != world_view / 2 or _music(harness) != rooms[world_view / 2].music:
			wrong.append([world_view, tower.row, _music(harness)])
	runner.assert_eq(wrong, [], "the part of the world picks the tower room")
	var tower = _enter_tower(harness, 0)
	for keycode in [KEY_F1, KEY_SPACE, KEY_LEFT]:
		harness.key(keycode)
	for point in [harness.point_on(tower.figures[0]), SECOND_SONG_POINT]:
		harness.click_at(point)
	harness.advance(STEP_MILLISECONDS, IDLE_STEPS)
	runner.assert_true(harness.base() == tower and not tower.is_locked and harness.module.sound_handles.is_empty(), "Sam, other keys, the missing second song, and waiting do nothing")
	for song in [[0, FIRST_SONG_POINT, 1], [2, FIRST_SONG_POINT, 1], [2, SECOND_SONG_POINT, 2]]:
		var place = _enter_tower(harness, song[0]).session().record().place
		harness.click_at(song[1])
		var movie = harness.top() as RrsMovieScreen
		var number = movie.song_number if movie != null else 0
		harness.key(KEY_SPACE)
		if number != song[2] or harness.top_name() != "tower_room" or harness.session().record().place != place:
			wrong.append([song, number, harness.top_name()])
	runner.assert_eq(wrong, [], "the pictures play their songs and lead back")

func _test_broken_floor(runner: Node, harness: Support.Harness) -> void:
	var wrong: Array = []
	for way in [[0, true], [2, false]]:
		var tower = _enter_tower(harness, way[0])
		var place = int(harness.session().record().place)
		if way[1]:
			harness.click_at(FLOOR_POINT)
		else:
			harness.key(KEY_ENTER)
		harness.advance(PICTURE_MILLISECONDS, 10)
		harness.click_at(FLOOR_POINT)
		harness.click_at(FIRST_SONG_POINT)
		harness.back()
		if tower.has_left or harness.top() != tower or harness.session().current_stop().screen != "tower_room" or tower.startled_sam.drawn_cels.is_empty() or not tower.figures[0].drawn_cels.is_empty():
			wrong.append([way, "in the cracks", harness.top_name()])
		harness.advance(PICTURE_MILLISECONDS, 20)
		harness.step(2)
		var transition = harness.top() as RrsTransitionScreen
		if transition == null or transition.sequence_actor == null or int(harness.session().record().place) <= place:
			wrong.append([way, "the fall", harness.top_name()])
			continue
		harness.click_at(FLOOR_POINT)
		if harness.top_name() != "world":
			wrong.append([way, "arrival", harness.top_name()])
	runner.assert_eq(wrong, [], "the floor breaks once and drops Sam into the world")
