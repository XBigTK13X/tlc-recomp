extends "res://testing/suites/rr2_match_test_support.gd"

const DEMO_VOICES = [[6000, 6003, 6015, 6021, 6024, 6009], [6057, 6060, 6063, 6021, 6024, 6069], [6087, 6090, 6093, 6022, 6024, 6096], [6114, 6117, 6120, 6021, 6024, 6126]]
const RABBIT_SCRIPTS = [[6015, 6018, 6021, -1, 6024, -2], [6072, 6075, 6021, -1, 6024, -2], [6144, 6147, 6021, -1, 6024, -2], [6129, 6132, 6021, -1, 6024, -2]]
const PANEL_SCRIPTS = [[6027, 6021, -1, 6024, -2], [6078, 6021, -1, 6024, -2], [6105, 6021, -1, 6024, -2], [6135, 6021, -1, 6024, -2]]

func run_cases(runner: Node) -> void:
	_test_demo(runner)
	_test_demo_skips(runner)
	_test_demo_not_due(runner)
	_test_help_scripts(runner)
	_test_help_input(runner)
	_test_silent_resolve(runner)
	_test_heads_and_praise(runner)
	_test_ten_snails(runner)
	_test_level_finished(runner)

func _record(harness: Harness, requests: Array, condition: Callable) -> bool:
	var first = harness.sounds.size()
	for ii in STEP_LIMIT * 3:
		requests.clear()
		requests.append_array(harness.sounds.slice(first))
		if condition.call():
			return true
		harness.step()
	return false

func _in_order(requests: Array, wanted: Array) -> bool:
	var found = 0
	for key in requests:
		if found < wanted.size() and key == wanted[found]:
			found += 1
	return found == wanted.size()

func _speech(sound_id: int) -> String:
	return "MATCHSND:" + str(sound_id)

func _heard(harness: Harness, level: int) -> bool:
	return harness.module.session.activity_flags(PROFILE_NAME, ACTIVITY, level) & Rr2MatchScreen.DEMO_HEARD_FLAG != 0

func _test_demo(runner: Node) -> void:
	for level in Rr2Assets.ACTIVITY_LEVEL_COUNT:
		var harness = _start(runner, level, 0, 0, true, true, false)
		var screen = harness.screen()
		var cards = screen.rules.cards.duplicate()
		var started = screen.phase == Rr2MatchScreen.Phase.DEMO and _heard(harness, level) and cards[0].pair == cards[1].pair
		runner.assert_true(started and not screen.rabbit.idler.is_active() and screen.demo.performer.is_active(), "level %d starts a demo with the demo rabbit and sets the flag" % level)
		var requests: Array = []
		var picks: Array = []
		var finished = _record(harness, requests, func():
			if screen.phase == Rr2MatchScreen.Phase.DEMO:
				for card_index in [screen.rules.first_card, screen.rules.second_card]:
					if card_index >= 0 and not picks.has(card_index):
						picks.append(card_index)
			return screen.phase == Rr2MatchScreen.Phase.PLAY)
		var voices: Array = DEMO_VOICES[level].map(func(sound_id): return _speech(sound_id))
		voices.insert(4, _speech(cards[0].sound_id))
		voices.insert(6, _speech(cards[1].sound_id))
		runner.assert_true(finished and picks == [0, 1] and _in_order(requests, voices), "level %d demo picks cards 0 and 1 and speaks its lines " % level + str(requests))
		var unscored = screen.rules.correct_count == 0 and screen.rules.item_count == 0 and screen.rules.cards[0] != cards[0] and screen.demo == null
		runner.assert_true(unscored and screen.rules.cards.all(func(card): return not card.claimed), "level %d demo ends on a new unscored board" % level)
		harness.stop()

