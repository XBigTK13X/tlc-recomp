extends RefCounted

const Rr1TestSupport = preload("res://testing/suites/rr1_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const MATCH_INTRO_SCREEN = "res://game/rr1/match/match_intro_screen.gd"
const MATCH_SCREEN = "res://game/rr1/match/match_screen.gd"
const STEP_LIMIT = 600
const PROFILE = Rr1TestSupport.PANEL_TEST_PROFILE
const RABBIT_POINT = Vector2(60, 40)
const MAT_POINT = Vector2(440, 70)
const PLAY_BUTTON_POINT = Vector2(440, 362)

func run(runner: Node) -> void:
	if Rr1TestSupport.EngineTestSupport.retail_pack() == null:
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_demo(runner)
	_test_demo_skip(runner)
	_test_full_round(runner)
	_test_mismatch_and_buffered_click(runner)
	_test_all_levels(runner)
	_test_hint_rabbit_mat_escape(runner)
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "Match logs no errors " + str(errors))

func _start(runner: Node, save_name: String, level: int = 1):
	var harness = Rr1TestSupport.start(runner, save_name, [PROFILE])
	harness.module.session.set_active_profile(PROFILE)
	harness.module.session.set_level(PROFILE, "match", level)
	harness.module.session.hub_greeted = true
	harness.goto_activity("match")
	return harness

func _start_play(runner: Node, save_name: String, level: int = 1):
	var harness = _start(runner, save_name, level)
	harness.press(KEY_ESCAPE)
	harness.step_until(func(): return harness.base_script() == MATCH_SCREEN and harness.base().is_accepting(), STEP_LIMIT)
	return harness

func _door_point(slot: int) -> Vector2:
	return Vector2(MatchBoard.door_rect(slot).get_center())

func _wait_state(harness, state: int) -> bool:
	return harness.step_until(func(): return harness.base().play_state == state, STEP_LIMIT) >= 0

func _slots_by_pair(screen) -> Dictionary:
	var by_pair = {}
	for card in screen.dealt_cards():
		by_pair[card.pair_index] = by_pair.get(card.pair_index, []) + [card.slot]
	return by_pair

func _test_demo(runner: Node) -> void:
	var harness = _start(runner, "match_demo")
	var intro = harness.base()
	runner.assert_true(harness.base_script() == MATCH_INTRO_SCREEN and harness.module.stage.palette_key == Rr1Assets.MATCH_PALETTE and harness.module.stage.background_key == Rr1Assets.MATCH_BACKGROUND, "the Match portal opens the demo on palette and background 2000")
	var closed_doors = intro.board.doors.filter(func(door): return door.is_active() and door.state == TlcActor.ActorState.IDLE and door.base_position == Rr1Assets.MATCH_DOOR_POSITIONS[intro.board.doors.find(door)])
	runner.assert_true(closed_doors.size() == MatchRules.SLOT_COUNT and intro.play_button.base_position == Rr1Assets.DEMO_PLAY_GAME_BUTTON_POSITION and intro.body.sheet.key == Rr1Assets.MATCH_RABBIT_POINTING_BODY, "the demo shows 10 closed doors, the pointing Rabbit, and the Play Game button")
	runner.assert_true(not harness.sounds.is_empty() and Rr1Assets.MATCH_ENTRY_LINES.has(harness.sounds[0]), "the demo starts with an entry line " + str(harness.sounds))
	var first_slot_opened = harness.step_until(func(): return intro.board.door(intro.FIRST_SLOT).state == TlcActor.ActorState.HELD, STEP_LIMIT) >= 0
	var level_lines = harness.sounds.filter(func(key): return key == Rr1Assets.MATCH_LEVEL_INSTRUCTIONS[0] or key == Rr1Assets.MATCH_LEVEL_HINTS[0])
	runner.assert_true(first_slot_opened and level_lines == [Rr1Assets.MATCH_LEVEL_INSTRUCTIONS[0], Rr1Assets.MATCH_LEVEL_HINTS[0]] and intro.body.state == TlcActor.ActorState.HELD, "the demo says the level instructions and hint, points, then opens door 3")
	var removed = harness.step_until(func(): return not intro.board.door(intro.FIRST_SLOT).is_active() and not intro.board.door(intro.SECOND_SLOT).is_active(), STEP_LIMIT) >= 0
	runner.assert_true(removed and harness.base() == intro, "the demo opens door 0, animates the pair, and removes both doors")
	var finish_ticks = intro.FINISH_DELAY_MS / TlcSequence.MILLISECONDS_PER_TICK
	var demo_group = intro.group_index
	var arrived = harness.step_until(func(): return harness.base_script() == MATCH_SCREEN, STEP_LIMIT)
	runner.assert_true(arrived >= finish_ticks - 1, "the demo waits 2000 ms after the pair, then starts play (" + str(arrived) + " ticks)")
	var play = harness.base()
	runner.assert_true(play.group_index == demo_group and play.is_accepting() and play.rules.matches == 0, "play keeps the demo's word group and waits for the first card")
	harness.stop()

