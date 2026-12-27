extends "res://testing/suites/rrk_diner_lineup_tests.gd"

const OWL_TICKS = 300
const BANJO_CEL = 12
const PRAISES = RrkAssets.DINER_LINEUP_PRAISE_SOUNDS

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_entry(runner)
	_test_delivery(runner)
	_test_reward(runner)
	_test_level_exit(runner)
	_test_bonus(runner)
	_test_owl(runner)
	_test_completion(runner)
	_test_list(runner)
	_test_touch(runner)
	_test_pop(runner)

func _open_at(runner: Node, counter: int) -> Harness:
	return _open(runner, 0, func(session): session.set_counter(2, counter))

func _solve(harness: Harness) -> void:
	Routes.fill_shelf(harness.screen(), harness.screen().board.dealt.answer)

func _rewarding(harness: Harness) -> void:
	var screen = harness.screen()
	screen.rules.reward_step(screen.session().counter(2), false)
	_solve(harness)

func _sound(number: int) -> String:
	return RrkAssets.key(RrkAssets.DINER_LINEUP_LIBRARY, number)

func _spoken(harness: Harness, start: int) -> Array:
	return harness.clips_after(start).filter(func(clip): return not clip.is_empty())

func _test_entry(runner: Node) -> void:
	for visited in [false, true]:
		var harness = _open(runner, 0, func(session):
			if visited:
				session.mark_visited(5), false)
		var screen = harness.screen()
		var asks = [screen.line_clip("ask", "left"), screen.line_clip("ask", "right")]
		var expected = [RrkAssets.DINER_LINEUP_PIERRE_INTRO_SOUND, RrkAssets.DINER_LINEUP_PIERRE_ASK_SOUND] + asks
		expected += [RrkAssets.DINER_LINEUP_MATTIE_INTRO_SOUND, RrkAssets.DINER_LINEUP_PIERRE_CLICK_SOUND]
		if visited:
			expected = [RrkAssets.DINER_LINEUP_PIERRE_AGAIN_SOUND, RrkAssets.DINER_LINEUP_PIERRE_ASK_SOUND] + asks
		harness.press(KEY_ESCAPE)
		runner.assert_true(screen.locked and not screen.leaving, "E1 the entry lines lock input")
		var unlocked = harness.play_until(func(): return not screen.locked)
		runner.assert_true(unlocked and _spoken(harness, 0) == expected, "E1 entry queue, visited %s" % visited)
		var session = harness.module.session
		runner.assert_true(session.visited(5) == visited, "E1 the visit is not yet saved, visited %s" % visited)
		harness.press(KEY_ESCAPE)
		harness.step(CHANGE_TICKS)
		runner.assert_true(session.visited(5), "E1 leaving saves the visit")
		_close(harness)

func _test_delivery(runner: Node) -> void:
	var harness = _open_at(runner, 0)
	var screen = harness.screen()
	var previous = screen.board.dealt
	var start = screen.played_clips.size()
	screen.new_round()
	var voice = screen.upcoming.voice
	runner.assert_true(screen.locked and screen.board.dealt == previous and _spoken(harness, start) == [RrkAssets.DINER_LINEUP_DELIVERY_SOUNDS[voice]], "E2 the delivery sound plays over the old board")
	harness.pool().stop(screen.delivery_handle)
	runner.assert_true(screen.board.dealt != previous and screen.locked, "E2 the items lie out when the delivery ends")
	harness.play_until(func(): return not screen.locked)
	var expected = [RrkAssets.DINER_LINEUP_DELIVERY_SOUNDS[voice], RrkAssets.DINER_LINEUP_AFTER_DELIVERY_SOUNDS[voice], RrkAssets.DINER_LINEUP_PIERRE_ASK_SOUND, screen.line_clip("ask", "left"), screen.line_clip("ask", "right")]
	runner.assert_true(_spoken(harness, start) == expected, "E2 Pierre instructs and asks")
	_close(harness)

