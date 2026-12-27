extends RefCounted

const Support = preload("res://testing/suites/rrs_overlay_test_support.gd")
const SAVE_DIRECTORY = "user://test_rrs_level_entrances/"
const STEP_MILLISECONDS = 125
const STEP_LIMIT = 800
const IDLE_STEPS = 490
const BOARD_STEPS = 20
const EMPTY_POINT = Vector2i(4, 4)
const RUNWAY_WAY_IN = Vector2i(110, 100)
const SKILLWAY_WAY_IN = Vector2i(560, 200)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(Support.PACK_PATH):
		print("SKIP: no retail pack at " + Support.PACK_PATH)
		return
	var harness = Support.open(runner, SAVE_DIRECTORY)
	_test_runway_openings(runner, harness)
	_test_runway_figures(runner, harness)
	_test_runway_host_waits(runner, harness)
	_test_skillway_openings(runner, harness)
	_test_skillway_hosts(runner, harness)
	_test_help_and_waiting(runner, harness)
	_test_ways_in(runner, harness)
	Support.close(harness)

func _open(harness: Support.Harness, screen_name: String, fields: Dictionary = {}) -> RrsEntranceScreen:
	harness.enter_screen(screen_name, fields)
	harness.advance(STEP_MILLISECONDS + 1)
	return harness.base() as RrsEntranceScreen

func _table(harness: Support.Harness, table_name: String) -> Dictionary:
	return harness.module.words().table(table_name)

func _sounds_of(steps: Array) -> Array:
	return steps.filter(func(entry): return entry.has("sound")).map(func(entry): return entry.sound)

func _hear(harness: Support.Harness, screen: RrsEntranceScreen, line_limit: int = STEP_LIMIT) -> Array:
	var heard: Array = []
	for ii in STEP_LIMIT:
		if not screen.line_queue.is_running() or heard.size() == line_limit:
			break
		if screen.line_queue.current_key != "":
			heard.append(screen.line_queue.current_key)
			harness.host.sound_pool.stop(screen.line_queue.current_handle)
		harness.advance(STEP_MILLISECONDS)
	return heard

func _list_beginning_with(lists: Array, cue: String, number: int = 0) -> Array:
	return _sounds_of(lists.filter(func(steps): return steps[0].cue == cue)[number])

func _test_runway_openings(runner: Node, harness: Support.Harness) -> void:
	var table = _table(harness, RrsAssets.TABLE_RUNWAY_ENTRANCE)
	var wrong: Array = []
	for runway in table.compositions.size():
		var lines: Dictionary = table.places[runway % 3]
		var late = 1 if runway >= int(table.late_from_runway) else 0
		var screen = _open(harness, "runway_entrance", {"runway": runway}) as RrsRunwayEntranceScreen
		for visit in 2:
			var heard = _hear(harness, screen)
			if heard != _sounds_of(lines.greetings[visit]) + _sounds_of(lines.instructions[late][visit]) or screen.shapes.size() != late + 1:
				wrong.append([runway, visit, heard, screen.shapes.size()])
			harness.module.replace_screen("runway_entrance")
			harness.step(2)
			harness.advance(STEP_MILLISECONDS + 1)
			screen = harness.base() as RrsRunwayEntranceScreen
	runner.assert_eq(wrong, [], "every runway greets and instructs, shorter the second time, and shows its shapes")

