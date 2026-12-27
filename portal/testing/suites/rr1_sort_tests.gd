extends RefCounted

const Rr1TestSupport = preload("res://testing/suites/rr1_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const SORT_SCREEN = "res://game/rr1/sort/sort_screen.gd"
const STEP_LIMIT = 1500
const PROFILE = Rr1TestSupport.PANEL_TEST_PROFILE
const FAST_SPEED = 3
const SPEED_OFF_WAIT_TICKS = 100
const TIMEOUT_SLACK_TICKS = 6
const PERFECT_ROUND_LIMIT = 12

var played: Array = []

func run(runner: Node) -> void:
	if Rr1TestSupport.EngineTestSupport.retail_pack() == null:
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_entry_line_over_hub(runner)
	_test_tutorial(runner)
	_test_tutorial_skip_and_return_visit(runner)
	_test_level_instructions(runner)
	_test_go_flow_and_speed_off(runner)
	_test_fast_speed_drop(runner)
	_test_lever_word_cuts_crank(runner)
	_test_keep_and_trash(runner)
	_test_perfect_round(runner)
	_test_round_with_mistakes(runner)
	_test_child_picks(runner)
	_test_rabbit_help_and_sign(runner)
	_test_mat_panel_changes(runner)
	_test_escape_releases(runner)
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "Sort logs no errors " + str(errors))

func _on_sound_finished(key: String) -> void:
	played.append(key)

func _start(runner: Node, save_name: String, level: int, tutorial_pending: bool, who_picks: int = Rr1Session.SORT_RABBIT_PICKS, speed: int = Rr1Session.SORT_SPEED_OFF):
	var harness = Rr1TestSupport.start(runner, save_name, [PROFILE])
	var session: Rr1Session = harness.module.session
	session.set_active_profile(PROFILE)
	session.set_level(PROFILE, "sort", level)
	session.set_sort_tutorial_pending(tutorial_pending)
	session.set_sort_who_picks(who_picks)
	session.sort_speed = speed
	harness.module.session.hub_greeted = true
	played = []
	harness.host.sound.finished.connect(_on_sound_finished)
	harness.goto_activity("sort")
	harness.step_until(func(): return harness.base_script() == SORT_SCREEN, STEP_LIMIT)
	return harness

func _wait(harness, condition: Callable) -> bool:
	return harness.step_until(condition, STEP_LIMIT) >= 0

func _accepting(harness) -> bool:
	return _wait(harness, func(): return harness.base().is_accepting())

func _waiting_crate(harness) -> bool:
	return _wait(harness, func(): return harness.base().crate_state == harness.base().CrateState.WAITING and not harness.base().lever_running)

func _point(rect: Rect2i) -> Vector2:
	return Vector2(rect.get_center())

func _in_order(keys: Array) -> bool:
	var search_from = 0
	for key in keys:
		var found = played.find(key, search_from)
		if found < 0:
			return false
		search_from = found + 1
	return true

func _started_play(runner: Node, save_name: String, speed: int = Rr1Session.SORT_SPEED_OFF):
	var harness = _start(runner, save_name, 1, false, Rr1Session.SORT_RABBIT_PICKS, speed)
	_accepting(harness)
	harness.click(_point(Rr1Assets.SORT_GO_RECT))
	_waiting_crate(harness)
	return harness