func _test_demo_skip(runner: Node) -> void:
	for input in ["button", "escape"]:
		var harness = _start(runner, "match_skip")
		harness.step(3)
		if input == "button":
			harness.click(PLAY_BUTTON_POINT)
		else:
			harness.press(KEY_ESCAPE)
		harness.step()
		runner.assert_true(harness.base_script() == MATCH_SCREEN, "the demo " + input + " skips to play")
		harness.stop()

func _test_full_round(runner: Node) -> void:
	var harness = _start_play(runner, "match_round", 1)
	var screen = harness.base()
	var play = screen.board
	var by_pair = _slots_by_pair(screen)
	runner.assert_true(screen.mat.base_position == Rr1Assets.MATCH_MAT_POSITION and screen.body.base_position == Rr1Assets.MATCH_RABBIT_BODY_POSITION and screen.head.base_position == Rr1Assets.MATCH_RABBIT_TALKING_HEAD_POSITION and screen.head.layer == screen.HEAD_LAYER, "play shows Mat, the Rabbit body, and the talking head")
	var deals_before = screen.deal_count
	for pair_index in MatchRules.PAIR_COUNT:
		var slots: Array = by_pair[pair_index]
		harness.sounds.clear()
		harness.click(_door_point(slots[0]))
		var accepted_second = _wait_state(harness, screen.PlayState.ACCEPT_SECOND)
		var face = play.face(slots[0])
		var picture = play.picture(slots[0])
		runner.assert_true(accepted_second and play.door(slots[0]).state == TlcActor.ActorState.HELD and play.door(slots[0]).layer == MatchBoard.DOOR_OPEN_LAYERS[0] and face.is_active() and face.base_position == Rr1Assets.MATCH_DOOR_POSITIONS[slots[0]] + Rr1Assets.MATCH_CARD_FACE_OFFSET and picture != null and picture.is_active(), "pair " + str(pair_index) + ": the first door opens on its picture")
		var card = screen.dealt_cards()[slots[0]]
		runner.assert_true(harness.sounds.has(Rr1Words.spoken_word(card.record)) and harness.sounds.has(Rr1Assets.MATCH_DOOR_SOUND), "pair " + str(pair_index) + ": the door sound and the spoken word play")
		harness.click(_door_point(slots[1]))
		if pair_index < MatchRules.PAIR_COUNT - 1:
			runner.assert_true(_wait_state(harness, screen.PlayState.ACCEPT_FIRST), "pair " + str(pair_index) + " resolves")
			runner.assert_true(not play.door(slots[0]).is_active() and not play.door(slots[1]).is_active() and not play.picture(slots[0]).is_active() and not play.picture(slots[1]).is_active() and screen.rules.removed.has(slots[1]) and screen.rules.matches == pair_index + 1, "pair " + str(pair_index) + " is removed from the board")
	var celebrating = harness.step_until(func(): return screen.prize != null, STEP_LIMIT) >= 0
	var praise = harness.sounds.filter(func(key): return Rr1Assets.MATCH_PRAISE.has(key))
	runner.assert_true(celebrating and praise.size() == 1 and Rr1Assets.MATCH_PRIZES.has(screen.prize.sheet.key) and screen.prize.base_position == Vector2i.ZERO and screen.prize.layer == screen.PRIZE_LAYER and not screen.head.is_active() and screen.body == null, "the fifth match plays praise, hides the Rabbit, and plays a prize at (0,0)")
	runner.assert_true(screen.mat.is_active() == (screen.prize_choice != screen.PRIZE_THAT_HIDES_MAT), "Mat hides only for the third prize")
	var prize_sounds: Array = Rr1Assets.MATCH_PRIZE_SOUNDS[screen.prize_choice]
	harness.sounds.clear()
	var fresh = harness.step_until(func(): return screen.deal_count > deals_before and screen.is_accepting(), STEP_LIMIT) >= 0
	runner.assert_true(harness.sounds.filter(func(key): return prize_sounds.has(key)) == prize_sounds, "the prize callbacks play its sounds in order " + str(harness.sounds))
	var closed = screen.board.doors.filter(func(door): return door.is_active() and door.state == TlcActor.ActorState.IDLE and door.layer == MatchBoard.DOOR_CLOSED_LAYER)
	runner.assert_true(fresh and screen.prize == null and screen.rules.matches == 0 and closed.size() == MatchRules.SLOT_COUNT and screen.mat.is_active() and screen.body != null and screen.head.is_active(), "after the prize a fresh board is dealt")
	runner.assert_true(not harness.sounds.has(Rr1Assets.MATCH_LEVEL_INSTRUCTIONS[0]), "a new round after a prize starts without the instruction line")
	harness.stop()

