extends RefCounted

const Support = preload("res://testing/suites/rrs_overlay_test_support.gd")
const SAVE_DIRECTORY = "user://test_rrs_bezel/"
const BUTTON_POINT = Vector2i(26, 451)
const OUTSIDE_POINT = Vector2i(200, 150)
const SLIDE_STEP = 34
const SLIDE_STEPS = 8
const BOARD_SCREENS = ["world", "activity_room", "tower_room", "mirror_hall", "runway_entrance", "skillway_entrance", "skillway"]
const PLAIN_SCREENS = ["transition", "song", "closing", "science", "journal", "email", "mirror", "runway"]

func run(runner: Node) -> void:
	if not FileAccess.file_exists(Support.PACK_PATH):
		print("SKIP: no retail pack at " + Support.PACK_PATH)
		return
	_test_rules(runner)
	var harness = Support.open(runner, SAVE_DIRECTORY)
	_test_entry(runner, harness)
	_test_layout(runner, harness)
	_test_slide(runner, harness)
	_test_lines(runner, harness)
	_test_exits(runner, harness)
	_test_plate(runner, harness)
	_test_touch_pad(runner, harness)
	Support.close(harness)

func _open_board(harness: Support.Harness, fields: Dictionary = {}, screen_name: String = "tower_room") -> RrsBezel:
	harness.enter_screen(screen_name, fields)
	harness.click_at(BUTTON_POINT)
	harness.advance(SLIDE_STEP, SLIDE_STEPS)
	return harness.top() as RrsBezel

func _test_rules(runner: Node) -> void:
	runner.assert_eq([RrsBezelRules.points_text(0), RrsBezelRules.points_text(999), RrsBezelRules.points_text(1000), RrsBezelRules.points_text(123456), RrsBezelRules.points_text(-20)], ["0", "999", "1,000", "99,999", "-20"], "points are capped and grouped")
	runner.assert_eq(RrsBezelRules.shown_pictures(5), [0, 1, 2, 3, 4, 5], "pictures 0 to the count")
	runner.assert_eq([RrsBezelRules.slide_position(48, 0, 20), RrsBezelRules.slide_position(8, 0, 20)], [28, 0], "the last step is shorter")

func _test_entry(runner: Node, harness: Support.Harness) -> void:
	for screen_name in BOARD_SCREENS:
		harness.enter_screen(screen_name)
		runner.assert_true(harness.module.bezel_button.actor.visible, screen_name + " shows the button")
		if screen_name == "world":
			continue
		harness.click_at(BUTTON_POINT)
		runner.assert_eq(harness.top_name(), "bezel", screen_name + " opens by the button")
		harness.enter_screen(screen_name)
		harness.key(KEY_TAB)
		runner.assert_eq(harness.top_name(), "bezel", screen_name + " opens by Tab")
	for screen_name in PLAIN_SCREENS:
		harness.enter_screen(screen_name)
		harness.key(KEY_TAB)
		runner.assert_true(harness.top_name() == screen_name and not harness.module.bezel_button.actor.visible, screen_name + " has no board")

func _test_layout(runner: Node, harness: Support.Harness) -> void:
	for count in [0, 5, 12]:
		var bezel = _open_board(harness, {"rewarded": count, "stage": count, "total_points": 1000, "rank": count % 6})
		var view = bezel.view
		for row_index in range(2, view.rows.size()):
			var actor = view.row_actor(row_index)
			runner.assert_eq(actor.base_position, bezel._rest_positions[row_index], "row %d rests at its corner" % row_index)
		for group in [RrsBezel.GROUP_ACTIVITIES, RrsBezel.GROUP_STAGES]:
			var events: Array = bezel.group_rows(group).map(func(row_index): return view.row_actor(row_index).event_index - 1)
			runner.assert_true(events[0] == 0 and events.max() == count and RrsBezelRules.shown_pictures(count).all(func(picture): return events.has(picture)), "%s shows pictures 0 to %d" % [group, count])
		runner.assert_eq(view.row_actor(2).event_index, count % 6 + 2, "the rank picture")
		runner.assert_true(not view.row_actor(0).visible, "the activity plate is not shown")
		runner.assert_eq(bezel.plate.ink_text.text, "1,000", "the total is read on opening")

