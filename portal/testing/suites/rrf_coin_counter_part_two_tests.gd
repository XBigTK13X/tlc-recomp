extends RefCounted

const PartOne = preload("res://testing/suites/rrf_coin_counter_tests.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const State = RrfCoinCounterScreen.State
const Phase = RrfCoinCounterReward.Phase

const SCREEN_NAME = "coin_counter"
const OTHER_ACTIVITY = "missing_words"
const NEW_PLAYER = "Ben"
const CHANGE_TICKS = 3
const IDLE_TICKS = 500
const SHOW_TICKS = 80
const PRESENT_TICKS = 25
const FLIGHT_TICKS = 21
const DRAG = Vector2(40, 0)
const BACKGROUND_POINT = Vector2(300, 100)
const STRIP_POINT = Vector2(300, 450)
const COMPLETION_SOUNDS = ["5010", "5011"]
const HINT = "11213"
const SHOW_SOUND = "14514"
const RABBIT_CLIP = "11315"

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PartOne.PACK_PATH):
		print("SKIP: no retail pack at " + PartOne.PACK_PATH)
		return
	for test_name in [
		"_test_first_visit", "_test_hint", "_test_later_greeting", "_test_show", "_test_present",
		"_test_cut_reward", "_test_counting", "_test_hour_and_completion", "_test_finale", "_test_idle",
		"_test_overlays", "_test_board_exit", "_test_question", "_test_touch", "_test_picture",
	]:
		var harness = PartOne.new()._open(runner)
		call(test_name, runner, harness)
		harness.stop()

func _replace(harness: PartOne.Harness) -> void:
	harness.module.replace_screen(SCREEN_NAME)
	harness.step(CHANGE_TICKS)

func _new_player(harness: PartOne.Harness) -> void:
	harness.module.session.create_profile(NEW_PLAYER)
	harness.module.session.sign_in(NEW_PLAYER)

func _count(harness: PartOne.Harness, activity: String, rounds: int) -> void:
	for ii in rounds:
		harness.module.session.count_round(activity)

func _ctrl_p(harness: PartOne.Harness) -> void:
	var chord = EngineTestSupport.key_press(KEY_P)
	chord.ctrl_pressed = true
	harness.module.flow.handle_input(chord)
	harness.step(CHANGE_TICKS)

func _pay_one_coin(harness: PartOne.Harness, stand: int) -> void:
	harness.choose(stand)
	var kind = harness.kinds_held()[0]
	harness.set_price(stand, int(harness.screen().words().table(RrfAssets.TABLE_COIN_COUNTER).values[kind]))
	harness.pay_coin(kind)

func _to_show(harness: PartOne.Harness) -> void:
	for stand in 3:
		_pay_one_coin(harness, stand)
		harness.wait_for(State.CHOOSING)
	_pay_one_coin(harness, 3)
	harness.wait_for(State.SHOW)

func _to_present(harness: PartOne.Harness) -> void:
	_to_show(harness)
	harness.step(SHOW_TICKS)

func _to_picture(harness: PartOne.Harness) -> void:
	_to_present(harness)
	harness.step(PRESENT_TICKS)

func _rounds(harness: PartOne.Harness) -> int:
	return harness.module.session.rounds(SCREEN_NAME)

func _is_first(harness: PartOne.Harness) -> bool:
	return harness.module.session.is_first_visit(SCREEN_NAME)

func _test_first_visit(runner: Node, harness: PartOne.Harness) -> void:
	_new_player(harness)
	_replace(harness)
	var requested = harness.requested()
	runner.assert_true(harness.state() == State.GREETING and requested == ["11208", "11209", "11210", "11211"], "first visit clips " + str(requested))
	harness.click_spot("stand_0")
	harness.key(KEY_SPACE)
	_ctrl_p(harness)
	runner.assert_true(harness.state() == State.GREETING and harness.module.flow.overlays().is_empty() and harness.rules().chosen() == PartOne.NOTHING, "nothing cuts it")
	harness.key(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "store" and _is_first(harness), "leaving early keeps the flag")
	_replace(harness)
	var arrows: Array = []
	var lit: Array = []
	harness.speak_until(func():
		arrows.append(harness.board().arrow_frames[0])
		lit.append(harness.board().lit_stand)
		return harness.state() == State.CHOOSING)
	runner.assert_true(arrows.count(RrfCoinCounterBoard.RED_FRAME) == 6 and arrows.back() == RrfCoinCounterBoard.GREEN_FRAME, "arrows blink " + str(arrows))
	runner.assert_true(range(4).all(func(stand): return lit.count(stand) == 5) and lit.back() == PartOne.NOTHING, "stands light up " + str(lit))
	runner.assert_true(not _is_first(harness) and RrfSession.load_from(PartOne.SAVE_DIRECTORY, harness.module.words().progress_clock()) != null, "flag cleared")