func _test_demo_skips(runner: Node) -> void:
	for route in ["click", "enter", "escape"]:
		var harness = _start(runner, 0, 0, 0, true, true, false)
		var screen = harness.screen()
		var dealt = screen.rules.cards[0]
		harness.finishes_sounds = false
		harness.step(5)
		if route == "click":
			harness.click(Vector2(Rr2Assets.MATCH_MOUSE_HOTSPOT.get_center()))
		else:
			harness.press(KEY_ENTER if route == "enter" else KEY_ESCAPE)
		if route == "escape":
			harness.step()
			runner.assert_true(harness.screen() == null and harness.module.flow.overlays().is_empty(), "Escape leaves the demo")
		else:
			var ended = screen.phase == Rr2MatchScreen.Phase.PLAY and screen.rules.cards[0] != dealt and screen.rabbit.talker.is_active() and screen.rabbit.talker.track_index == 2
			runner.assert_true(ended and _playing(harness, Rr2Assets.MATCH_AFTER_DEMO_SPEECH), "%s ends the demo with a play board and its line" % route)
			harness.host.sound.notify_playback_finished()
			harness.step()
			runner.assert_true(screen.rabbit.idler.is_active() and not screen.rabbit.talker.is_active(), "%s: the rabbit goes idle after the line" % route)
		harness.stop()

func _test_demo_not_due(runner: Node) -> void:
	for speech in [true, false]:
		var harness = _start(runner, 1, 0, 0, speech, true, speech)
		var screen = harness.screen()
		runner.assert_true(screen.phase == Rr2MatchScreen.Phase.PLAY and screen.demo == null and _heard(harness, 1), "no demo with %s, and the flag is set" % ("the flag set" if speech else "speech off"))
		harness.stop()

func _script_keys(harness: Harness, script: Array) -> Array:
	var rules = harness.screen().rules
	var hint = rules.hint_card()
	return script.map(func(sound_id):
		if sound_id == -1:
			return _speech(rules.cards[hint].sound_id)
		if sound_id == -2:
			return _speech(rules.cards[rules.partner_card(hint)].sound_id)
		return _speech(sound_id))

func _test_help_scripts(runner: Node) -> void:
	for level in Rr2Assets.ACTIVITY_LEVEL_COUNT:
		for route in ["rabbit", "key", "panel"]:
			var harness = _start(runner, level)
			var screen = harness.screen()
			var wanted = _script_keys(harness, PANEL_SCRIPTS[level] if route == "panel" else RABBIT_SCRIPTS[level])
			match route:
				"rabbit":
					harness.click(Vector2(Rr2Assets.MATCH_RABBIT_HOTSPOT.get_center()))
				"key":
					harness.press(KEY_R)
				"panel":
					screen.play_help()
			var talking = screen.rabbit.talker.is_active() and screen.rabbit.talker.track_index == 2
			var requests: Array = []
			var finished = _record(harness, requests, func(): return not screen.rabbit.is_helping())
			runner.assert_true(talking and finished and requests == wanted and screen.rabbit.idler.is_active(), "level %d %s help speaks its script " % [level, route] + str(requests))
			harness.click(Vector2(Rr2Assets.MATCH_SIGN_HOTSPOT.get_center()))
			runner.assert_true(_playing(harness, Rr2Assets.MATCH_SIGN_SPEECH[level]), "level %d %s help leaves the hotspots on" % [level, route])
			harness.stop()