func _test_entry_line_over_hub(runner: Node) -> void:
	var harness = Rr1TestSupport.start(runner, "sort_entry", [PROFILE])
	harness.module.session.set_active_profile(PROFILE)
	harness.module.session.set_sort_tutorial_pending(false)
	harness.module.session.hub_greeted = true
	harness.goto_station_hub()
	harness.settle_hub()
	harness.finishes_sounds = false
	harness.module.show_activity("sort")
	harness.step(2)
	var entry_key = harness.host.sound.current_key()
	runner.assert_true(Rr1Assets.SORT_ENTRY_LINES.has(entry_key) and harness.base_script() == Rr1TestSupport.STATION_HUB_SCREEN and harness.module.stage.palette_key != Rr1Assets.SORT_PALETTE and harness.base().actors().all(func(actor): return actor.frozen), "the entry line plays over the frozen Station Hub before the Sort screen shows")
	harness.step(5)
	runner.assert_true(harness.base_script() == Rr1TestSupport.STATION_HUB_SCREEN, "the Sort screen waits for the entry line to finish")
	harness.finishes_sounds = true
	var arrived = harness.step_until(func(): return harness.base_script() == SORT_SCREEN, STEP_LIMIT) >= 0
	runner.assert_true(arrived and harness.module.stage.palette_key == Rr1Assets.SORT_PALETTE and harness.module.flow.overlays().is_empty(), "after the entry line the Sort screen opens")
	harness.stop()

func _test_tutorial(runner: Node) -> void:
	var harness = _start(runner, "sort_tutorial", 1, true)
	var screen = harness.base()
	runner.assert_true(harness.base_script() == SORT_SCREEN and harness.module.stage.palette_key == Rr1Assets.SORT_PALETTE and harness.module.stage.background_key == Rr1Assets.SORT_BACKGROUND, "the Sort portal opens the sorter on palette and background 4000")
	var reached = _wait(harness, func(): return screen.phase == screen.Phase.TUTORIAL)
	runner.assert_true(reached and not played.is_empty() and Rr1Assets.SORT_ENTRY_LINES.has(played[0]) and _in_order(Rr1Assets.SORT_FIRST_VISIT_INTRO), "a first visit plays an entry line, then 4000 and 4003, then the tutorial " + str(played))
	var overlap = [false]
	var gestured = harness.step_until(func():
		if screen.board.gesture_body.is_active() and screen.board.lever.is_active():
			overlap[0] = true
		return played.has(Rr1Assets.SORT_TUTORIAL_LINES[2]), STEP_LIMIT) >= 0
	runner.assert_true(gestured and not overlap[0] and screen.board.gesture_body.is_active(), "the tutorial's gesturing Rabbit replaces the Rabbit at the lever")
	var finished = _accepting(harness)
	var saved = Rr1Session.load_from(harness.host.save_directory)
	saved.set_active_profile(PROFILE)
	runner.assert_true(finished and _in_order(Rr1Assets.SORT_TUTORIAL_LINES) and not saved.sort_tutorial_pending(), "the tutorial plays its eight lines in order and saves the cleared flag")
	runner.assert_true(not screen.board.play_button.is_active() and screen.board.shown_keep_boxes() == 0 and not screen.board.is_go_lit() and screen.rules.kept.is_empty() and played.has(Rr1Assets.SORT_NO_CRATE_LINE), "the tutorial ends with the Play Game button gone, an empty machine, GO off, and the Rabbit line")
	harness.stop()

func _test_tutorial_skip_and_return_visit(runner: Node) -> void:
	var harness = _start(runner, "sort_tutorial_skip", 1, true)
	var screen = harness.base()
	_wait(harness, func(): return screen.phase == screen.Phase.TUTORIAL)
	harness.step(5)
	harness.press(KEY_F1)
	harness.click(_point(Rr1Assets.SORT_PLAY_GAME_RECT))
	var finished = _accepting(harness)
	harness.step(2)
	runner.assert_true(screen.is_accepting() and played.count(Rr1Assets.SORT_NO_CRATE_LINE) == 1, "help asked for in the tutorial adds nothing to its closing line")
	runner.assert_true(finished and not played.has(Rr1Assets.SORT_TUTORIAL_LINES[7]) and not screen.hotspots.has_spot(screen.PLAY_GAME_SPOT) and screen.crate_state == screen.CrateState.IDLE, "Play Game skips the tutorial to play")
	harness.press(KEY_ESCAPE)
	harness.step()
	played.clear()
	harness.goto_activity("sort")
	harness.step_until(func(): return harness.base_script() == SORT_SCREEN, STEP_LIMIT)
	screen = harness.base()
	_accepting(harness)
	var return_line = played.has(Rr1Assets.SORT_RETURN_INTRO_LINES[0]) or played.has(Rr1Assets.SORT_RETURN_INTRO_LINES[1])
	runner.assert_true(return_line and not played.has(Rr1Assets.SORT_FIRST_VISIT_INTRO[0]) and screen.phase == screen.Phase.IDLE, "a second visit plays 4001 or 4002 and no tutorial " + str(played))
	harness.stop()