func _test_reward(runner: Node) -> void:
	var harness = _open_at(runner, 0)
	var screen = harness.screen()
	var previous = screen.board.dealt
	_solve(harness)
	harness.play_until(func(): return screen.reward.gopher != null)
	runner.assert_true(screen.reward.gopher.sequence_name == "NoReward", "E3 the first correct round does not reward")
	harness.play_until(func(): return screen.board.dealt != previous and not screen.locked)
	runner.assert_true(screen.session().counter(2) == 0 and screen.reward.gopher == null, "E3 a new round follows without a supply")
	_solve(harness)
	harness.play_until(func(): return screen.reward.gopher != null)
	var gopher = screen.reward.gopher
	runner.assert_true(gopher.sequence_name == "Reward" and screen.session().counter(2) == 0, "E3 the second correct round rewards")
	harness.play_until(func(): return screen.session().counter(2) == 1)
	var picture: Dictionary = screen.supplies.sequences["DefSeq"].placements[0]
	runner.assert_true(gopher.placement_index == RrkAssets.DINER_LINEUP_GOPHER_ITEM_FRAME and screen.supplies.visible and screen.supplies.current_cel == int(picture.frame), "E3 the supply saves at placement 15 with its picture")
	var start = screen.played_clips.size()
	previous = screen.board.dealt
	harness.play_until(func(): return screen.reward.exits != null)
	var row: Dictionary = screen.board.table["reward_lines"][0]
	runner.assert_true(_spoken(harness, start) == [_sound(row.pierre), _sound(row.mattie), _sound(row.pierre_again)] and not gopher.visible, "E3 E4 counter 1 lines then a gopher exit")
	runner.assert_true(harness.play_until(func(): return screen.board.dealt != previous and not screen.locked), "E4 a new round follows the gopher exit")
	_close(harness)

func _test_level_exit(runner: Node) -> void:
	for counter in [2, 5]:
		var harness = _open_at(runner, counter)
		var screen = harness.screen()
		_rewarding(harness)
		var start = screen.played_clips.size()
		if counter < 3:
			harness.play_until(func(): return screen.played_clips.has(RrkAssets.DINER_LINEUP_MATTIE_EXIT_SOUND))
			runner.assert_true(not screen.reward.gopher.visible and not screen.supplies.visible, "E4 Mattie speaks after the gopher leaves with the supplies")
		harness.play_until(func(): return screen.reward.owl != null)
		var silent = screen.reward.owl_handle == TlcSoundPool.NO_HANDLE
		harness.play_until(func(): return screen.reward.owl.sequence_name != "FlyIn")
		runner.assert_true(silent and screen.reward.owl.sequence_name == "Talk" and screen.pool.is_active(screen.reward.owl_handle), "E4 the owl flies in silently and calls while it talks, counter %d" % counter)
		var offered = harness.play_until(func(): return screen.reward.offering)
		var announced = screen.played_clips.slice(start).count(RrkAssets.DINER_LINEUP_MATTIE_EXIT_SOUND)
		runner.assert_true(offered and screen.reward.exits == null and not screen.supplies.visible, "E4 counter %d ends the level with the owl" % (counter + 1))
		runner.assert_true(announced == (1 if counter < 3 else 0) and not screen.started_low, "E4 MAT2D09A only for a visit that started below 3, counter %d" % counter)
		_close(harness)

func _test_bonus(runner: Node) -> void:
	var harness = _open_at(runner, RrkProgress.BONUS_TRIGGER_COUNT)
	var screen = harness.screen()
	var session = harness.module.session
	_rewarding(harness)
	harness.play_until(func(): return screen.supplies.current_cel == int(screen.supplies.sequences["DefSeq"].placements[BANJO_CEL].frame))
	runner.assert_true(screen.supplies.visible and session.bonus(2) == 0, "E5 the banjo shows before the flag saves")
	harness.play_until(func(): return screen.leaving)
	runner.assert_true(session.bonus(2) == 1 and session.counter(2) == RrkProgress.BONUS_TRIGGER_COUNT, "E5 the flag saves and the counter stays")
	harness.step(CHANGE_TICKS)
	var cut = harness.module.flow.base_screen() as RrkDinerCutScreen
	runner.assert_true(cut != null and cut.stage.background_key == RrkAssets.DINER_LINEUP_CUT_BACKGROUND and cut.mouth.playing, "E5 the cutscene plays the mouth")
	harness.press(KEY_ESCAPE)
	harness.module.handle_back()
	for ii in FRAME_LIMIT:
		if cut.spike != null:
			break
		cut.advance_animation(FRAME_MILLISECONDS)
	runner.assert_true(cut.spike != null and cut.spike.sequence_name == "Found1" and cut.stage.background_key == RrkAssets.CAMP_COMMON_BACKGROUND, "E5 Spike follows with one bonus item")
	for ii in FRAME_LIMIT:
		if cut.leaving:
			break
		cut.advance_animation(FRAME_MILLISECONDS)
	harness.step(CHANGE_TICKS)
	screen = harness.screen()
	runner.assert_true(screen != null and screen.banjo.visible, "E5 back at the skill site with the banjo")
	screen.finish_speaking()
	harness.press(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_route.name == "entrance", "E5 back still reaches the entrance")
	_close(harness)

func _offer(runner: Node) -> Harness:
	var harness = _open_at(runner, 2)
	_rewarding(harness)
	harness.play_until(func(): return harness.screen().reward.offering)
	return harness

