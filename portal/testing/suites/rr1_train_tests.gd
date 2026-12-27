extends RefCounted

const Rr1TestSupport = preload("res://testing/suites/rr1_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const TRAIN_SCREEN = "res://game/rr1/train/train_screen.gd"
const TRAIN_ENTRY_SCREEN = "res://game/rr1/train/train_entry_screen.gd"
const STEP_LIMIT = 3000
const PROFILE = Rr1TestSupport.PANEL_TEST_PROFILE
const ENTRY_TICKS = 2
const TUTORIAL_SKIP_TICKS = 20
const LINE_HOLD_TICKS = 10

var played: Array = []

func run(runner: Node) -> void:
	if Rr1TestSupport.EngineTestSupport.retail_pack() == null:
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_entry_sounds(runner)
	_test_tutorial_and_return_visit(runner)
	_test_tutorial_skip(runner)
	_test_level_instructions(runner)
	_test_complete_train(runner)
	_test_wrong_picks(runner)
	_test_early_click_keeps_hint(runner)
	_test_rabbit_engine_help(runner)
	_test_intro_skip_keeps_click(runner)
	_test_mat_panel_level_change(runner)
	_test_escape_releases(runner)
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "Train logs no errors " + str(errors))

func _on_sound_finished(key: String) -> void:
	played.append(key)

func _start(runner: Node, save_name: String, level: int, tutorial_pending: bool):
	var harness = Rr1TestSupport.start(runner, save_name, [PROFILE])
	var session: Rr1Session = harness.module.session
	session.set_active_profile(PROFILE)
	session.set_level(PROFILE, "train", level)
	session.set_train_tutorial_pending(tutorial_pending)
	harness.module.session.hub_greeted = true
	played = []
	harness.host.sound.finished.connect(_on_sound_finished)
	harness.goto_activity("train")
	harness.step_until(func(): return harness.base_script() == TRAIN_SCREEN, STEP_LIMIT)
	return harness

func _idle(harness) -> bool:
	return harness.step_until(func(): return harness.base_script() == TRAIN_SCREEN and harness.base().is_accepting(), STEP_LIMIT) >= 0

func _wait(harness, condition: Callable) -> bool:
	return harness.step_until(condition, STEP_LIMIT) >= 0

func _point(rect: Rect2i) -> Vector2:
	return Vector2(rect.get_center())

func _crate_point(slot: int) -> Vector2:
	return _point(Rr1Assets.TRAIN_CRATE_RECTS[slot])

func _in_order(keys: Array, search_from: int = 0) -> bool:
	for key in keys:
		var found = played.find(key, search_from)
		if found < 0:
			return false
		search_from = found + 1
	return true

func _any_after(keys: Array, search_from: int) -> int:
	for ii in range(search_from, played.size()):
		if keys.has(played[ii]):
			return ii
	return -1

func _flattened(line_sets: Array) -> Array:
	var keys: Array = []
	for line_set in line_sets:
		keys.append_array(line_set)
	return keys

func _callback_sounds(sheet: TlcAnimationSheet) -> Array:
	var keys: Array = []
	for track_index in sheet.track_count:
		for event in sheet.track(track_index):
			if event.code == Rr1Assets.TRAIN_CALLBACK_PLAY_SOUND:
				keys.append(Rr1Assets.train_callback_sound(event.offset_x))
	return keys

func _engine_word_key(screen) -> String:
	return Rr1Assets.spoken_word(screen.rules.engine_word_index())