func _test_runway_figures(runner: Node, harness: Support.Harness) -> void:
	var table = _table(harness, RrsAssets.TABLE_RUNWAY_ENTRANCE)
	var wrong: Array = []
	for runway in 3:
		var screen = _open(harness, "runway_entrance", {"runway": runway}) as RrsRunwayEntranceScreen
		var first_line = screen.line_queue.current_key
		harness.click_at(EMPTY_POINT)
		harness.key(KEY_SPACE)
		if first_line == "" or screen.line_queue.current_key != first_line:
			wrong.append([runway, "an empty click stops the line"])
		var shape = screen.shapes[0]
		harness.click_at(harness.point_on(shape))
		var entry = table.object_lines.filter(func(line): return line.sequence == shape.sheet.key)[0]
		var named = _hear(harness, screen)
		if named != _sounds_of(entry.speech):
			wrong.append([runway, "shape", named])
		screen = _open(harness, "runway_entrance", {"runway": runway}) as RrsRunwayEntranceScreen
		var rest = screen.host_body.held_cel_index
		var sam_point = harness.point_on(screen.sam)
		harness.click_at(sam_point)
		var moved = 0
		for ii in 20:
			harness.advance(STEP_MILLISECONDS)
			moved += 1 if screen.shapes[0].state == TlcActor.ActorState.PLAYING else 0
		if moved == 0 or moved == 20 or screen.host_body.held_cel_index == rest:
			wrong.append([runway, "Sam's click moves the host, then the shape once", moved])
		if _hear(harness, screen) != _list_beginning_with(screen.reminders, "sam"):
			wrong.append([runway, "Sam's reminder"])
		harness.advance(STEP_MILLISECONDS, 20)
		var last_pose = screen.host_body.held_cel_index
		harness.click_at(sam_point)
		_hear(harness, screen)
		harness.advance(STEP_MILLISECONDS, 20)
		if screen.host_body.state != TlcActor.ActorState.HELD or screen.host_body.held_cel_index != last_pose or screen.pose != RrsRunwayEntranceScreen.LAST_POSE:
			wrong.append([runway, "the host stays in his last pose"])
	runner.assert_eq(wrong, [], "the runway's figures answer")

func _test_runway_host_waits(runner: Node, harness: Support.Harness) -> void:
	var screen = _open(harness, "runway_entrance", {"runway": 1}) as RrsRunwayEntranceScreen
	var greeting = screen.line_queue.current_key
	harness.click_at(harness.point_on(screen.host_body))
	var is_deaf = screen.line_queue.current_key == greeting
	harness.key(KEY_TAB)
	harness.advance(STEP_MILLISECONDS, BOARD_STEPS)
	harness.key(KEY_TAB)
	harness.advance(STEP_MILLISECONDS, BOARD_STEPS)
	harness.step(2)
	var was_quiet = harness.top() == screen and not screen.line_queue.is_running()
	harness.click_at(harness.point_on(screen.host_body))
	var instructions = _hear(harness, screen)
	harness.click_at(harness.point_on(screen.host_body))
	var reminder = _hear(harness, screen)
	runner.assert_eq([is_deaf, was_quiet, instructions, reminder], [true, true, _sounds_of(screen.opening_lines), _list_beginning_with(screen.reminders, "host")], "the host is deaf in his greeting, takes up his instructions after the board, and then reminds")

func _test_skillway_openings(runner: Node, harness: Support.Harness) -> void:
	var table = _table(harness, RrsAssets.TABLE_SKILLWAY_ENTRANCE)
	var wrong: Array = []
	for skillway in [0, 1, 2, 14, 29]:
		for rule in 2:
			var bits: Array = []
			bits.resize(table.room_order.size())
			bits.fill(rule)
			var screen = _open(harness, "skillway_entrance", {"skillway": skillway, "skillway_sets": bits})
			var lines: Dictionary = table.rooms[int(table.room_order[skillway])].rules[rule]
			var heard = _hear(harness, screen)
			if heard != _sounds_of(lines.introduction):
				wrong.append([skillway, rule, heard])
	runner.assert_eq(wrong, [], "the introduction is that of the player's rule")

