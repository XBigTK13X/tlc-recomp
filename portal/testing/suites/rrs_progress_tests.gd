extends RefCounted

const Support = preload("res://testing/suites/rrs_overlay_test_support.gd")
const SAVE_DIRECTORY = "user://test_rrs_progress/"
const COUNT_DELAY = 126
const COUNT_STEP = 43
const STEP_LIMIT = 2000
const PRESS_POINT = Vector2i(300, 200)

func run(runner: Node) -> void:
	_test_rules(runner)
	if not FileAccess.file_exists(Support.PACK_PATH):
		print("SKIP: no retail pack at " + Support.PACK_PATH)
		return
	var harness = Support.open(runner, SAVE_DIRECTORY)
	_test_layout(runner, harness)
	_test_counting(runner, harness)
	_test_speech(runner, harness)
	_test_leaving(runner, harness)
	_test_keys(runner, harness)
	Support.close(harness)

func _enter(harness: Support.Harness, fields: Dictionary = {}) -> RrsProgressScreen:
	var values = {"points_earned": 80, "points_possible": 100, "activity_points": 30, "bonus_points": 5, "total_points": 100, "rank": 0, "rewarded": 0, "stage": 0}
	values.merge(fields, true)
	harness.enter_screen("progress", values)
	return harness.top() as RrsProgressScreen

func _finish_count(harness: Support.Harness, screen: RrsProgressScreen) -> void:
	for ii in STEP_LIMIT:
		if screen.phase != RrsProgressScreen.Phase.COUNTING:
			return
		harness.advance(COUNT_STEP)

func _hear(harness: Support.Harness, screen: RrsProgressScreen) -> Array:
	var heard: Array = []
	for ii in screen.lines.size() + 1:
		if screen.phase != RrsProgressScreen.Phase.SPEAKING:
			break
		heard.append(screen.line_key)
		harness.finish_voices()
		harness.advance(COUNT_STEP)
	return heard

func _test_rules(runner: Node) -> void:
	var random = RandomNumberGenerator.new()
	random.seed = Support.SEED
	runner.assert_eq(RrsProgressRules.composition_for(24, 100, random), RrsAssets.PROGRESS_LOW_SCORE_COMPOSITION, "below a quarter")
	runner.assert_true(RrsAssets.PROGRESS_COMPOSITIONS.has(RrsProgressRules.composition_for(25, 100, random)), "a quarter")
	runner.assert_eq([RrsProgressRules.count_step(0, 500), RrsProgressRules.count_step(480, 500), RrsProgressRules.count_step(500, 500)], [10, 481, 500], "steps of 10, then 1")
	var table = {"new_rank": [[{"sound": "rank"}]], "first_visit": [{"sound": "first"}], "new_stage": [[{"sound": "stage"}]]}
	runner.assert_eq(RrsProgressRules.speech_for(table, 0, 1, false, true), ["rank"], "rank before first visit")
	runner.assert_eq(RrsProgressRules.speech_for(table, 0, 0, false, true), ["first"], "first visit before stage")
	runner.assert_eq(RrsProgressRules.speech_for(table, 0, 0, true, true), ["stage"], "a new stage")
	runner.assert_eq(RrsProgressRules.speech_for(table, 0, 0, true, false), [], "else nothing")

func _test_layout(runner: Node, harness: Support.Harness) -> void:
	var screen = _enter(harness, {"rewarded": 5, "stage": 4})
	runner.assert_eq(screen.text_rows.map(func(row): return [row.anchor, row.top]), [[442, 120], [442, 150], [510, 210], [590, 210], [510, 240], [590, 240]], "text places")
	runner.assert_eq(screen.marks.size(), 5, "five marks")
	var seen: Array = []
	for ii in 4:
		harness.advance(125)
		seen.append(screen.newest_mark().event_index)
	runner.assert_true(seen.has(6) and seen.has(19), "the newest mark blinks")
	runner.assert_eq(screen.marks[0].event_index, 2, "older marks rest")
	screen = _enter(harness, {"rewarded": 5, "stage": 5, "points_possible": 0, "bonus_points": 0})
	runner.assert_eq(screen.text_rows.map(func(row): return row.top), [120, 120, 150, 150], "without possible points")
	harness.advance(125, 3)
	runner.assert_eq(screen.newest_mark().event_index, 6, "no blink without a new stage")
	screen = _enter(harness, {"bonus_points": -1})
	runner.assert_eq(screen.text_rows.size(), 4, "no line for a negative bonus")
	var sheets = {}
	for ii in 40:
		screen = _enter(harness)
		sheets[screen.composition_key] = screen.figure.sheet.key
	runner.assert_eq([sheets.get(RrsAssets.PROGRESS_COMPOSITIONS[2]), sheets.get(RrsAssets.PROGRESS_LOW_SCORE_COMPOSITION)], [RrsAssets.PROGRESS_FIGURE_SHEETS[3], null], "the third composition shows the fourth sheet")
	screen = _enter(harness, {"points_earned": 1})
	runner.assert_eq(screen.figure.sheet.key, RrsAssets.PROGRESS_FIGURE_SHEETS[2], "the low score composition shows the third sheet")
	harness.advance(125, 80)
	runner.assert_true(screen.figure.state == TlcActor.ActorState.HELD and screen.figure.event_index == screen.figure.current_track().size() - 4, "the figure plays once and holds")