func _pick_and_check(runner: Node, harness, slot: int) -> void:
	var screen = harness.base()
	var step: int = screen.rules.step
	var picked_key = Rr1Assets.spoken_word(screen.rules.choices.word_indices[slot])
	var start = played.size()
	harness.click(_crate_point(slot))
	var crane: TlcActor = screen.board.crane(slot, step)
	var lifted: TlcActor = screen.board.crate(slot, step)
	var carried = _wait(harness, func(): return crane.is_active())
	runner.assert_true(carried and crane.sheet.key == Rr1Assets.TRAIN_CRANE_CARRY[slot][step - 1] and lifted.sheet.key == Rr1Assets.TRAIN_BOX_DROP[slot][step - 1] and lifted.layer == screen.layer_base + Rr1Assets.TRAIN_LAYER_CRATE_LIFTED and played.find(picked_key, start) >= 0, "a pick at step " + str(step) + " slot " + str(slot) + " speaks the word and lifts its crate with its crane")
	var dropped = _wait(harness, func(): return not crane.is_active() and screen.board.car_boxes[step - 1].is_active())
	var callback_keys = _callback_sounds(crane.sheet) + _callback_sounds(lifted.sheet)
	runner.assert_true(dropped and not callback_keys.is_empty() and callback_keys.all(func(key): return played.find(key, start) >= 0), "the crane and crate effects are heard " + str(callback_keys))

func _test_entry_sounds(runner: Node) -> void:
	var harness = Rr1TestSupport.start(runner, "train_entry", [PROFILE])
	harness.module.session.set_active_profile(PROFILE)
	harness.module.session.set_train_tutorial_pending(false)
	harness.module.session.hub_greeted = true
	harness.goto_station_hub()
	harness.settle_hub()
	harness.finishes_sounds = false
	harness.module.show_activity("train")
	harness.step(ENTRY_TICKS)
	var entry_key = harness.host.sound.current_key()
	runner.assert_true(Rr1Assets.TRAIN_ENTRY_LINES.has(entry_key) and harness.top_script() == TRAIN_ENTRY_SCREEN and harness.base_script() == Rr1TestSupport.STATION_HUB_SCREEN, "an entry line plays over the frozen Station Hub")
	harness.host.sound.notify_playback_finished()
	harness.step()
	runner.assert_true(harness.host.sound.current_key() == Rr1Assets.TRAIN_ENTRY_EFFECT and harness.base_script() == Rr1TestSupport.STATION_HUB_SCREEN, "the entry effect follows the entry line before the Train screen shows")
	harness.finishes_sounds = true
	var arrived = _wait(harness, func(): return harness.base_script() == TRAIN_SCREEN)
	runner.assert_true(arrived and harness.module.stage.palette_key == Rr1Assets.TRAIN_PALETTE and harness.module.flow.overlays().is_empty(), "after the entry effect the Train screen opens")
	harness.stop()

func _test_tutorial_and_return_visit(runner: Node) -> void:
	var harness = _start(runner, "train_tutorial", 1, true)
	var screen = harness.base()
	var started = _wait(harness, func(): return screen.tutorial_running)
	runner.assert_true(started and screen.tutorial.button != null and not screen.hotspots.is_enabled(screen.ENGINE_SPOT), "a first visit at level 1 runs the tutorial with only Play Game active")
	var finished = _idle(harness)
	var demo_lines = Rr1Assets.train_demo_lines()
	var last_line = played.find(demo_lines[demo_lines.size() - 1])
	runner.assert_true(finished and _in_order(Rr1Assets.TRAIN_FIRST_VISIT_RABBIT_LINES + Rr1Assets.TRAIN_FIRST_VISIT_ENGINE_LINES + demo_lines), "the tutorial plays its Rabbit, engine, and Mat lines in order")
	var saved = Rr1Session.load_from(harness.module.session.save_path.get_base_dir())
	runner.assert_true(last_line >= 0 and played.find(_engine_word_key(screen), last_line) >= 0 and not harness.module.session.train_tutorial_pending() and not saved.train_tutorial_pending() and screen.tutorial.button == null and screen.board.mat.is_active(), "the tutorial ends with the engine word, clears and saves the flag, and puts the Mat back")
	harness.press(KEY_ESCAPE)
	harness.step()
	played.clear()
	harness.goto_activity("train")
	_wait(harness, func(): return harness.base_script() == TRAIN_SCREEN)
	screen = harness.base()
	_idle(harness)
	var intro_index = _any_after(_flattened(Rr1Assets.TRAIN_INTRO_LINES), 0)
	runner.assert_true(intro_index >= 0 and played.find(_engine_word_key(screen), intro_index) >= 0 and played.find(Rr1Assets.TRAIN_FIRST_VISIT_RABBIT_LINES[0]) < 0, "a second visit plays an intro line, then the engine word")
	harness.stop()

