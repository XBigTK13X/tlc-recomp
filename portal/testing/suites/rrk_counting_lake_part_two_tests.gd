extends "res://testing/suites/rrk_counting_lake_tests.gd"

const PATH = 5
const SLOW = 1
const FAST = 2
const SPIKE_WALK_MILLISECONDS = 200

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_welcome(runner)
	_test_demo(runner)
	_test_race(runner)
	_test_spike_wins(runner)
	_test_speed_dialog(runner)
	_test_reward(runner)
	_test_bonus(runner)
	_test_level_end(runner)
	_test_closing(runner)
	_test_practice(runner)
	_test_pop(runner)

func _use_speed(speed: int) -> Callable:
	return func(session): session.set_spike_speed(speed)

func _clip_count(harness: Harness, sound_name: String) -> int:
	return harness.clips().count(RrkAssets.counting_lake_sound(sound_name))

func _again_count(harness: Harness) -> int:
	return ["RRDOAGAIN1", "RRDOAGAIN2", "RRDOAGAIN3"].map(func(name): return _clip_count(harness, name)).reduce(func(sum, count): return sum + count)

func _answer_right(harness: Harness) -> void:
	_bubbles_done(harness)
	_moved(harness, _right_indices(harness.screen()))
	harness.press_spot("submit")

func _stage_end_ready(harness: Harness, stage: int) -> void:
	var screen = harness.screen()
	_bubbles_done(harness)
	screen.lake_stage = stage
	screen.rounds_in_stage = RrkCountingLakeScreen.ROUNDS_PER_STAGE - 1
	screen.next_board()
	harness.settle()

func _test_welcome(runner: Node) -> void:
	var harness = _open(runner, 0, _use_speed(SLOW))
	var screen = harness.screen()
	var welcomed = harness.module.session.intro_played(PATH)
	harness.settle()
	var first = ["RRMESS", "RRPICKUP", "RRHURRY1", "MATGLADTOHELP", "MATINSPICKUP", "MATINSCLICKONNET", "MATINSHURRY", "RRREADY"].all(func(name): return _clip_count(harness, name) == 1)
	runner.assert_true(welcomed and first and _clip_count(harness, "MATFIND") == 1, "C7 a first visit plays the welcome lines, sets the flag, then the instruction, RRREADY, and the prompt")
	harness.module.show_screen("skill_site", PATH)
	harness.step(CHANGE_TICKS)
	harness.settle()
	var again = harness.screen()
	runner.assert_true(again != screen and _clip_count(harness, "RRMESS") == 0 and _clip_count(harness, "RRREADY") == 1 and _clip_count(harness, "MATINSPICKUP") == 1 and _clip_count(harness, "MATFIND") == 1, "C7 a later visit skips the welcome but still plays the instruction, RRREADY, and the prompt")
	_close(harness)

func _test_demo(runner: Node) -> void:
	for level in [1, 2, 3, 4]:
		var harness = _open(runner, level)
		var screen = harness.screen()
		var started = harness.play_until(func(): return not screen.board.demo_entries.is_empty()) if level > 1 else true
		if level > 1:
			screen.intro.demo_elapsed = 0
			screen.intro.demo_cue_index = 0
			var cues = RrkCountingLakeRules.demo_cues(level)
			var shown = 0
			var matched = true
			var outlined = 0
			for cue in cues:
				screen.intro.on_tick(int(cue.time_ms) - screen.intro.demo_elapsed)
				var expected = 1 if cue.outline and cue.piece >= 0 else 0
				outlined += 1 if expected == 1 else 0
				matched = matched and screen.board.outlines.size() == expected
				shown += 1
			runner.assert_true(started and matched and screen.board.demo_entries.size() == RrkCountingLakeRules.demo_pieces(level).size(), "C7 level " + str(level) + " demo pieces appear with the example line and the outline follows the cues")
		harness.settle()
		runner.assert_true(started and screen.board.demo_entries.is_empty() and screen.board.outlines.is_empty() and not screen.intro.demo_running, "C7 level " + str(level) + " the demo pieces leave when the example line ends")
		_close(harness)