func _test_slide(runner: Node, harness: Support.Harness) -> void:
	harness.enter_screen("tower_room")
	harness.click_at(BUTTON_POINT)
	var bezel = harness.top() as RrsBezel
	runner.assert_eq([bezel.upper_offset, bezel.lower_offset], [48, 134], "the parts start outside")
	harness.advance(SLIDE_STEP)
	runner.assert_eq([bezel.upper_offset, bezel.lower_offset], [28, 114], "a step is 20 pixels")
	harness.key(KEY_ESCAPE)
	harness.click_at(OUTSIDE_POINT)
	harness.back()
	runner.assert_eq([bezel.state, bezel.then_screen], [RrsBezel.State.SLIDING_IN, ""], "input waits during the slide")
	harness.click_at(BUTTON_POINT)
	runner.assert_eq(bezel.state, RrsBezel.State.SLIDING_OUT, "the button turns the slide round")
	harness.click_at(BUTTON_POINT)
	runner.assert_eq(bezel.state, RrsBezel.State.SLIDING_OUT, "the button does nothing on the way out")
	harness.advance(SLIDE_STEP, SLIDE_STEPS)
	harness.step(2)
	runner.assert_eq(harness.top_name(), "tower_room", "the board leaves")

func _test_lines(runner: Node, harness: Support.Harness) -> void:
	var bezel = _open_board(harness, {"rewarded": 3, "stage": 2})
	var activities = bezel.view.row_actor(bezel.group_rows(RrsBezel.GROUP_ACTIVITIES).back())
	var stages = bezel.view.row_actor(bezel.group_rows(RrsBezel.GROUP_STAGES).back())
	var table = bezel.table
	harness.click_at(harness.point_on(activities))
	runner.assert_true(table.activity_counts[3].sounds.has(bezel.line_key) and harness.playing(bezel.line_key), "the first press counts")
	var first_line = bezel.line_key
	harness.click_at(harness.point_on(stages))
	runner.assert_true(table.about_stages.sounds.has(bezel.line_key) and not harness.playing(first_line), "the second press explains and cuts the first")
	harness.click_at(harness.point_on(stages))
	runner.assert_true(table.stage_counts[2].sounds.has(bezel.line_key), "the third press counts")
	var third_line = bezel.line_key
	harness.key(KEY_A)
	runner.assert_true(not harness.playing(third_line), "any key stops the line")
	harness.click_at(harness.point_on(bezel.plate.actor))
	runner.assert_eq(bezel.line_key, str(table.points.sound), "the total plate speaks")
	bezel = _open_board(harness, {"rewarded": 0})
	harness.click_at(harness.point_on(bezel.view.row_actor(5)))
	runner.assert_true(table.activity_counts[0].sounds.has(bezel.line_key), "reopening starts with a count")