func _test_level_instructions(runner: Node) -> void:
	var harness = _start(runner, "sort_level_two", 2, true)
	var finished = _accepting(harness)
	var expected = [Rr1Assets.SORT_LEVEL_INSTRUCTIONS[1], Rr1Assets.SORT_LEVEL_SUMMARY[1], Rr1Assets.SORT_KEEP_REMINDER, Rr1Assets.SORT_LEVEL_WRAP_UP]
	runner.assert_true(finished and not harness.module.session.sort_tutorial_pending() and _in_order(expected) and harness.module.last_sort_level == 2, "entering at level 2 clears the tutorial flag and plays 4202, the summary, 4012, 4016 " + str(played))
	runner.assert_true(harness.base().rules.pattern_slot == 2, "level 2 sorts by the last letter")
	harness.stop()

func _test_go_flow_and_speed_off(runner: Node) -> void:
	var harness = _start(runner, "sort_go", 1, false)
	var screen = harness.base()
	_accepting(harness)
	runner.assert_true(not screen.board.is_go_lit() and not screen.board.sign.is_active() and screen.crate_state == screen.CrateState.IDLE, "with the Rabbit picking, the machine waits for GO")
	played.clear()
	harness.click(_point(Rr1Assets.SORT_GO_RECT))
	harness.step()
	runner.assert_true(screen.board.is_go_lit() and screen.board.sign.is_active(), "GO lights and shows the pattern sign")
	var waiting = _waiting_crate(harness)
	var expected = [Rr1Assets.SORT_RULE_LINES_A[0], Rr1Assets.sort_letter_sound(screen.rules.pattern_letter), Rr1Assets.SORT_MACHINE_SOUND, Rr1Assets.SORT_ARRIVE_SOUND, Rr1Assets.spoken_word(screen.rules.current_word_index)]
	runner.assert_true(waiting and _in_order(expected), "GO plays the rule line and letter, pulls the lever, the crate arrives, and the word is spoken " + str(played))
	runner.assert_true(screen.board.sign_label.visible and screen.board.sign_label.text == screen.rules.pattern_text() and screen.board.crate_label.visible and screen.board.crate_label.text == screen.rules.current_word(), "the sign shows the pattern and the crate shows its word")
	harness.step(SPEED_OFF_WAIT_TICKS)
	runner.assert_true(screen.crate_state == screen.CrateState.WAITING and not played.has(Rr1Assets.SORT_DROP_SOUND), "with speed off a waiting crate is still waiting after 100 ticks")
	harness.stop()

func _test_lever_word_cuts_crank(runner: Node) -> void:
	var harness = _start(runner, "sort_crank", 1, false)
	var screen = harness.base()
	_accepting(harness)
	harness.click(_point(Rr1Assets.SORT_GO_RECT))
	_wait(harness, func(): return played.has(Rr1Assets.sort_letter_sound(screen.rules.pattern_letter)))
	harness.finishes_sounds = false
	var crank_started = _wait(harness, func(): return harness.host.sound.is_playing_key(Rr1Assets.SORT_MACHINE_SOUND))
	var word_key = [""]
	var body_shown = [false]
	var word_started = harness.step_until(func():
		word_key[0] = Rr1Assets.spoken_word(screen.rules.current_word_index)
		body_shown[0] = screen.board.idle_body.is_active() and screen.board.head.is_active() and not screen.board.lever.is_active()
		return harness.host.sound.is_playing_key(word_key[0]), STEP_LIMIT) >= 0
	runner.assert_true(crank_started and word_started and played.has(Rr1Assets.SORT_MACHINE_SOUND) and body_shown[0], "when the lever holds, the Rabbit (body and head) says the word and cuts the crank sound")
	harness.finishes_sounds = true
	harness.step()
	var done = _waiting_crate(harness)
	runner.assert_true(done and screen.board.lever.is_active() and not screen.board.idle_body.is_active() and screen.is_accepting(), "after the word the Rabbit returns to the lever and the crate can be sorted")
	harness.stop()