func _test_race(runner: Node) -> void:
	var harness = _open(runner, 1, _use_speed(SLOW))
	var screen = harness.screen()
	var before = not screen.spike.racing
	_bubbles_done(harness)
	harness.settle()
	var started = screen.spike.racing and screen.spike.spike.visible and screen.spike.spike.frame_time_milliseconds == RrkCountingLakeRules.race_frame_ms(1, 0, SLOW)
	var loop = harness.clips().has(RrkAssets.counting_lake_sound("ARCADESLOW"))
	runner.assert_true(before and started and loop, "C7 the race starts after the prompt at the table frame time with the slow loop")
	_moved(harness, [_wrong_kind_index(screen)])
	harness.press_spot("submit")
	var held = screen.spike.held and screen.spike.spike.paused
	harness.settle()
	runner.assert_true(held and not screen.spike.held and not screen.spike.spike.paused and screen.spike.racing, "C7 the race pauses while judging and resumes when the next prompt ends")
	_close(harness)
	harness = _open(runner, 1)
	harness.settle()
	runner.assert_true(not harness.screen().spike.racing and not harness.screen().spike.is_shown(), "C7 speed 0 never starts the race")
	_close(harness)
	harness = _open(runner, 1, _use_speed(FAST))
	harness.settle()
	runner.assert_true(harness.screen().spike.spike.frame_time_milliseconds == RrkCountingLakeRules.race_frame_ms(1, 0, FAST) and harness.clips().has(RrkAssets.counting_lake_sound("ARCADEFAST")), "C7 fast speed uses the fast frame time and loop")
	_close(harness)

func _test_spike_wins(runner: Node) -> void:
	var harness = _open(runner, 1, _use_speed(SLOW))
	var screen = harness.screen()
	harness.settle()
	screen.lake_stage = 3
	screen.rounds_in_stage = 1
	screen.spike.frame_reached = 100
	var first_round = screen.card_round
	screen.spike.spike.sequence_finished.emit(RrkCountingLakeSpike.ARCADE_SEQUENCE)
	var cleared = screen.board.entries.is_empty() and screen.locked
	var dumped = harness.play_until(func(): return screen.spike.spike.sequence_name == RrkCountingLakeSpike.DUMP_SEQUENCE)
	var slow_dump = screen.spike.spike.frame_time_milliseconds > SPIKE_WALK_MILLISECONDS
	var back = harness.play_until(func(): return screen.spike.spike.sequence_name == "GoBack5")
	var slow_back = screen.spike.spike.frame_time_milliseconds > SPIKE_WALK_MILLISECONDS
	harness.settle()
	runner.assert_true(cleared and dumped and back and _clip_count(harness, "RRDOAGAINSPIKE") == 1 and screen.card_round != first_round, "C7 Spike winning clears the board, dumps, rows back, and deals a new board")
	runner.assert_true(not slow_dump and not slow_back and _clip_count(harness, "RRREADY") == 1, "C7 Spike dumps and rows back at normal speed, and only the prompt follows")
	runner.assert_true(screen.lake_stage == 2 and screen.rounds_in_stage == 0 and harness.module.session.counter(PATH) == 0 and screen.spike.racing, "C7 the stage restarts at the even stage, nothing is saved, and the race starts again")
	_close(harness)