func _test_counting(runner: Node, harness: Support.Harness) -> void:
	var screen = _enter(harness, {"activity_points": 40, "bonus_points": 0})
	var counting = str(screen.table.counting.sound)
	runner.assert_true(harness.host.music_player.current_key() == str(screen.table.music_by_rank.sounds[0]) and harness.host.music_player.is_looping(), "the old rank's music loops")
	runner.assert_eq(screen.score_plate.value, 100, "the plate starts at the old total")
	harness.advance(COUNT_DELAY)
	var values: Array = [screen.score_plate.value]
	runner.assert_true(harness.playing(counting), "the counting sound runs")
	while screen.phase == RrsProgressScreen.Phase.COUNTING and values.size() < STEP_LIMIT:
		harness.advance(COUNT_STEP)
		values.append(screen.score_plate.value)
	runner.assert_eq(values.slice(0, 4), [110, 120, 121, 122], "10 a step, then 1 from 20 left")
	runner.assert_true(values.back() == 140 and values.size() == 22 and not harness.playing(counting), "it ends on the total and the sound stops")

func _test_speech(runner: Node, harness: Support.Harness) -> void:
	var screen = _enter(harness)
	var table = screen.table
	_finish_count(harness, screen)
	runner.assert_eq(_hear(harness, screen), table.first_visit.map(func(entry): return str(entry.sound)), "the first visit")
	harness.module.replace_screen("progress")
	harness.step(2)
	screen = harness.top() as RrsProgressScreen
	_finish_count(harness, screen)
	runner.assert_eq(screen.lines, [], "the first visit only once")
	screen = _enter(harness, {"total_points": 2990})
	harness.session().first_visit_heard = true
	var old_name = screen.rank_text.text
	_finish_count(harness, screen)
	runner.assert_true(screen.lines == table.new_rank[0].map(func(entry): return str(entry.sound)) and screen.rank_text.text == old_name, "a new rank speaks, old name first")
	harness.finish_voices()
	harness.advance(COUNT_STEP)
	runner.assert_true(screen.rank_text.text != old_name and screen.rank_picture.event_index == 3, "the rank changes with the second line")
	screen = _enter(harness, {"rewarded": 2, "stage": 1})
	harness.session().first_visit_heard = true
	_finish_count(harness, screen)
	runner.assert_eq(_hear(harness, screen), table.new_stage[0].map(func(entry): return str(entry.sound)), "a new stage")
	screen = _enter(harness)
	harness.session().first_visit_heard = true
	_finish_count(harness, screen)
	harness.advance(1000, 320)
	runner.assert_true(screen.phase == RrsProgressScreen.Phase.WAITING and harness.top() == screen and screen.line_key == "", "no line while it waits")

func _test_leaving(runner: Node, harness: Support.Harness) -> void:
	for leaving in ["press", KEY_ENTER, KEY_SPACE]:
		var screen = _enter(harness)
		harness.advance(COUNT_DELAY)
		if leaving is String:
			harness.click(Vector2(PRESS_POINT))
		else:
			harness.module.flow.handle_input(Support.EngineTestSupport.key_press(leaving))
		harness.click(Vector2(PRESS_POINT))
		runner.assert_true(screen.has_left, "leaving is asked for")
		harness.step(2)
		runner.assert_eq(harness.top_name(), "transition", "the next stop")
		var record = RrsSession.load_from(SAVE_DIRECTORY, harness.module.words()).profiles[Support.PLAYER]
		runner.assert_eq([int(record.total_points), int(record.points_earned), int(record.activity_points), int(record.bonus_points)], [135, 0, 0, 0], "saved in full, the result cleared")

func _test_keys(runner: Node, harness: Support.Harness) -> void:
	var screen = _enter(harness, {"activity_points": 500})
	harness.advance(COUNT_DELAY)
	harness.key(KEY_TAB)
	runner.assert_eq(harness.top_name(), "progress", "Tab does nothing")
	runner.assert_true(not harness.module.bezel_button.actor.visible, "no bezel button")
	for way in ["escape", "back", "options"]:
		if way == "escape":
			harness.key(KEY_ESCAPE)
		elif way == "back":
			harness.back()
		else:
			harness.key(KEY_P, true)
		var shown = screen.score_plate.value
		runner.assert_eq(harness.top_name(), "options" if way == "options" else "quit_question", way)
		harness.advance(1000, 5)
		runner.assert_eq(screen.score_plate.value, shown, "counting stands still under " + way)
		if way == "options":
			harness.key(KEY_P, true)
		else:
			harness.back()
	harness.advance(COUNT_STEP, 2)
	runner.assert_true(harness.playing(str(screen.table.counting.sound)), "counting goes on afterwards")