func _test_fast_speed_drop(runner: Node) -> void:
	var harness = _started_play(runner, "sort_fast", FAST_SPEED)
	var screen = harness.base()
	var rules: SortRules = screen.rules
	var ticks = harness.step_until(func(): return played.has(Rr1Assets.SORT_DROP_SOUND), STEP_LIMIT)
	var timeout = Rr1Assets.SORT_SPEED_TIMEOUT_TICKS[FAST_SPEED]
	runner.assert_true(ticks >= timeout - TIMEOUT_SLACK_TICKS and ticks <= timeout + TIMEOUT_SLACK_TICKS, "speed FAST drops an undecided crate after about 20 ticks (" + str(ticks) + ")")
	_waiting_crate(harness)
	runner.assert_true(rules.kept.is_empty(), "the timed-out crate went to the trash")
	harness.stop()

func _test_keep_and_trash(runner: Node) -> void:
	var harness = _started_play(runner, "sort_keep_trash")
	var screen = harness.base()
	var rules: SortRules = screen.rules
	var matched = rules.current_matches()
	played.clear()
	harness.click(_point(Rr1Assets.SORT_KEEP_RECT))
	var pointer_seen = harness.step_until(func(): return screen.board.pointer.is_active(), STEP_LIMIT) >= 0
	var kept_word = rules.current_word()
	var gap_ticks = [0]
	var label_wrong = [false]
	harness.step_until(func():
		if not screen.board.pushed.is_active() and screen.board.shown_keep_boxes() == 0:
			gap_ticks[0] += 1
		if screen.board.pushed.is_active() and screen.board.crate_label.visible and screen.board.crate_label.text != kept_word:
			label_wrong[0] = true
		return screen.board.shown_keep_boxes() > 0, STEP_LIMIT)
	runner.assert_true(gap_ticks[0] == 0 and not label_wrong[0], "the pushed crate keeps its word on screen until the keep box replaces it (" + str(gap_ticks[0]) + " empty ticks)")
	_waiting_crate(harness)
	var keep_sound = Rr1Assets.SORT_KEEP_CORRECT_SOUND if matched else Rr1Assets.SORT_KEEP_WRONG_SOUND
	runner.assert_true(pointer_seen and _in_order([Rr1Assets.SORT_PUSH_SOUND, keep_sound]) and screen.board.shown_keep_boxes() == 1 and rules.kept.size() == 1, "keep pushes the crate with the hand, plays 4506 and " + keep_sound + ", and shows one keep box " + str(played))
	runner.assert_true(screen.board.keep_labels[0].visible and screen.board.keep_labels[0].ink == (Rr1Assets.SORT_MATCH_INK if matched else Rr1Assets.SORT_WORD_INK), "the keep box shows its word in the match or plain ink")
	played.clear()
	var trashed_matched = rules.current_matches()
	harness.click(_point(Rr1Assets.SORT_TRASH_RECT))
	var opened = harness.step_until(func(): return screen.board.dropping.is_active(), STEP_LIMIT) >= 0
	_waiting_crate(harness)
	runner.assert_true(opened and played.has(Rr1Assets.SORT_DROP_SOUND) and screen.board.chute.state == TlcActor.ActorState.HELD and screen.board.chute.resume_index <= 2 and screen.board.shown_keep_boxes() == 1 and rules.trash_mistakes.size() == int(trashed_matched), "trash opens the chute, drops the crate, closes the chute, and adds nothing to the keep stack")
	harness.stop()