func _test_exits(runner: Node, harness: Support.Harness) -> void:
	for wanted in [["quit_question", 3], ["options", 4]]:
		var bezel = _open_board(harness)
		harness.click_at(harness.point_on(bezel.view.row_actor(wanted[1])))
		runner.assert_eq(harness.top_name(), "bezel", "the board slides out first")
		harness.advance(SLIDE_STEP, SLIDE_STEPS)
		harness.step(2)
		runner.assert_eq(harness.top_name(), wanted[0], "then " + wanted[0])
		runner.assert_true(not harness.module.bezel_button.actor.visible, wanted[0] + " hides the button")
	for pair in [[KEY_ESCAPE, false, "quit_question"], [KEY_P, true, "options"], [KEY_TAB, false, "tower_room"]]:
		_open_board(harness)
		harness.key(pair[0], pair[1])
		harness.advance(SLIDE_STEP, SLIDE_STEPS)
		harness.step(2)
		runner.assert_eq(harness.top_name(), pair[2], "a key leads to " + pair[2])
	_open_board(harness)
	harness.key(KEY_M, true)
	runner.assert_true(not harness.session().music_enabled and harness.top_name() == "bezel", "Ctrl+M switches music on the board")
	_open_board(harness)
	harness.click_at(OUTSIDE_POINT)
	harness.advance(SLIDE_STEP, SLIDE_STEPS)
	harness.step(2)
	runner.assert_eq(harness.top_name(), "tower_room", "a press elsewhere closes")
	harness.enter_screen("world")
	var world = harness.base() as RrsWorldScreen
	harness.advance(SLIDE_STEP * 3, 60)
	var music = harness.host.music_player.current_key()
	world.play_sound(RrsAssets.WORLD_OPENING_SOUND)
	harness.click_at(BUTTON_POINT)
	runner.assert_true(harness.top_name() == "bezel" and not harness.playing(RrsAssets.WORLD_OPENING_SOUND), "opening stops the screen's sounds")
	var idle = world.idle_milliseconds
	harness.advance(1000, 40)
	runner.assert_true(world.idle_milliseconds == idle and harness.host.music_player.current_key() == music and not harness.host.music_player.is_paused(), "the screen stands still and music goes on")

func _test_plate(runner: Node, harness: Support.Harness) -> void:
	harness.enter_screen("activity_room")
	harness.advance(SLIDE_STEP * 3)
	var screen = harness.base()
	screen.score_plate = RrsScorePlate.create(screen, RrsScorePlate.Kind.ACTIVITY, 29990, 20)
	screen.score_plate.add(50)
	runner.assert_eq(screen.score_plate.ink_text.text, "30,000", "the plate shows the new value at once, capped")
	screen.score_plate.add(-30010)
	runner.assert_eq(screen.score_plate.ink_text.text, "-10", "activity points may fall below 0")
	var introduction_ran = screen.talker.line_queue.is_running()
	harness.click_at(harness.point_on(screen.score_plate.actor))
	runner.assert_true(introduction_ran and not screen.talker.line_queue.is_running(), "a press on the plate reaches the screen")
	harness.enter_screen("skillway")
	screen = harness.base()
	screen.score_plate = RrsScorePlate.create(screen, RrsScorePlate.Kind.ACTIVITY, 10, 20)
	harness.click_at(BUTTON_POINT)
	runner.assert_true(not screen.score_plate.is_visible(), "the plate is gone under the board")
	harness.advance(SLIDE_STEP, SLIDE_STEPS)
	harness.key(KEY_TAB)
	harness.advance(SLIDE_STEP, SLIDE_STEPS)
	harness.step(2)
	runner.assert_true(screen.score_plate.is_visible(), "and back after it")

func _test_touch_pad(runner: Node, harness: Support.Harness) -> void:
	harness.enter_screen("world")
	var world = harness.base() as RrsWorldScreen
	var button = Rect2i(RrsAssets.BEZEL_BUTTON_POSITION, RrsAssets.BEZEL_BUTTON_SIZE)
	runner.assert_true(RrsWorldPad.RECTS.values().all(func(rect): return not rect.intersects(button)), "no touch button covers the bezel button")
	RrsWorldPad.add_to(world, true)
	harness.click_at(BUTTON_POINT)
	runner.assert_true(world.pad_buttons.all(func(pad): return not pad.visible), "the board hides the touch buttons")
	harness.advance(SLIDE_STEP, SLIDE_STEPS)
	harness.key(KEY_TAB)
	harness.advance(SLIDE_STEP, SLIDE_STEPS)
	harness.step(2)
	runner.assert_true(world.pad_buttons.all(func(pad): return pad.visible), "and shows them again")