func _test_hint(runner: Node, harness: PartOne.Harness) -> void:
	_new_player(harness)
	_replace(harness)
	harness.wait_for(State.CHOOSING)
	harness.buy(0)
	runner.assert_true(harness.requested().count(HINT) == 1, "the hint after the first choice")
	harness.choose(1)
	runner.assert_true(harness.requested().count(HINT) == 1, "not after the second")
	harness.enter()
	harness.choose(0)
	runner.assert_true(not harness.requested().has(HINT), "not after a later greeting")

func _test_later_greeting(runner: Node, harness: PartOne.Harness) -> void:
	_replace(harness)
	var requested = harness.requested()
	runner.assert_true(harness.state() == State.GREETING and requested.size() == 2 and requested[0] == "11276", "two clips " + str(requested))
	harness.click_spot("stand_0")
	runner.assert_true(harness.state() == State.HAND_UP and harness.rules().chosen() == 0, "a click cuts and chooses")

func _test_show(runner: Node, harness: PartOne.Harness) -> void:
	_to_show(harness)
	var reward = harness.screen().reward
	runner.assert_true(reward.phase == Phase.SHOW and reward.shimmer.is_active() and harness.requested().has(SHOW_SOUND), "shimmer and sound")
	harness.click_spot("machine")
	harness.key(KEY_SPACE)
	_ctrl_p(harness)
	runner.assert_true(reward.phase == Phase.SHOW and harness.module.flow.overlays().is_empty(), "input does nothing")
	harness.step(SHOW_TICKS - CHANGE_TICKS - 1)
	runner.assert_true(reward.phase == Phase.SHOW, "still showing")
	harness.step()
	runner.assert_true(reward.phase == Phase.PRESENT, "80 ticks")
	harness.enter()
	var rounds = _rounds(harness)
	_to_show(harness)
	harness.click(STRIP_POINT)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "store" and _rounds(harness) == rounds, "leaving loses the round")

func _test_present(runner: Node, harness: PartOne.Harness) -> void:
	_to_present(harness)
	var reward = harness.screen().reward
	runner.assert_true(reward.phase == Phase.PRESENT and reward.present_actor == null, "the door first")
	harness.step(2)
	runner.assert_true(reward.present_actor != null and reward.shimmer == null and harness.board().worn.all(func(actor): return not actor.is_active()), "the present flies, the worn things are gone")
	harness.step(FLIGHT_TICKS - 1)
	runner.assert_true(reward.present_actor != null, "still flying")
	harness.step()
	runner.assert_true(reward.present_actor == null and reward.phase == Phase.PRESENT, "21 frames")
	harness.step(2)
	var stage = harness.screen().stage
	runner.assert_true(reward.phase == Phase.PICTURE and stage.palette_key == RrfAssets.COIN_COUNTER_PICTURE_PALETTE and stage.background_key == RrfAssets.COIN_COUNTER_PICTURE_BACKGROUND, "the picture")
	runner.assert_true(reward.cut.rabbit_sheet == "2203" and harness.requested().has(RABBIT_CLIP), "the rabbit and its clip")
	runner.assert_true(not harness.board().cup.visible and reward.cut.rabbit.part_actors[0].visible, "no machine sprites")
	harness.wait_for(State.CHOOSING)
	runner.assert_true(stage.palette_key == RrfAssets.COIN_COUNTER_PALETTE and harness.board().cup.visible, "the machine is back")
	var sheets = range(5).map(func(rounds): return int(harness.rules().present(rounds).sheet))
	runner.assert_true(sheets == [2180, 2182, 2181, 2183, 2180], "sheets by rounds " + str(sheets))

func _test_cut_reward(runner: Node, harness: PartOne.Harness) -> void:
	var rounds = _rounds(harness)
	_to_present(harness)
	var reward = harness.screen().reward
	harness.step(4)
	harness.click_spot("arrow_0")
	runner.assert_true(reward.present_actor == null and reward.phase == Phase.PRESENT and _rounds(harness) == rounds, "the door still closes")
	harness.step(2)
	runner.assert_true(harness.state() == State.CHOOSING and _rounds(harness) == rounds + 1 and not harness.requested().has(RABBIT_CLIP), "no picture, counted")
	runner.assert_true(harness.board().arrow_frames[0] == RrfCoinCounterBoard.PRESSED_FRAME, "the click acts on the new board")
	harness.enter()
	_to_picture(harness)
	harness.key(KEY_SPACE)
	runner.assert_true(harness.state() == State.CHOOSING and not harness.screen().reward.cut.is_shown, "a key ends the picture")
	for way in ["strip", "escape"]:
		harness.enter()
		rounds = _rounds(harness)
		_to_present(harness)
		if way == "strip":
			harness.click(STRIP_POINT)
		else:
			harness.key(KEY_ESCAPE)
		harness.step(PRESENT_TICKS)
		runner.assert_true(harness.module.current_screen == "store" and _rounds(harness) == rounds + 1, way + " counts, then leaves")