func _test_skillway_hosts(runner: Node, harness: Support.Harness) -> void:
	var screen = _open(harness, "skillway_entrance") as RrsSkillwayEntranceScreen
	var first_line = screen.line_queue.current_key
	for point in [EMPTY_POINT, harness.point_on(screen.host_heads[0]), harness.point_on(screen.host_bodies[0])]:
		harness.click_at(point)
	runner.assert_true(first_line != "" and screen.line_queue.current_key == first_line, "the hosts take no clicks before Sam has spoken")
	harness.click_at(harness.point_on(screen.sam_head))
	var gestures = screen.sam_gesture.state == TlcActor.ActorState.PLAYING
	runner.assert_true(not gestures and _hear(harness, screen) == _list_beginning_with(screen.reminders, "sam"), "Sam answers with his reminder")
	harness.click_at(harness.point_on(screen.host_bodies[0]))
	var waits = screen.is_changing and screen.line_queue.current_key == "" and screen.host_heads[0].drawn_cels.is_empty() and harness.playing(RrsAssets.ENTRANCE_SKILLWAY_HOSTS_SWAP_SOUND)
	var second = _hear(harness, screen)
	var shown = [screen.host_heads, screen.host_bodies].map(func(pair): return pair.map(func(actor): return not actor.drawn_cels.is_empty()))
	runner.assert_true(waits and second == _list_beginning_with(screen.reminders, "second_host") and shown == [[false, true], [false, true]], "a click on the body turns the other host to the front before he speaks")
	harness.click_at(harness.point_on(screen.host_heads[1]))
	runner.assert_true(not screen.is_changing and screen.line_queue.current_key != "", "the head in front answers at once")
	var mouths: Dictionary = {}
	for ii in 16:
		harness.advance(STEP_MILLISECONDS)
		mouths[screen.host_heads[1].event_index] = true
	runner.assert_true(mouths.size() > 2 and screen.host_heads[0].drawn_cels.is_empty(), "and only his mouth moves")

func _test_help_and_waiting(runner: Node, harness: Support.Harness) -> void:
	var skillway = _open(harness, "skillway_entrance") as RrsSkillwayEntranceScreen
	var running = skillway.line_queue.current_key
	harness.key(KEY_F1)
	var keeps_clip = harness.playing(running)
	var heard = _hear(harness, skillway)
	runner.assert_true(keeps_clip and heard == [running] + _sounds_of(skillway.opening_lines), "F1 begins the introduction again after the running clip")
	harness.advance(STEP_MILLISECONDS, IDLE_STEPS)
	runner.assert_eq(_hear(harness, skillway), _list_beginning_with(skillway.reminders, "first_host"), "after a minute the first host reminds first")
	harness.key(KEY_F1)
	runner.assert_eq(_hear(harness, skillway), _sounds_of(skillway.reminders[3]), "F1 then gives the next reminder")
	var runway = _open(harness, "runway_entrance") as RrsRunwayEntranceScreen
	running = runway.line_queue.current_key
	harness.key(KEY_F1)
	runner.assert_eq(_hear(harness, runway), [running] + _sounds_of(runway.opening_lines), "F1 goes on to the runway's instructions")
	harness.advance(STEP_MILLISECONDS, IDLE_STEPS)
	runner.assert_eq(_hear(harness, runway), _sounds_of(runway.reminders[0]), "after a minute comes the first reminder")

func _test_ways_in(runner: Node, harness: Support.Harness) -> void:
	var wrong: Array = []
	for way in [["runway_entrance", RUNWAY_WAY_IN, "runway"], ["runway_entrance", null, "runway"], ["skillway_entrance", SKILLWAY_WAY_IN, "skillway"], ["skillway_entrance", null, "skillway"]]:
		var screen = _open(harness, way[0])
		var place = harness.session().record().place
		var line = screen.line_queue.current_key
		if way[1] == null:
			harness.key(KEY_ENTER)
		else:
			harness.click_at(way[1])
		var transition = harness.top() as RrsTransitionScreen
		if transition == null or transition.destination != way[2] or harness.playing(line) or harness.session().record().place != place:
			wrong.append([way, harness.top_name()])
	runner.assert_eq(wrong, [], "the opening and Enter lead in at once and cut the line")