func _test_speed_dialog(runner: Node) -> void:
	var harness = _open(runner, 1)
	var screen = harness.screen()
	harness.settle()
	var first_round = screen.card_round
	harness.press_spot(RrkCountingLakeScreen.SPIKE_SPOT)
	harness.step(CHANGE_TICKS)
	var dialog = harness.module.flow.top_screen() as RrkSpikeSpeedScreen
	runner.assert_true(dialog != null and dialog.speed == 0 and dialog.pointer.placed_position() == Vector2i(231, 268), "C7 the speed dialog opens over the board at the saved speed")
	if dialog == null:
		_close(harness)
		return
	for value in [1, 2, 0, 2]:
		dialog.on_hotspot(RrkSpikeSpeedScreen.button_spot(value))
	var chosen = dialog.speed == 2 and dialog.buttons[2].current_cel == 1 and dialog.buttons[0].current_cel == 0 and dialog.pointer.placed_position() == Vector2i(394, 268) and dialog.highlight != null and harness.module.session.spike_speed() == 2
	runner.assert_true(chosen, "C7 the three buttons move the highlight and the pointer and save the speed")
	dialog.on_hotspot(RrkSpikeSpeedScreen.DONE_SPOT)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.flow.top_screen() == screen and screen.card_round != first_round and screen.seen_speed == 2, "C7 Done closes the dialog and a changed speed deals a new board")
	harness.settle()
	runner.assert_true(screen.spike.racing and _clip_count(harness, "RRREADY") == 1, "C7 the new speed starts the race after the prompt")
	harness.press_spot(RrkCountingLakeScreen.SPIKE_SPOT)
	harness.step(CHANGE_TICKS)
	harness.module.handle_back()
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.flow.top_screen() == screen, "C7 back closes the speed dialog")
	screen.rounds_in_stage = 1
	harness.module.session.set_spike_speed(SLOW)
	harness.step(CHANGE_TICKS)
	runner.assert_true(screen.spike.spike.sequence_name.begins_with(RrkCountingLakeSpike.GO_BACK_PREFIX) and screen.spike.is_shown(), "C7 a new speed sends Spike back to the start")
	harness.settle()
	harness.module.session.set_spike_speed(0)
	harness.step(CHANGE_TICKS)
	runner.assert_true(not screen.spike.is_shown() and screen.rounds_in_stage == 1, "C7 speed 0 hides Spike at once and keeps the finished round")
	_close(harness)

func _test_reward(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	harness.settle()
	_stage_end_ready(harness, 1)
	_answer_right(harness)
	var shown = harness.play_until(func(): return screen.items[0].visible and screen.gopher.visible)
	var saved = harness.module.session.counter(PATH) == 1
	harness.settle()
	var lines = _clip_count(harness, "RRREWARDRAFT") == 1 and _clip_count(harness, "MATTHANKS") == 1 and _clip_count(harness, "RRREWARDFIND") == 1
	runner.assert_true(shown and saved and lines and screen.items[0].current_cel == 0 and not screen.gopher.visible, "C7 a reward saves counter + 1, shows the item cel, and speaks the table lines")
	runner.assert_true(screen.lake_stage == 2 and screen.rounds_in_stage == 0 and _again_count(harness) == 1 and _clip_count(harness, "RRREADY") == 2 and _clip_count(harness, "RRRECYCLESORT") == 1, "C7 the reward recycles, moves to the next stage, and deals again")
	_stage_end_ready(harness, 2)
	_answer_right(harness)
	harness.settle()
	runner.assert_true(screen.lake_stage == 3 and _again_count(harness) == 1 and _clip_count(harness, "RRREADY") == 2, "C7 the first half of a supply ends with the prompt only")
	_close(harness)

func _test_bonus(runner: Node) -> void:
	var harness = _open(runner, 0, func(session): session.set_counter(PATH, 6))
	var screen = harness.screen()
	harness.settle()
	_stage_end_ready(harness, 1)
	_answer_right(harness)
	var cut = harness.play_until(func(): return screen.reward.cut.active and screen.reward.cut.mouth != null)
	var session = harness.module.session
	var owned = session.bonus(PATH) == 1 and session.counter(PATH) == 6
	var spiked = harness.play_until(func(): return screen.reward.cut.spike != null)
	harness.settle()
	runner.assert_true(cut and owned and spiked and not screen.reward.cut.active and _clip_count(harness, "RRSINGSONG") == 1, "C7 the counter 6 bonus saves the flag without a counter change and plays the cut")
	runner.assert_true(screen.lake_stage == 0 and screen.board.entries.size() == screen.card_round.pieces.size() and screen.special_item != null and screen.special_item.visible, "C7 the board returns at stage 0 with the special item shown")
	_close(harness)

func _test_level_end(runner: Node) -> void:
	var prepare = func(session): session.set_counter(PATH, 2)
	var harness = _open(runner, 0, prepare)
	var screen = harness.screen()
	harness.settle()
	_stage_end_ready(harness, 5)
	_answer_right(harness)
	var offered = harness.play_until(func(): return screen.reward.offering)
	runner.assert_true(offered and screen.reward.owl != null and harness.module.session.counter(PATH) == 3 and _clip_count(harness, "MATGOPHERTAKERAFT") == 1 and screen.items.all(func(item): return not item.visible), "C7 the level end shows the owl after the gopher takes the items")
	screen.on_hotspot(RrkCountingLakeReward.DECLINE_SPOT)
	harness.settle()
	runner.assert_true(not screen.reward.offering and screen.level == 2 and screen.lake_stage == 0 and screen.board.entries.size() == screen.card_round.pieces.size() and screen.items[0].current_cel == 1, "C7 a click elsewhere sends the owl away and starts the next level")
	_close(harness)
	harness = _open(runner, 0, prepare)
	screen = harness.screen()
	harness.settle()
	_stage_end_ready(harness, 5)
	_answer_right(harness)
	harness.play_until(func(): return screen.reward.offering)
	screen.reward.owl_elapsed = RrkAssets.COUNTING_LAKE_OWL_MILLISECONDS - TlcSequence.MILLISECONDS_PER_TICK
	screen.on_tick()
	harness.settle()
	runner.assert_true(screen.level == 2 and not screen.reward.offering, "C7 thirty seconds send the owl away and continue at the new level")
	_close(harness)
	harness = _open(runner, 0, prepare)
	screen = harness.screen()
	harness.settle()
	_stage_end_ready(harness, 5)
	_answer_right(harness)
	harness.play_until(func(): return screen.reward.offering)
	screen.on_hotspot(RrkCountingLakeReward.OWL_SPOT)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_route.name == "owl_ride" and harness.module.current_route.path == PATH, "C7 a click on the owl goes to the owl ride")
	_close(harness)