func _play_round(harness, choose_keep: Callable) -> Dictionary:
	var screen = harness.base()
	var rules: SortRules = screen.rules
	var seen = {"keep_boxes": 0, "tray_boxes": 0, "tray_ticks": 0, "celebration": false}
	while not rules.is_round_complete():
		if not _waiting_crate(harness):
			break
		var keep = choose_keep.call(rules)
		var decisions = screen.decision_count
		harness.click(_point(Rr1Assets.SORT_KEEP_RECT if keep else Rr1Assets.SORT_TRASH_RECT))
		harness.step_until(func(): return screen.decision_count > decisions, STEP_LIMIT)
	for ii in STEP_LIMIT:
		if screen.rules != rules and screen.is_accepting():
			break
		seen["keep_boxes"] = maxi(seen["keep_boxes"], screen.board.shown_keep_boxes())
		var trays = screen.board.shown_tray_boxes()
		seen["tray_boxes"] = maxi(seen["tray_boxes"], trays)
		if trays > 0:
			seen["tray_ticks"] += 1
		if not screen.round_flow.celebration_actors.is_empty():
			seen["celebration"] = true
		harness.step()
	seen["rules"] = rules
	return seen

func _test_perfect_round(runner: Node) -> void:
	var harness = _started_play(runner, "sort_perfect")
	var screen = harness.base()
	var celebrations = {}
	var previous_choice = 0
	for round_index in PERFECT_ROUND_LIMIT:
		if round_index > 0:
			harness.click(_point(Rr1Assets.SORT_GO_RECT))
			_waiting_crate(harness)
		played.clear()
		var seen = _play_round(harness, func(rules): return rules.current_matches())
		var rules: SortRules = seen["rules"]
		var praised = Rr1Assets.SORT_RANDOM_PRAISE.any(func(key): return played.has(key))
		var choice = harness.module.last_sort_celebration
		runner.assert_true(rules.is_perfect() and praised and seen["celebration"] and seen["keep_boxes"] == SortRules.ROUND_LENGTH and choice != previous_choice, "a perfect round fills the keep stack, praises, and celebrates " + str(played))
		runner.assert_true(screen.is_accepting() and not screen.board.is_go_lit() and not screen.board.sign.is_active() and screen.board.shown_keep_boxes() == 0 and screen.rules.kept.is_empty() and screen.round_flow.celebration_actors.is_empty(), "after celebration " + str(choice) + " a new round waits for GO")
		celebrations[choice] = true
		previous_choice = choice
		if celebrations.size() == 3:
			break
	runner.assert_true(celebrations.size() == 3, "perfect rounds reach all three celebrations " + str(celebrations.keys()))
	harness.stop()

func _test_round_with_mistakes(runner: Node) -> void:
	var harness = _started_play(runner, "sort_mistakes")
	var screen = harness.base()
	played.clear()
	var trashed_one = [false]
	var seen = _play_round(harness, func(rules):
		if rules.current_matches() and not trashed_one[0]:
			trashed_one[0] = true
			return false
		return rules.current_matches())
	var rules: SortRules = seen["rules"]
	var review_lines = [Rr1Assets.SORT_RULE_LINES_B[0], Rr1Assets.sort_letter_sound(rules.pattern_letter)]
	runner.assert_true(rules.is_round_complete() and not rules.is_perfect() and rules.trash_mistakes.size() == 1 and rules.kept.size() == 4, "the round ends after four kept matches and one trashed match")
	runner.assert_true(_in_order(review_lines) and seen["keep_boxes"] == rules.kept.size() and seen["tray_boxes"] == rules.trash_mistakes.size(), "the review says the rule and letter, the keep stack holds every kept crate, and the tray shows the trashed match " + str(seen))
	runner.assert_true(seen["tray_ticks"] >= Rr1Assets.SORT_TRAY_TICKS and not Rr1Assets.SORT_RANDOM_PRAISE.any(func(key): return played.has(key)), "the tray stays open at least 30 ticks and there is no praise (" + str(seen["tray_ticks"]) + ")")
	runner.assert_true(screen.is_accepting() and screen.board.shown_keep_boxes() == 0 and screen.board.shown_tray_boxes() == 0 and screen.board.trash_can.is_active() and screen.rules != rules, "the keep stack is carried away and a new round starts")
	harness.stop()