func _test_counting(runner: Node, harness: PartOne.Harness) -> void:
	_count(harness, SCREEN_NAME, 2)
	harness.enter()
	_to_picture(harness)
	runner.assert_true(_rounds(harness) == 2 and harness.module.session.level(SCREEN_NAME) == 2, "not counted during the picture")
	harness.wait_for(State.CHOOSING)
	runner.assert_true(_rounds(harness) == 3 and harness.module.session.level(SCREEN_NAME) == 3, "counted after it")
	var levels: Array = harness.screen().words().table(RrfAssets.TABLE_COIN_COUNTER).levels
	var prices: Array = levels[2].prices
	runner.assert_true(range(prices[0][0].size()).any(func(column):
		return range(4).all(func(stand): return prices.any(func(rows): return rows.any(func(row): return int(row[column]) == harness.rules().price(stand))))), "dealt at the new level")

func _heard_after_reward(harness: PartOne.Harness) -> Array:
	var heard: Array = []
	harness.speak_until(func():
		heard.append_array(harness.requested())
		return harness.state() == State.CHOOSING and not harness.screen().talk.is_speaking() or not harness.module.flow.overlays().is_empty())
	return heard

func _test_hour_and_completion(runner: Node, harness: PartOne.Harness) -> void:
	_count(harness, SCREEN_NAME, 2)
	for is_complete in [false, true, true]:
		harness.enter()
		_to_picture(harness)
		var heard = _heard_after_reward(harness)
		runner.assert_true(COMPLETION_SOUNDS.all(func(sound): return heard.has(sound) == is_complete), "completion sounds " + str(is_complete))
	_new_player(harness)
	harness.module.session.clear_first_visit(SCREEN_NAME)
	_count(harness, OTHER_ACTIVITY, 3)
	harness.enter()
	_to_present(harness)
	harness.click_spot("arrow_0")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.flow.top_screen() is RrfHourMovie, "the hour movie is not skipped")
	runner.assert_true(harness.board().arrow_frames[0] == RrfCoinCounterBoard.GREEN_FRAME, "the kept click is dropped")

func _test_finale(runner: Node, harness: PartOne.Harness) -> void:
	for rule in harness.module.session.clock_table.activities:
		_count(harness, rule.activity, int(rule.rounds) - (1 if rule.activity == SCREEN_NAME else 0))
	harness.enter()
	_to_picture(harness)
	var talk = harness.screen().talk
	var heard: Array = []
	harness.speak_until(func():
		heard.append_array(talk.requested)
		return harness.module.current_screen == "finale")
	runner.assert_true(harness.module.current_screen == "finale" and not heard.has(COMPLETION_SOUNDS[0]), "to the finale without sounds " + harness.module.current_screen)

func _test_idle(runner: Node, harness: PartOne.Harness) -> void:
	harness.step(IDLE_TICKS - 1)
	runner.assert_true(harness.state() == State.CHOOSING, "none before")
	harness.step()
	runner.assert_true(harness.state() == State.TALKING_CHOOSING and harness.requested().any(func(clip): return clip in ["11282", "11256"]), "idle while choosing")
	harness.key(KEY_SPACE)
	harness.choose(0)
	harness.click_coin(harness.kinds_held()[0])
	harness.step(IDLE_TICKS)
	runner.assert_true(harness.state() == State.TALKING_PAYING and harness.requested().has("11255") and harness.rules().carried() != PartOne.NOTHING, "nothing paid, the coin stays carried")
	harness.key(KEY_SPACE)
	harness.click_spot("hand")
	harness.set_price(0, 100)
	harness.pay_coin(harness.kinds_held()[0])
	harness.step(2)
	harness.step(IDLE_TICKS)
	runner.assert_true(harness.requested().has("11239"), "something paid")
	harness.enter()
	harness.click_spot("stand_0")
	harness.step(IDLE_TICKS)
	runner.assert_true(not harness.requested().has("11255"), "none while the hand is moving")