func _test_tutorial_skip(runner: Node) -> void:
	var harness = _start(runner, "train_tutorial_skip", 1, true)
	var screen = harness.base()
	_wait(harness, func(): return screen.tutorial_running)
	harness.step(TUTORIAL_SKIP_TICKS)
	harness.click(_point(Rr1Assets.TRAIN_PLAY_GAME_RECT))
	var finished = _idle(harness)
	var demo_lines = Rr1Assets.train_demo_lines()
	runner.assert_true(finished and played.find(demo_lines[demo_lines.size() - 1]) < 0 and played.find(_engine_word_key(screen)) >= 0 and not harness.module.session.train_tutorial_pending() and screen.rules.step == 1 and screen.board.shown_crates().size() == TrainBoard.SLOT_COUNT, "Play Game skips the tutorial to its end, which speaks the engine word and shows three crates")
	harness.stop()

func _test_level_instructions(runner: Node) -> void:
	var harness = _start(runner, "train_level", 2, true)
	var screen = harness.base()
	_idle(harness)
	runner.assert_true(not harness.module.session.train_tutorial_pending() and screen.rules.level == 2 and harness.module.last_train_level == 2, "entering at level 2 clears the tutorial flag and sets the level")
	runner.assert_true(_in_order([Rr1Assets.TRAIN_LEVEL_INSTRUCTIONS[1], Rr1Assets.TRAIN_HELP_LINE, _engine_word_key(screen)]), "level instructions play the level line, the help line, then the engine word " + str(played))
	harness.stop()

func _test_complete_train(runner: Node) -> void:
	var harness = _start(runner, "train_complete", 1, false)
	var screen = harness.base()
	_idle(harness)
	var old_engine = screen.rules.cars[0]
	var old_count = screen.rules.train_count
	var chosen: Array = []
	runner.assert_true(screen.board.marker.is_active() and not screen.board.outline_shown(1), "the engine card marker shows at step 1")
	for step in [1, 2, 3]:
		var slot = screen.rules.choices.winner_index
		chosen.append(screen.rules.choices.words[slot])
		var start = played.size()
		_pick_and_check(runner, harness, slot)
		if step < 3:
			_idle(harness)
			runner.assert_true(_any_after(_flattened(Rr1Assets.TRAIN_PRAISE_LINES[step - 1]), start) >= 0 and screen.rules.step == step + 1, "a correct pick at step " + str(step) + " plays praise and moves on")
			var car_text = screen.board.car_texts[step - 1].label
			var car_box = screen.board.car_boxes[step - 1]
			var outline = screen.board.outlines[step - 1][0]
			runner.assert_true(car_text.get_parent() == car_box and outline.get_parent() == car_box, "car " + str(step) + " word and outline draw with the car, under higher-layer actors")
			runner.assert_true(car_text.visible and car_text.text == chosen[step - 1] and screen.board.outline_shown(step) and not screen.board.marker.is_active(), "car " + str(step) + " shows its word and the outline marks the current car " + str([car_text.visible, car_text.text, chosen[step - 1], screen.board.outline_shown(step), screen.board.marker.is_active(), screen.board.car_boxes[step - 1].is_active(), screen.board.car_boxes[step - 1].drawn_cels]))
	var departing = _wait(harness, func(): return screen.board.departure_whole != null)
	runner.assert_true(departing and screen.board.departure_whole.sheet.key == Rr1Assets.TRAIN_DEPART_COMPLETE and screen.board.departure_cars.size() == 3 and screen.board.blank_crates.size() == 2, "a complete train departs with the complete sheets, three cars and two blank crates")
	var departure_start = played.find(Rr1Assets.TRAIN_COMPLETE_SOUND)
	_idle(harness)
	var whistle = _any_after(Rr1Assets.TRAIN_DEPARTURE_SOUNDS, maxi(departure_start, 0))
	var intro = _any_after(_flattened(Rr1Assets.TRAIN_INTRO_LINES), maxi(whistle, 0))
	runner.assert_true(departure_start >= 0 and whistle >= 0 and played.find(Rr1Assets.TRAIN_CHUG_SOUND, departure_start) >= 0, "the departure plays the complete effect, a whistle, and the chug")
	runner.assert_true(intro >= 0 and played.find(_engine_word_key(screen), intro) >= 0 and screen.rules.cars[0] != old_engine and screen.rules.train_count == old_count + 1 and screen.rules.step == 1 and screen.board.departure_whole == null and screen.board.static_train.is_active(), "a new train arrives with a new engine word after an intro line")
	harness.stop()