func _test_owl(runner: Node) -> void:
	var harness = _offer(runner)
	var screen = harness.screen()
	harness.press(KEY_ESCAPE)
	harness.module.handle_back()
	runner.assert_true(screen.reward.offering, "E6 back and Escape wait during the offer")
	var owl = screen.reward.owl
	harness.button(Vector2(owl.cel_origin) + Vector2(owl.cel_regions[owl.current_cel].size) / 2.0, true)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_route.name == "owl_ride" and harness.module.current_route.path == 2, "E6 E8 tapping the owl starts the ride")
	_close(harness)
	for way in ["tap", "timeout"]:
		harness = _offer(runner)
		screen = harness.screen()
		var previous = screen.board.dealt
		if way == "tap":
			harness.button(Vector2(20, 100), true)
		else:
			for ii in OWL_TICKS - 1:
				screen.on_tick()
			runner.assert_true(screen.reward.offering, "E6 the offer lasts 30 seconds")
			screen.on_tick()
		runner.assert_true(not screen.reward.offering and screen.locked and screen.reward.owl.sequence_name == "FlyAway", "E6 the owl flies away after %s" % way)
		var dealt = harness.play_until(func(): return screen.board.dealt != previous and not screen.locked)
		runner.assert_true(dealt and screen.reward.owl == null and screen.level_list.current_cel == 1, "E6 a level 2 round follows the %s" % way)
		_close(harness)

func _test_completion(runner: Node) -> void:
	var harness = _open(runner, 0, func(session):
		for path_number in range(1, RrkAssets.PATH_COUNT + 1):
			session.set_counter(path_number, 12)
			session.award_bonus(path_number)
		session.set_counter(2, 11))
	var screen = harness.screen()
	_rewarding(harness)
	harness.play_until(func(): return screen.leaving)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_route.name == "closing", "E6 completion goes to closing")
	_close(harness)

func _test_list(runner: Node) -> void:
	var harness = _open_at(runner, 0)
	harness.screen().on_hotspot(RrkDinerLineupScreen.LIST_SPOT)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.flow.top_screen() is RrkSuppliesListScreen, "E7 the list pushes the supplies list")
	_close(harness)
	harness = _open(runner, 1)
	var screen = harness.screen()
	screen.on_hotspot(RrkDinerLineupScreen.LIST_SPOT)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.flow.top_screen() is RrkLevelSetScreen, "E7 the list pushes level set in practice")
	harness.module.session.set_practice_level(2, 4)
	harness.module.close_overlay()
	harness.step(CHANGE_TICKS)
	harness.play_until(func(): return not screen.locked)
	runner.assert_true(screen.board.dealt.level == 4 and screen.level_list.current_cel == 3, "E7 practice redeals at the new level")
	_close(harness)

func _test_touch(runner: Node) -> void:
	var harness = _open(runner, 1)
	var screen = harness.screen()
	var board = screen.board
	var point = harness.item_point(0)
	harness.button(point, true, InputEvent.DEVICE_ID_EMULATION)
	harness.button(point, false, InputEvent.DEVICE_ID_EMULATION)
	var goal = harness.drop_point(0, point, Target.SHELF, 0)
	harness.button(goal, true, InputEvent.DEVICE_ID_EMULATION)
	harness.button(goal, false, InputEvent.DEVICE_ID_EMULATION)
	runner.assert_true(board.held == EMPTY and board.shelf[0] == 0, "E8 tap then tap places an item")
	var start = screen.played_clips.size()
	harness.button(Vector2(RrkAssets.DINER_LINEUP_GIGGLE_REGION.get_center()), true, InputEvent.DEVICE_ID_EMULATION)
	runner.assert_true(harness.clips_after(start) == [RrkAssets.DINER_LINEUP_GIGGLE_SOUND], "E8 a tap reaches the giggle region")
	_close(harness)

func _test_pop(runner: Node) -> void:
	for moment in ["entry", "praise", "delivery", "play"]:
		var harness = _open(runner, 0, Callable(), moment != "entry")
		var screen = harness.screen()
		var previous = screen.board.dealt
		if moment == "praise":
			_solve(harness)
		elif moment == "delivery":
			screen.new_round()
		screen.open_pop()
		harness.step(CHANGE_TICKS)
		var opened = harness.module.flow.top_screen() is RrkPopScreen
		harness.module.close_overlay()
		harness.step(CHANGE_TICKS)
		var kept = (screen.board.dealt == previous) == (moment != "delivery")
		runner.assert_true(opened and harness.screen() == screen and kept, "E9 POP returns to the board, %s" % moment)
		runner.assert_true(harness.play_until(func(): return not screen.locked), "E9 input returns after POP, %s" % moment)
		_close(harness)