func _test_child_picks(runner: Node) -> void:
	for level in [1, 2, 3]:
		var harness = _start(runner, "sort_strip", level, false, Rr1Session.SORT_CHILD_PICKS)
		harness.module.last_sort_level = level
		var screen = harness.base()
		var opened = _wait(harness, func(): return screen.strip.waiting)
		var letters = SortRules.letters_for_strip(level, harness.module.sort_masks())
		runner.assert_true(opened and screen.board.banner(level).is_active() and screen.strip.tile_count() == letters.size() and not screen.hotspots.is_enabled(screen.GO_SPOT), "level " + str(level) + " with the child picking opens its strip with " + str(letters.size()) + " tiles")
		var tile_index = letters.size() - 1
		harness.click(Vector2(screen.strip.tile_rect(tile_index).get_center()))
		harness.step()
		runner.assert_true(screen.strip.tile_outline != null, "a tile click outlines the tile")
		var started = _waiting_crate(harness)
		runner.assert_true(started and screen.rules.pattern_letter == letters[tile_index] and screen.board.is_go_lit() and screen.strip.tile_count() == 0 and _in_order([Rr1Assets.sort_letter_sound(letters[tile_index]), Rr1Assets.SORT_MACHINE_SOUND]), "the picked letter becomes the pattern and the GO flow starts the round")
		harness.stop()
	var harness = _start(runner, "sort_strip_four", 4, false, Rr1Session.SORT_CHILD_PICKS)
	harness.module.last_sort_level = 4
	var screen = harness.base()
	_accepting(harness)
	runner.assert_true(screen.strip.tile_count() == 0 and screen.phase == screen.Phase.IDLE and screen.rabbit_picks(), "level 4 opens no strip and waits for GO")
	harness.stop()

func _test_rabbit_help_and_sign(runner: Node) -> void:
	var harness = _start(runner, "sort_rabbit", 1, false)
	var screen = harness.base()
	_accepting(harness)
	played.clear()
	harness.click(_point(Rr1Assets.SORT_RABBIT_RECT))
	_accepting(harness)
	runner.assert_true(played.has(Rr1Assets.SORT_NO_CRATE_LINE) and screen.board.lever.is_active(), "the Rabbit with no crate says 4043 and returns to the lever")
	harness.click(_point(Rr1Assets.SORT_GO_RECT))
	_waiting_crate(harness)
	played.clear()
	harness.click(_point(Rr1Assets.SORT_RABBIT_RECT))
	_accepting(harness)
	runner.assert_true(_in_order(Rr1Assets.SORT_RABBIT_CRATE_LINES[0]) and not screen.timer_armed, "the Rabbit with a crate says the level 1 line and cancels the timer")
	played.clear()
	var help_lines = Rr1Assets.SORT_HELP_MATCH_LINES[0] if screen.rules.current_matches() else Rr1Assets.SORT_HELP_NO_MATCH_LINES_BY_SLOT[0]
	harness.finishes_sounds = false
	harness.press(KEY_F1)
	var spelled = harness.step_until(func(): return screen.board.help_colors and screen.board.help_labels[0].visible, STEP_LIMIT) >= 0
	harness.finishes_sounds = true
	_accepting(harness)
	runner.assert_true(spelled and _in_order(help_lines) and not screen.board.help_colors, "F1 help spells the crate in help colors and plays the match or no-match lines " + str(played))
	played.clear()
	harness.click(_point(Rr1Assets.SORT_SIGN_RECT))
	_accepting(harness)
	runner.assert_true(played.has(Rr1Assets.sort_letter_sound(screen.rules.pattern_letter)), "clicking the sign during a crate says the letter name")
	harness.stop()