func _test_help_input(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	harness.finishes_sounds = false
	for point in [Rr2Assets.MATCH_MOUSE_HOTSPOT.get_center(), Rr2MatchBoard.card_rect(3).get_center(), Vector2i(5, 5)]:
		harness.press(KEY_R)
		harness.click(Vector2(point))
		var ended = not screen.rabbit.is_helping() and not harness.host.sound.is_playing() and screen.rabbit.idler.is_active()
		runner.assert_true(ended and screen.rules.first_card < 0 and screen.phase == Rr2MatchScreen.Phase.PLAY, "a click only ends the help script")
	screen.play_help()
	harness.press(KEY_R)
	runner.assert_true(screen.rabbit.help == Rr2MatchRabbit.Help.RABBIT and _playing(harness, Rr2Assets.match_speech(6015)), "R restarts a panel script as the rabbit form")
	harness.host.sound.notify_playback_finished()
	harness.step()
	harness.press(KEY_R)
	runner.assert_true(_playing(harness, Rr2Assets.match_speech(6018)), "R does nothing during the rabbit form")
	harness.press(KEY_RIGHT)
	harness.press(KEY_ENTER)
	runner.assert_true(screen.rules.first_card == 1 and screen.rabbit.is_helping(), "arrows and Enter work while the script runs")
	var word_key = _speech(screen.rules.cards[1].sound_id)
	var spoke = _wait(harness, func(): return _playing(harness, word_key))
	runner.assert_true(spoke and screen.rabbit.is_helping() and screen.rabbit.talker.track_index == 2, "a picked word does not end the script")
	harness.press(KEY_ESCAPE)
	harness.step()
	runner.assert_true(harness.screen() == null, "Escape leaves during a help script")
	harness.stop()

func _test_silent_resolve(runner: Node) -> void:
	for found in [true, false]:
		var harness = _start(runner, 0)
		var screen = harness.screen()
		var chosen = _cards_of(harness, 0) if found else _miss_cards(harness)
		harness.finishes_sounds = false
		_click_card(harness, chosen[0])
		_click_card(harness, chosen[1])
		harness.click(Vector2(Rr2Assets.MATCH_RABBIT_HOTSPOT.get_center()))
		var track = 8 if found else 7
		var resolved = screen.rules.first_card < 0 and chosen.all(func(card_index): return screen.moles.actors[card_index].track_index == track and screen.rules.cards[card_index].claimed == found)
		runner.assert_true(resolved and _shown(screen.moles.sparkles) == 0 and _playing(harness, Rr2Assets.match_speech(6015)), "a rabbit click resolves a %s silently" % ("pair" if found else "miss"))
		harness.stop()
	var harness = _start(runner, 0)
	_find_pairs(harness, Rr2MatchRules.PAIR_COUNT)
	harness.press(KEY_R)
	var screen = harness.screen()
	runner.assert_true(screen.phase == Rr2MatchScreen.Phase.CLEARED and not screen.rabbit.is_helping() and _playing(harness, Rr2Assets.MATCH_PAIR_EFFECTS[0]), "R with the last pair up clears the board with its effect")
	harness.stop()

func _test_heads_and_praise(runner: Node) -> void:
	var harness = _start(runner, 1)
	var screen = harness.screen()
	_clear_board(harness)
	var heads = screen.celebration.heads
	var placed = heads.size() == 2
	for ii in heads.size():
		var card_index = 5 + ii
		var shift = Vector2i(4, 0) if screen.rules.cards[card_index].sheet_row == 0 else Vector2i.ZERO
		placed = placed and _placed(heads[ii], Rr2Assets.MATCH_MOLE_HEAD, Vector2i(56 + 125 * (card_index % 4) + 4, 94 + 74 + 6) + shift, 3) and heads[ii].track_index == 0
	runner.assert_true(placed and _shown(screen.board.snails) == 0, "heads rise on cards 5 and 6")
	var requests: Array = []
	var shown = _record(harness, requests, func(): return _shown(screen.board.snails) == 1)
	var praised = requests.any(func(key): return key in [Rr2Assets.MATCH_PRAISE_SPEECH[0], Rr2Assets.MATCH_PRAISE_SPEECH[1], Rr2Assets.MATCH_PRAISE_SPEECH[2]])
	harness.step()
	runner.assert_true(shown and praised and screen.celebration.heads.is_empty() and harness.sounds.has(Rr2Assets.MATCH_SNAILS_EFFECT), "heads praise, sink, and the snails appear with their effect " + str(requests))
	runner.assert_true(_wait(harness, func(): return screen.phase == Rr2MatchScreen.Phase.PLAY) and screen.celebration == null, "the next board follows the celebration")
	harness.stop()
	harness = _start(runner, 0, 0, 0, true, true, false)
	screen = harness.screen()
	harness.press(KEY_ENTER)
	_clear_board(harness)
	requests = []
	var done = _record(harness, requests, func(): return screen.phase == Rr2MatchScreen.Phase.PLAY)
	runner.assert_true(done and _in_order(requests, [Rr2Assets.MATCH_AFTER_DEMO_PRAISE_SPEECH[0], Rr2Assets.MATCH_AFTER_DEMO_PRAISE_SPEECH[1]]), "the first board after a demo says both praise lines " + str(requests))
	_clear_board(harness)
	requests = []
	_record(harness, requests, func(): return screen.phase == Rr2MatchScreen.Phase.PLAY)
	runner.assert_true(not requests.has(Rr2Assets.MATCH_AFTER_DEMO_PRAISE_SPEECH[1]), "later boards say one praise line")
	harness.stop()
	for route in ["click", "enter"]:
		harness = _start(runner, 0, 8, 2)
		screen = harness.screen()
		harness.finishes_sounds = false
		_clear_board(harness)
		harness.step(3)
		if route == "click":
			harness.click(Vector2(250, 200))
		else:
			harness.press(KEY_ENTER)
		var skipped = screen.celebration == null and screen.rules.level == 1 and screen.phase == Rr2MatchScreen.Phase.DEMO
		runner.assert_true(skipped and _heard(harness, 1), "%s skips the celebration to the next level's board" % route)
		harness.stop()

func _test_ten_snails(runner: Node) -> void:
	var harness = _start(runner, 0, 8, 0)
	var screen = harness.screen()
	_clear_board(harness)
	var sheets: Array = []
	var requests: Array = []
	var loaded = _record(harness, requests, func():
		var crawler = screen.celebration.crawler if screen.celebration != null else null
		if crawler != null and not sheets.has(crawler.sheet.key):
			sheets.append(crawler.sheet.key)
		return requests.has(Rr2Assets.MATCH_GEM_EFFECTS[0]))
	var wheelbarrow = screen.board.wheelbarrow
	runner.assert_true(loaded and sheets == [Rr2Assets.MATCH_CRAWL[0], Rr2Assets.MATCH_CRAWL[1]] and _shown(screen.board.snails) == 0, "10 snails crawl off to the wheelbarrow")
	runner.assert_true(_in_order(requests, [Rr2Assets.MATCH_TEN_SNAILS_SPEECH[0], Rr2Assets.MATCH_TEN_SNAILS_SPEECH[1], Rr2Assets.MATCH_CRAWL_EFFECT, Rr2Assets.MATCH_CRAWL_LOOP_EFFECT, Rr2Assets.MATCH_GEM_EFFECTS[0]]), "ten snails request their lines, crawl, and helping effects " + str(requests))
	runner.assert_true(wheelbarrow.is_active() and wheelbarrow.track_index == 0, "the wheelbarrow gains a helping")
	runner.assert_true(_wait(harness, func(): return screen.phase == Rr2MatchScreen.Phase.PLAY) and screen.rules.item_count == 0 and screen.rules.gem_count == 1, "the next board starts after the helping")
	harness.stop()

func _test_level_finished(runner: Node) -> void:
	var harness = _start(runner, 2, 8, 2)
	var screen = harness.screen()
	_clear_board(harness)
	runner.assert_true(screen.celebration.heads.size() == 12, "the third helping raises all 12 heads")
	var requests: Array = []
	var still: Array = []
	var done = _record(harness, requests, func():
		if not requests.is_empty() and requests.back() == Rr2Assets.MATCH_LEVEL_FINISHED_SPEECH[2][1]:
			still.append(screen.board.wheelbarrow.frozen)
		return screen.rules.level == 3)
	runner.assert_true(done and _in_order(requests, [Rr2Assets.MATCH_TEN_SNAILS_SPEECH[0], Rr2Assets.MATCH_GEM_EFFECTS[2], Rr2Assets.MATCH_LEVEL_FINISHED_SPEECH[2][0], Rr2Assets.MATCH_LEVEL_FINISHED_SPEECH[2][1]]) and not requests.has(Rr2Assets.MATCH_TEN_SNAILS_SPEECH[1]), "a finished level says its lines instead of the second snail line " + str(requests))
	runner.assert_true(still.has(true) and not screen.board.wheelbarrow.frozen and screen.phase == Rr2MatchScreen.Phase.DEMO, "the screen holds still for the lines, then the next level's demo starts")
	harness.stop()