func _test_closing(runner: Node) -> void:
	var prepare = func(session):
		for path_number in range(1, PATH):
			session.set_counter(path_number, 12)
		for path_number in range(1, PATH + 1):
			session.award_bonus(path_number)
		session.set_counter(PATH, 11)
	var harness = _open(runner, 0, prepare)
	var screen = harness.screen()
	harness.settle()
	_stage_end_ready(harness, 5)
	_answer_right(harness)
	harness.play_until(func(): return harness.module.current_route.name == "closing")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_route.name == "closing" and harness.module.session.is_complete(), "C7 a complete collection goes to the closing at the level end")
	_close(harness)

func _test_practice(runner: Node) -> void:
	var harness = _open(runner, 3)
	var screen = harness.screen()
	harness.settle()
	_stage_end_ready(harness, 1)
	_answer_right(harness)
	harness.settle()
	runner.assert_true(harness.module.session.counter(PATH) == 0 and screen.level == 3 and screen.lake_stage == 2 and _clip_count(harness, "RRRECYCLESORT") == 0 and screen.items.all(func(item): return not item.visible), "C7 practice never rewards or saves a counter")
	harness.press_spot(RrkCountingLakeScreen.LIST_SPOT)
	harness.step(CHANGE_TICKS)
	var level_set = harness.module.flow.top_screen() as RrkLevelSetScreen
	runner.assert_true(level_set != null, "C7 practice shows the level set from the list")
	if level_set != null:
		level_set.choose(2)
		harness.module.go_back()
		harness.step(CHANGE_TICKS)
		harness.settle()
		runner.assert_true(screen.level == 2 and screen.lake_stage == 0 and harness.module.session.practice_level(PATH) == 2 and harness.module.session.counter(PATH) == 0, "C7 a changed practice level saves only the practice level and starts over")
	_close(harness)

func _test_pop(runner: Node) -> void:
	var harness = _open(runner, 0, func(session):
		session.pop_allowed = true
		session.set_spike_speed(SLOW))
	var screen = harness.screen()
	_bubbles_done(harness)
	harness.settle()
	var visible_before = screen.board.entries.filter(func(entry): return entry.sprite.visible).size()
	screen.open_pop()
	harness.step(CHANGE_TICKS)
	var hidden = screen.board.entries.all(func(entry): return not entry.sprite.visible) and not screen.spike.spike.visible and screen.spike.spike.paused
	runner.assert_true(visible_before > 0 and hidden and harness.module.flow.top_screen() is RrkPopScreen, "C7 POP hides the pieces and Spike and pauses the race")
	harness.module.go_back()
	harness.step(CHANGE_TICKS)
	var restored = screen.board.entries.filter(func(entry): return entry.sprite.visible).size() == visible_before and screen.spike.spike.visible and not screen.spike.spike.paused
	runner.assert_true(restored and harness.module.flow.top_screen() == screen, "C7 closing POP restores the same board, Spike, and the race")
	_close(harness)
