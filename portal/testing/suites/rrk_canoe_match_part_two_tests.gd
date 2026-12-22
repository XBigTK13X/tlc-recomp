extends "res://testing/suites/rrk_canoe_match_tests.gd"

const OWL_TICKS = 300
const PATH_COUNTERS = 12

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_intro(runner)
	_test_supplies(runner)
	_test_bonus(runner)
	_test_level_exit(runner)
	_test_owl(runner)
	_test_completion(runner)
	_test_list(runner)
	_test_pop(runner)

func _open_at(runner: Node, counter: int, prepare: Callable = Callable()) -> Harness:
	return _open(runner, 0, func(session):
		session.set_counter(1, counter)
		if prepare.is_valid():
			prepare.call(session))

func _solve(harness: Harness) -> void:
	var screen = harness.screen()
	harness.finish(screen.effect_handle)
	screen.reader.stop()
	for pair in Routes.matching_pairs(screen.cards.card_round):
		harness.open(pair[0])
		harness.open(pair[1])

func _until(harness: Harness, condition: Callable) -> bool:
	return Routes.play_reward(harness.screen(), harness.pool(), condition)

func _dealt_again(harness: Harness, previous: RrkCanoeMatchRound) -> bool:
	var screen = harness.screen()
	return _until(harness, func(): return screen.cards.card_round != previous)

func _test_intro(runner: Node) -> void:
	var harness = _open(runner, 0, Callable(), true)
	var screen = harness.screen()
	var readers: Array = RrkAssets.CANOE_MATCH_INTRO_READER_SOUNDS
	harness.press_spot("back")
	harness.press_spot(RrkCanoeMatchCards.spot(0))
	runner.assert_true(screen.locked and harness.module.session.intro_played(1) and _closed(screen, 0), "E1 the first visit locks input and flags the intro at once")
	harness.play_until(func(): return not screen.locked)
	runner.assert_true(screen.played_clips == [readers[0], RrkAssets.CANOE_MATCH_INTRO_MATTIE_SOUND, readers[1]], "E1 Reader, Mattie, then Reader speak")
	_close(harness)
	for practice_level in [0, 1]:
		harness = _open(runner, practice_level)
		screen = harness.screen()
		runner.assert_true(not screen.locked and screen.played_clips == [RrkAssets.CANOE_MATCH_EFFECT_SOUND], "E1 a later visit or practice starts with the new round step")
		_close(harness)

func _test_supplies(runner: Node) -> void:
	for counter in [0, 1, 3, 4, 6, 7, 9, 10]:
		var harness = _open_at(runner, counter, func(session):
			if counter == 6:
				session.award_bonus(1))
		var screen = harness.screen()
		var previous = screen.cards.card_round
		_solve(harness)
		var start = screen.played_clips.size()
		var earned = counter + 1
		var item: Dictionary = screen.supplies.sequences["Item" + str(earned)].placements[0]
		var pictured = _until(harness, func(): return screen.supplies.visible and screen.supplies.current_cel == int(item.frame))
		var saved = RrkSession.load_from(SAVE_DIRECTORY)
		saved.set_active_profile(PLAYER_NAME)
		runner.assert_true(pictured and saved.counter(1) == earned and screen.locked, "E2 counter " + str(counter) + " saves the supply and shows its picture")
		var dealt = _dealt_again(harness, previous)
		var expected: Array = []
		if earned == 1:
			var reader: Array = RrkAssets.CANOE_MATCH_SUPPLY_FIRST_READER_SOUNDS
			var mattie: Array = RrkAssets.CANOE_MATCH_SUPPLY_FIRST_MATTIE_SOUNDS
			expected = [reader[0], mattie[0], reader[1], mattie[1], reader[2]]
		else:
			expected = [RrkAssets.CANOE_MATCH_SUPPLY_READER_SOUNDS[earned - 2], RrkAssets.CANOE_MATCH_SUPPLY_MATTIE_SOUNDS[earned - 2]]
		var lines = harness.clips_after(start).filter(func(clip): return clip != RrkAssets.CANOE_MATCH_EFFECT_SOUND)
		runner.assert_true(dealt and lines.slice(0, expected.size()) == expected and not screen.locked, "E2 counter " + str(earned) + " speaks its lines and deals again")
		runner.assert_true(screen.reward.exits == null and screen.reward.gopher == null and screen.cards.card_round.level == earned / 3 + 1, "E4 counter " + str(earned) + " leaves by a gopher exit at the matching level")
		_close(harness)
	var harness = _open_at(runner, PATH_COUNTERS)
	var screen = harness.screen()
	var previous = screen.cards.card_round
	_solve(harness)
	_until(harness, func(): return screen.reward.gopher != null)
	var refused = screen.reward.gopher.sequence_name == "NoReward"
	runner.assert_true(refused and _dealt_again(harness, previous) and harness.module.session.counter(1) == PATH_COUNTERS, "E2 counter 12 gives no reward")
	_close(harness)