func _test_overlays(runner: Node, harness: PartOne.Harness) -> void:
	harness.choose(0)
	harness.click_coin(harness.kinds_held()[0])
	var rules = harness.rules()
	var carried = rules.carried()
	var total = harness.total()
	for way in ["board", "question", "picture", "speaking"]:
		match way:
			"board":
				_ctrl_p(harness)
			"question":
				harness.module.ask_to_leave()
				harness.step(CHANGE_TICKS)
			"picture":
				harness.click_spot("progress")
				harness.step(CHANGE_TICKS)
			"speaking":
				harness.click_spot("machine")
				_ctrl_p(harness)
		runner.assert_true(not harness.module.flow.overlays().is_empty(), way + " opens")
		runner.assert_true(not harness.hand().carried_actor.visible and not harness.module.cursors.is_hidden, way + " hides the coin")
		harness.module.close_overlay_and_resume()
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.hand().carried_actor.visible and harness.module.cursors.is_hidden, way + " brings it back")
		runner.assert_true(harness.state() == State.PAYING and rules.carried() == carried and harness.total() == total and rules.paid() == 0, way + " keeps the board")

func _test_board_exit(runner: Node, harness: PartOne.Harness) -> void:
	for choice in ["exit", "sign_in"]:
		harness.enter()
		_ctrl_p(harness)
		var board = harness.module.flow.top_screen() as RrfOptionsBoard
		board._finish(RrfOptionsRules.Result.SIGN_IN if choice == "sign_in" else RrfOptionsRules.Result.RETURN)
		harness.step(CHANGE_TICKS)
		if choice == "sign_in":
			runner.assert_true(harness.module.current_screen == "sign_in", "sign in")
		else:
			runner.assert_true(harness.module.current_screen == "travel" and harness.module.trip.destination == "hub", "the return movie " + harness.module.current_screen)
			harness.module.flow.base_screen().skip()
			harness.step(CHANGE_TICKS)

func _test_question(runner: Node, harness: PartOne.Harness) -> void:
	var stages = {
		"greeting": func(): _replace(harness),
		"moving": func(): harness.click_spot("stand_0"),
		"show": func(): _to_show(harness),
		"present": func():
			_to_present(harness)
			harness.step(4),
		"picture": func(): _to_picture(harness),
	}
	for stage_name in stages:
		harness.enter()
		stages[stage_name].call()
		var before = harness.state()
		harness.module.ask_to_leave()
		harness.step(CHANGE_TICKS)
		harness.module.close_overlay_and_resume()
		harness.step(CHANGE_TICKS)
		var wanted = State.PAYING if before == State.HAND_UP else State.CHOOSING
		runner.assert_true(harness.wait_for(wanted), stage_name + " goes on")

func _touch(harness: PartOne.Harness, point: Vector2, is_pressed: bool) -> void:
	var event = EngineTestSupport.mouse_press(point)
	event.pressed = is_pressed
	event.device = InputEvent.DEVICE_ID_EMULATION
	harness.module.flow.handle_input(event)

func _tap(harness: PartOne.Harness, point: Vector2) -> void:
	_touch(harness, point, true)
	_touch(harness, point, false)

func _coin_point(harness: PartOne.Harness) -> Vector2:
	var kind = harness.kinds_held()[0]
	return Vector2(harness.hand().coin_position(kind, harness.rules().coins(kind) - 1) + Vector2i(2, 2))

func _test_touch(runner: Node, harness: PartOne.Harness) -> void:
	harness.choose(0)
	harness.set_price(0, 100)
	var rules = harness.rules()
	_tap(harness, _coin_point(harness))
	runner.assert_true(rules.carried() != PartOne.NOTHING, "a tap takes a coin")
	_tap(harness, harness.point_of("slot"))
	runner.assert_true(rules.carried() == PartOne.NOTHING and rules.paid_coins() == 1, "a tap pays")
	var point = _coin_point(harness)
	_touch(harness, point, true)
	_touch(harness, point + DRAG / 4, false)
	runner.assert_true(rules.carried() != PartOne.NOTHING, "a short move is a tap")
	_tap(harness, harness.point_of("hand"))
	runner.assert_true(rules.carried() == PartOne.NOTHING, "a tap puts back")
	for target in ["slot", "hand", "background"]:
		var paid = rules.paid_coins()
		_touch(harness, _coin_point(harness), true)
		_touch(harness, BACKGROUND_POINT if target == "background" else harness.point_of(target), false)
		runner.assert_true((rules.carried() != PartOne.NOTHING) == (target == "background"), "drag to " + target)
		runner.assert_true(rules.paid_coins() == paid + (1 if target == "slot" else 0), "paid after drag to " + target)

func _test_picture(runner: Node, harness: PartOne.Harness) -> void:
	_to_picture(harness)
	harness.wait_for(State.CHOOSING)
	harness.click_spot("progress")
	harness.step(CHANGE_TICKS)
	var picture = harness.module.flow.top_screen() as RrfProgressPicture
	runner.assert_true(picture != null and _rounds(harness) == 1, "the picture opens with the new round")
	runner.assert_true(picture.marks.drawn.filter(func(mark): return mark.activity == SCREEN_NAME).size() == 1, "the new mark is on the picture")