func _test_mat_panel_changes(runner: Node) -> void:
	var harness = _start(runner, "sort_mat", 1, false)
	var screen = harness.base()
	_accepting(harness)
	harness.click(_point(Rr1Assets.SORT_MAT_RECT))
	harness.step()
	var panel = harness.panel()
	runner.assert_true(panel != null and panel.context == "sort", "the Mat opens the Control Panel on the Sort page")
	harness.module.session.set_level(PROFILE, "sort", 3)
	played.clear()
	panel.close_panel()
	harness.step_until(func(): return harness.panel() == null, STEP_LIMIT)
	_accepting(harness)
	runner.assert_true(screen.level == 3 and screen.rules.pattern_slot == 1 and _in_order([Rr1Assets.SORT_LEVEL_INSTRUCTIONS[2], Rr1Assets.SORT_LEVEL_SUMMARY[2]]), "a level change in the panel restarts with level instructions " + str(played))
	harness.click(_point(Rr1Assets.SORT_MAT_RECT))
	harness.step()
	harness.module.session.set_sort_who_picks(Rr1Session.SORT_CHILD_PICKS)
	played.clear()
	harness.panel().close_panel()
	harness.step_until(func(): return harness.panel() == null, STEP_LIMIT)
	var opened = _wait(harness, func(): return screen.strip.waiting)
	runner.assert_true(opened and played.has(Rr1Assets.SORT_NO_CRATE_RABBIT_CHILD_PICKS) and screen.strip.tile_count() == SortRules.letters_for_strip(3, harness.module.sort_masks()).size(), "switching to the child picking resets the round and opens the strip")
	harness.click(Vector2(screen.strip.tile_rect(0).get_center()))
	_waiting_crate(harness)
	var child_letter = screen.chosen_letter
	harness.click(_point(Rr1Assets.SORT_MAT_RECT))
	harness.step()
	harness.module.session.set_sort_who_picks(Rr1Session.SORT_RABBIT_PICKS)
	harness.module.stage.random.seed = _seed_avoiding(child_letter, harness, screen)
	harness.panel().close_panel()
	harness.step_until(func(): return harness.panel() == null, STEP_LIMIT)
	_accepting(harness)
	runner.assert_true(child_letter != "" and screen.rabbit_picks() and screen.rules.pattern_letter != child_letter, "switching back to the Rabbit drops the child's letter " + child_letter)
	harness.press(KEY_ESCAPE)
	harness.step()
	played.clear()
	harness.goto_activity("sort")
	harness.step_until(func(): return harness.base_script() == SORT_SCREEN, STEP_LIMIT)
	_accepting(harness)
	runner.assert_true(not played.is_empty() and not played.has(Rr1Assets.SORT_LEVEL_INSTRUCTIONS[2]), "coming back at the level set in the panel does not repeat its instructions " + str(played))
	harness.stop()

func _seed_avoiding(letter: String, harness, screen) -> int:
	var random = RandomNumberGenerator.new()
	for candidate in STEP_LIMIT:
		random.seed = candidate
		if SortRules.start_round(screen.level, "", harness.module.sort_words(), harness.module.sort_masks(), random, screen.used_words).pattern_letter != letter:
			return candidate
	return 0

func _test_escape_releases(runner: Node) -> void:
	var harness = _started_play(runner, "sort_escape")
	harness.press(KEY_ESCAPE)
	harness.step()
	var sort_actors = harness.module.stage.actors().filter(func(actor): return actor.sheet != null and actor.sheet.key.begins_with("SORT256"))
	var sort_labels = harness.module.stage.text_layer.get_children()
	runner.assert_true(harness.base_script() == Rr1TestSupport.STATION_HUB_SCREEN and sort_actors.is_empty() and sort_labels.filter(func(node): return node is TlcInkRect).is_empty(), "Escape returns to the Station Hub and releases every Sort actor")
	harness.stop()