func _test_wrong_picks(runner: Node) -> void:
	var harness = _start(runner, "train_wrong", 1, false)
	var screen = harness.base()
	_idle(harness)
	harness.click(_crate_point(screen.rules.choices.winner_index))
	_idle(harness)
	var count = screen.rules.train_count
	var wrong_slot = (screen.rules.choices.winner_index + 1) % TrainBoard.SLOT_COUNT
	var start = played.size()
	_pick_and_check(runner, harness, wrong_slot)
	var hinted = _wait(harness, func(): return screen.running == "hint")
	var expected_flags = TrainRules.shared_letters(screen.rules.current_word(), screen.rules.winner_word())
	runner.assert_true(hinted and screen.board.car_flags[0] == expected_flags and screen.board.shown_crates().size() == TrainBoard.SLOT_COUNT, "the first wrong pick shows all three crates again and highlights the current car word")
	_idle(harness)
	var bounce_keys = _callback_sounds(screen.board.bounces[1].sheet)
	runner.assert_true(_in_order([Rr1Assets.TRAIN_FIRST_WRONG_ENGINE_LINE] + bounce_keys + [Rr1Assets.TRAIN_FIRST_WRONG_RABBIT_LINE], start) and screen.rules.wrong_streak == 1 and screen.board.car_flags[0].is_empty(), "the first wrong pick plays the engine line, the bounce effects, then the Rabbit hint " + str(played.slice(start)))
	_pick_and_check(runner, harness, wrong_slot)
	var departing = _wait(harness, func(): return screen.board.departure_whole != null)
	runner.assert_true(departing and screen.board.departure_whole.sheet.key == Rr1Assets.TRAIN_DEPART_FAILED and screen.board.departure_cars.size() == 1 and _any_after(Rr1Assets.TRAIN_SECOND_WRONG_LINES, start) >= 0, "a second wrong pick jolts, plays a second-wrong line, and departs with the loaded car")
	_idle(harness)
	runner.assert_true(screen.rules.train_count == count + 1 and screen.rules.step == 1 and screen.rules.wrong_streak == 0, "a failed train starts a new train")
	harness.stop()

func _test_early_click_keeps_hint(runner: Node) -> void:
	var harness = _start(runner, "train_early_click", 1, false)
	var screen = harness.base()
	_idle(harness)
	harness.click(_crate_point((screen.rules.choices.winner_index + 1) % TrainBoard.SLOT_COUNT))
	_wait(harness, func(): return screen.running == "jolt")
	harness.click(_point(Rr1Assets.TRAIN_RABBIT_RECT))
	harness.finishes_sounds = false
	for ii in STEP_LIMIT:
		harness.step()
		if harness.host.sound.current_key() == Rr1Assets.TRAIN_FIRST_WRONG_RABBIT_LINE:
			break
		harness.host.sound.notify_playback_finished()
	harness.step(LINE_HOLD_TICKS)
	runner.assert_true(screen.running == "hint" and harness.host.sound.current_key() == Rr1Assets.TRAIN_FIRST_WRONG_RABBIT_LINE, "a click while the train jolts does not cut off the hint line that follows")
	harness.stop()