func _test_mismatch_and_buffered_click(runner: Node) -> void:
	var harness = _start_play(runner, "match_mismatch", 1)
	var screen = harness.base()
	var by_pair = _slots_by_pair(screen)
	var first_slot: int = by_pair[0][0]
	var second_slot: int = by_pair[1][0]
	var third_slot: int = by_pair[2][0]
	harness.click(_door_point(first_slot))
	_wait_state(harness, screen.PlayState.ACCEPT_SECOND)
	harness.click(_door_point(second_slot))
	_wait_state(harness, screen.PlayState.RESOLVING)
	var both_open = screen.board.door(first_slot).state == TlcActor.ActorState.HELD and screen.board.door(second_slot).state == TlcActor.ActorState.HELD
	var delay = harness.step_until(func(): return screen.play_state == screen.PlayState.ACCEPT_FIRST, STEP_LIMIT)
	var doors_closed = [first_slot, second_slot].all(func(slot): return screen.board.door(slot).state == TlcActor.ActorState.IDLE and screen.board.door(slot).layer == MatchBoard.DOOR_CLOSED_LAYER and screen.board.door(slot).is_active())
	runner.assert_true(both_open and doors_closed and screen.rules.removed.is_empty() and screen.rules.matches == 0, "a mismatch closes both doors")
	runner.assert_true(delay >= screen.MISMATCH_DELAY_TICKS - 1 and delay <= screen.MISMATCH_DELAY_TICKS + 1, "the mismatch delay is 2000 ms (" + str(delay) + " ticks)")
	harness.click(_door_point(first_slot))
	_wait_state(harness, screen.PlayState.ACCEPT_SECOND)
	harness.click(_door_point(second_slot))
	_wait_state(harness, screen.PlayState.RESOLVING)
	harness.click(_door_point(third_slot))
	harness.click(_door_point(by_pair[3][0]))
	var cut_short = harness.step_until(func(): return screen.rules.opened == [third_slot], 3)
	runner.assert_true(cut_short >= 0 and screen.board.door(first_slot).state == TlcActor.ActorState.IDLE, "a click during the mismatch delay ends it and opens that door next")
	runner.assert_true(_wait_state(harness, screen.PlayState.ACCEPT_SECOND) and screen.rules.opened == [third_slot], "only the first buffered click is kept")
	harness.stop()