func _test_bonus(runner: Node) -> void:
	var harness = _open_at(runner, RrkProgress.BONUS_TRIGGER_COUNT)
	var screen = harness.screen()
	var previous = screen.cards.card_round
	_solve(harness)
	_until(harness, func(): return screen.reward.gopher != null)
	runner.assert_true(harness.module.session.bonus(1) == 1 and harness.module.session.counter(1) == RrkProgress.BONUS_TRIGGER_COUNT, "E3 the bonus flag saves and the counter stays")
	var mouthed = _until(harness, func(): return screen.reward.mouth != null)
	runner.assert_true(mouthed and screen.stage.background_key == RrkAssets.CANOE_MATCH_REWARD_BACKGROUND and not screen.cards.tarps[0].visible, "E3 the mouth plays on the reward backdrop")
	var found = _until(harness, func(): return screen.reward.spike != null and screen.reward.spike.sequence_name == "Found1")
	runner.assert_true(found and screen.stage.background_key == RrkAssets.CAMP_COMMON_BACKGROUND, "E3 Spike follows with the picture for one bonus item")
	var dealt = _dealt_again(harness, previous)
	runner.assert_true(dealt and screen.stage.background_key == RrkAssets.CANOE_MATCH_BACKGROUND and screen.cards.tarps[0].visible and screen.poem.visible and not screen.supplies.visible, "E3 the board returns with the poem and a new round")
	_close(harness)

func _test_level_exit(runner: Node) -> void:
	for counter in [2, 5]:
		var harness = _open_at(runner, counter)
		var screen = harness.screen()
		_solve(harness)
		var start = screen.played_clips.size()
		var exiting = _until(harness, func(): return screen.reward.gopher != null and screen.reward.gopher.sequence_name == "ExitLevel")
		var offered = _until(harness, func(): return screen.reward.offering)
		var voiced = harness.clips_after(start).has(RrkAssets.CANOE_MATCH_LEVEL_EXIT_SOUND)
		runner.assert_true(exiting and offered and voiced == (counter == 2), "E4 counter " + str(counter + 1) + " leaves by the level exit, with Mattie only at 3")
		_close(harness)

func _offer(runner: Node) -> Harness:
	var harness = _open_at(runner, 2)
	_solve(harness)
	var screen = harness.screen()
	_until(harness, func(): return screen.reward.offering)
	return harness

func _test_owl(runner: Node) -> void:
	var harness = _offer(runner)
	var screen = harness.screen()
	harness.press(KEY_ESCAPE)
	harness.module.handle_back()
	runner.assert_true(screen.reward.offering, "E5 back and Escape wait during the offer")
	harness.press_spot("owl")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_route.name == "owl_ride", "E5 tapping the owl starts the ride")
	_close(harness)
	for way in ["tap", "timeout"]:
		harness = _offer(runner)
		screen = harness.screen()
		var previous = screen.cards.card_round
		if way == "tap":
			harness.press_spot(RrkCanoeMatchCards.spot(0))
		else:
			for ii in OWL_TICKS - 1:
				screen.on_tick()
			runner.assert_true(screen.reward.offering, "E5 the offer lasts 30 seconds")
			screen.on_tick()
		var leaving = screen.reward.owl.sequence_name == "FlyAway" and screen.locked
		var dealt = _dealt_again(harness, previous)
		runner.assert_true(leaving and dealt and not screen.locked and screen.cards.card_round.level == 2 and screen.reward.owl == null, "E5 " + way + " sends the owl away and deals at the new level")
		_close(harness)

func _test_completion(runner: Node) -> void:
	var harness = _open_at(runner, PATH_COUNTERS - 1, func(session):
		for path in range(1, RrkAssets.PATH_COUNT + 1):
			session.set_counter(path, RrkProgress.BONUS_TRIGGER_COUNT)
			session.award_bonus(path)
			session.set_counter(path, PATH_COUNTERS)
		session.set_counter(1, PATH_COUNTERS - 1))
	_solve(harness)
	var screen = harness.screen()
	_until(harness, func(): return screen.leaving)
	harness.step(CHANGE_TICKS)
	var closing = harness.module.current_route.name == "closing"
	runner.assert_true(closing, "E6 completion goes to closing from the level exit")
	_close(harness)

func _test_list(runner: Node) -> void:
	for practice_level in [0, 1]:
		var harness = _open(runner, practice_level)
		var screen = harness.screen()
		var previous = screen.cards.card_round
		harness.press_spot("list")
		harness.step(CHANGE_TICKS)
		var top = harness.module.flow.top_screen()
		var pushed = top is RrkLevelSetScreen if practice_level > 0 else top is RrkSuppliesListScreen
		if practice_level > 0:
			harness.module.session.set_practice_level(1, 3)
		harness.module.close_overlay()
		harness.step(CHANGE_TICKS)
		var kept = screen.cards.card_round == previous
		if practice_level > 0:
			runner.assert_true(pushed and not kept and screen.cards.card_round.level == 3, "E7 the list opens level set and a changed level redeals")
		else:
			runner.assert_true(pushed and kept, "E7 the list opens the supplies and keeps the board")
		_close(harness)

func _test_pop(runner: Node) -> void:
	var harness = _open_at(runner, 0)
	var screen = harness.screen()
	var previous = screen.cards.card_round
	screen.open_pop()
	harness.step(CHANGE_TICKS)
	var opened = harness.module.flow.top_screen() is RrkPopScreen
	harness.module.close_overlay()
	harness.step(CHANGE_TICKS)
	runner.assert_true(opened and harness.screen() == screen and screen.cards.card_round == previous, "E9 the POP pad returns to the same board")
	_close(harness)