func _test_rabbit_engine_help(runner: Node) -> void:
	var harness = _start(runner, "train_help", 1, false)
	var screen = harness.base()
	_idle(harness)
	var start = played.size()
	harness.click(_point(Rr1Assets.TRAIN_RABBIT_RECT))
	_idle(harness)
	runner.assert_true(played.find(Rr1Assets.TRAIN_HELP_LINE, start) >= 0, "a Rabbit click plays the help line")
	start = played.size()
	harness.click(_point(Rr1Assets.TRAIN_ENGINE_RECT))
	_idle(harness)
	runner.assert_true(played.find(Rr1Assets.TRAIN_ENGINE_CLICK_SOUND, start) >= 0, "an engine click plays the engine effect")
	start = played.size()
	harness.press(KEY_F1)
	var helping = _wait(harness, func(): return screen.running == "help")
	var flags = TrainRules.shared_letters(screen.rules.current_word(), screen.rules.winner_word())
	runner.assert_true(helping and screen.board.card_flags == flags and screen.board.crate_flags[screen.rules.choices.winner_index] == flags, "F1 highlights the shared letters on the engine card and the winner crate")
	_idle(harness)
	runner.assert_true(played.find(Rr1Assets.TRAIN_HELP_LINE, start) >= 0 and screen.board.card_flags.is_empty() and screen.board.crate_flags.all(func(crate_flag): return crate_flag.is_empty()), "help plays the help line and clears the highlights")
	harness.stop()

func _test_intro_skip_keeps_click(runner: Node) -> void:
	var harness = _start(runner, "train_intro_skip", 1, false)
	var screen = harness.base()
	harness.finishes_sounds = false
	var in_intro = _wait(harness, func(): return screen.running == "intro" and harness.host.sound.is_playing())
	var slot = screen.rules.choices.winner_index
	var picked_key = Rr1Assets.spoken_word(screen.rules.choices.word_indices[slot])
	harness.click(_crate_point(slot))
	harness.step()
	harness.finishes_sounds = true
	var picked = _wait(harness, func(): return screen.running == "pick")
	runner.assert_true(in_intro and picked and _in_order([_engine_word_key(screen), picked_key]), "a click during the intro skips it, the engine word is spoken, and the crate click runs after")
	harness.stop()

func _test_mat_panel_level_change(runner: Node) -> void:
	var harness = _start(runner, "train_mat", 1, false)
	var screen = harness.base()
	_idle(harness)
	harness.click(_point(Rr1Assets.TRAIN_MAT_RECT))
	harness.step()
	var panel = harness.panel()
	runner.assert_true(panel != null and panel.context == "train", "the Mat opens the Control Panel on the Train page")
	harness.module.session.set_level(PROFILE, "train", 3)
	var count = screen.rules.train_count
	played.clear()
	panel.close_panel()
	_wait(harness, func(): return harness.panel() == null)
	_idle(harness)
	runner.assert_true(screen.level == 3 and screen.rules.level == 3 and screen.rules.train_count == count + 1 and _in_order([Rr1Assets.TRAIN_LEVEL_INSTRUCTIONS[2], Rr1Assets.TRAIN_HELP_LINE, _engine_word_key(screen)]), "a level change in the panel runs the level instructions with a new train " + str(played))
	harness.stop()

func _test_escape_releases(runner: Node) -> void:
	var harness = _start(runner, "train_escape", 2, true)
	_idle(harness)
	harness.press(KEY_ESCAPE)
	harness.step()
	var train_actors = harness.module.stage.actors().filter(func(actor): return actor.sheet != null and actor.sheet.key.begins_with("TRAIN256"))
	var ink_rects = harness.module.stage.find_children("*", "", true, false).filter(func(node): return node is TlcInkRect)
	var saved = Rr1Session.load_from(harness.module.session.save_path.get_base_dir())
	runner.assert_true(harness.base_script() == Rr1TestSupport.STATION_HUB_SCREEN and train_actors.is_empty() and ink_rects.is_empty() and not saved.train_tutorial_pending(), "Escape returns to the Station Hub, saves the tutorial flag, and releases every Train actor")
	harness.stop()