func _test_all_levels(runner: Node) -> void:
	var harness = _start_play(runner, "match_levels", 1)
	var screen = harness.base()
	for level in range(2, MatchRules.LEVEL_COUNT + 1):
		harness.sounds.clear()
		harness.module.session.set_level(PROFILE, "match", level)
		var redealt = harness.step_until(func(): return screen.rules.level == level and screen.is_accepting(), STEP_LIMIT) >= 0
		runner.assert_true(redealt and harness.sounds.has(Rr1Assets.MATCH_LEVEL_INSTRUCTIONS[level - 1]), "a level change deals level " + str(level) + " and says its instructions")
		var problems: Array = []
		var by_pair = _slots_by_pair(screen)
		for card in screen.dealt_cards():
			if card == null:
				problems.append("empty slot")
				continue
			if card.face_kind != MatchRules.LEVEL_FACES[level - 1][card.side]:
				problems.append("face " + str(card.slot))
		for pair_index in by_pair:
			var pair: Array = by_pair[pair_index]
			if pair.size() != 2 or not MatchRules.is_pair(screen.dealt_cards()[pair[0]], screen.dealt_cards()[pair[1]], level):
				problems.append("pair " + str(pair_index))
		runner.assert_true(problems.is_empty() and by_pair.size() == MatchRules.PAIR_COUNT, "level " + str(level) + " deals a valid board " + str(problems))
		var text_slot = -1
		for card in screen.dealt_cards():
			if card.side == MatchCard.Side.B:
				text_slot = card.slot
		harness.click(_door_point(text_slot))
		_wait_state(harness, screen.PlayState.ACCEPT_SECOND)
		var text_card: MatchCard = screen.dealt_cards()[text_slot]
		var label: TlcTextLabel = screen.board.label(text_slot)
		var center = Rr1Assets.MATCH_DOOR_POSITIONS[text_slot] + Rr1Assets.MATCH_CARD_TEXT_CENTER_OFFSET
		runner.assert_true(label != null and label.visible and label.text == text_card.face_text() and label.anchor_point == center and label.ink == Rr1Assets.MATCH_CARD_TEXT_INK and label.get_parent() == screen.board.face(text_slot), "level " + str(level) + " card B shows " + text_card.face_text() + " centered on the card")
		runner.assert_true(harness.sounds.has(MatchRules.card_sound(text_card, level)), "level " + str(level) + " card B says " + MatchRules.card_sound(text_card, level))
	harness.stop()

func _test_hint_rabbit_mat_escape(runner: Node) -> void:
	var harness = _start_play(runner, "match_hint", 4)
	var screen = harness.base()
	harness.sounds.clear()
	harness.click(RABBIT_POINT)
	runner.assert_true(screen.play_state == screen.PlayState.TALKING, "clicking the Rabbit starts the hint line")
	harness.press(KEY_F1)
	_wait_state(harness, screen.PlayState.ACCEPT_FIRST)
	harness.step(2)
	runner.assert_true(screen.play_state == screen.PlayState.ACCEPT_FIRST, "help asked for while the Rabbit talks is dropped")
	runner.assert_true(harness.sounds.has(Rr1Assets.MATCH_LEVEL_HINTS[3]) and screen.rules.opened.is_empty(), "the Rabbit hint says MATCH 2013 and opens nothing")
	harness.press(KEY_F1)
	var hinted = harness.step_until(func(): return screen.rules.matches == 1 and screen.is_accepting(), STEP_LIMIT) >= 0
	runner.assert_true(hinted and screen.rules.removed.size() == 2, "help plays the hint line and opens a matching pair")
	harness.click(MAT_POINT)
	var panel = harness.panel()
	runner.assert_true(panel != null and panel.context == "match", "Mat opens the Control Panel on the Match page")
	panel.close_panel()
	harness.step_until(func(): return harness.panel() == null, STEP_LIMIT)
	harness.press(KEY_ESCAPE)
	harness.step()
	runner.assert_true(harness.base_script() == Rr1TestSupport.STATION_HUB_SCREEN, "Escape in play returns to the Station Hub")
	harness.stop()
