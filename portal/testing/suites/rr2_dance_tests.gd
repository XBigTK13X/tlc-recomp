extends "res://testing/suites/rr2_dance_test_support.gd"

const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const MAIN_MENU_SCREEN = "res://game/rr2/screen/rr2_main_menu_screen.gd"
const INTRO_SCREEN = "res://game/rr2/dance/dance_intro_screen.gd"
const PLAY_SCREEN = "res://game/rr2/dance/dance_screen.gd"
const PANEL_SCRIPT = "res://game/rr2/overlay/rr2_control_panel.gd"

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_keys(runner)
	_test_intro(runner)
	_test_layout(runner)
	_test_select_and_place(runner)
	_test_keyboard(runner)
	_test_wrong_order(runner)
	_test_right_order(runner)
	_test_round_end_skip(runner)
	_test_rewards_and_level_up(runner)
	_test_saved_progress(runner)
	_test_completed_level_click(runner)
	_test_hen_panel_and_exit(runner)
	_test_muted(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "Dance logs no errors " + str(errors))
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_keys(runner: Node) -> void:
	var pack = TlcPack.open_path(PACK_PATH)
	var words = Rr2Words.from_pack(pack)
	var sounds = pack.keys(TlcPack.KIND_SOUNDS)
	var wanted: Array = [Rr2Assets.DANCE_INTRO_SOUND, Rr2Assets.DANCE_DEMO_STEP_SPEECH, Rr2Assets.DANCE_HEN_EFFECT, Rr2Assets.DANCE_PLACED_EFFECT, Rr2Assets.DANCE_AFTER_DEMO_WIN_SPEECH, Rr2Assets.DANCE_EGG_ADDED_EFFECT, Rr2Assets.DANCE_TENTH_EGG_SPEECH, Rr2Assets.DANCE_BASKET_NOT_FULL_SPEECH, Rr2Assets.DANCE_PARADE_EFFECT, Rr2Assets.DANCE_BASKET_EFFECT]
	for list in [Rr2Assets.DANCE_AFTER_DEMO_SPEECH, Rr2Assets.DANCE_RABBIT_HELP_SPEECH, Rr2Assets.DANCE_PANEL_HELP_SPEECH, Rr2Assets.DANCE_PRAISE_SPEECH, Rr2Assets.DANCE_LAID_EGG_EFFECTS]:
		wanted.append_array(list)
	for list in Rr2Assets.DANCE_DEMO_SPEECH + Rr2Assets.DANCE_LEVEL_FINISHED_SPEECH:
		wanted.append_array(list)
	for dance_number in Rr2DanceRules.DANCE_COUNT:
		wanted.append(Rr2Assets.dance_music(dance_number))
	for level in Rr2Assets.ACTIVITY_LEVEL_COUNT:
		for name_index in words.dance_names(level).size():
			wanted.append(Rr2Assets.dance_name_sound(level, name_index))
	var missing = wanted.filter(func(key): return not sounds.has(key))
	runner.assert_true(missing.is_empty(), "every Dance sound key resolves in the pack " + str(missing.slice(0, 8)))
	pack.close()

func _test_intro(runner: Node) -> void:
	_prepare(0)
	var harness = _launch(runner)
	var screen = harness.module.flow.base_screen()
	var stage = harness.module.stage
	var shown = harness.base_script() == INTRO_SCREEN and stage.background_key == Rr2Assets.DANCE_INTRO_BACKGROUND and stage.palette_key == Rr2Assets.DANCE_INTRO_PALETTE
	runner.assert_true(shown and _placed(screen.rabbit, Rr2Assets.DANCE_INTRO_RABBIT, Vector2i(456, 159), 10), "the intro shows its background and rabbit")
	runner.assert_true(harness.host.sound.is_playing_key(Rr2Assets.DANCE_INTRO_SOUND) and stage.actor_step_milliseconds == 125, "the intro requests its sound and steps at 125 ms")
	harness.finishes_sounds = false
	harness.step(100)
	runner.assert_true(harness.base_script() == INTRO_SCREEN, "the intro waits for its sound")
	harness.finishes_sounds = true
	runner.assert_true(_wait(harness, func(): return harness.base_script() == PLAY_SCREEN) and stage.actor_step_milliseconds == 125, "a held rabbit with no sound opens the play screen at 125 ms")
	harness.stop()
	for route in ["click", "enter", "escape"]:
		_prepare(0)
		harness = _launch(runner)
		if route == "click":
			harness.click(Vector2(5, 5))
		else:
			harness.press(KEY_ENTER if route == "enter" else KEY_ESCAPE)
		harness.host.clock.step_ticks(1)
		var wanted = MAIN_MENU_SCREEN if route == "escape" else PLAY_SCREEN
		runner.assert_true(harness.base_script() == wanted, "%s leaves the intro for the right screen" % route)
		harness.stop()

func _test_layout(runner: Node) -> void:
	for level in Rr2Assets.ACTIVITY_LEVEL_COUNT:
		var harness = _start(runner, level)
		var screen = harness.screen()
		var rules = screen.rules
		var stage = harness.module.stage
		harness.step(12)
		var dancers_placed = true
		var signs_placed = true
		var highlights = true
		for ii in rules.dancers.size():
			var dancer = rules.dancers[ii]
			var table: Array = Rr2Assets.DANCE_UP_POSITIONS if ii == 0 else Rr2Assets.DANCE_BALE_POSITIONS
			var wanted: Vector2i = table[dancer.kind][ii]
			var actor = screen.troupe.actors[ii]
			var track = Rr2Assets.DANCE_SELECTED_TRACK if ii == 0 else Rr2Assets.DANCE_WAITING_TRACKS[ii]
			dancers_placed = dancers_placed and actor.sheet.key == "DANCE:%d" % (4400 + dancer.kind) and actor.track_index == track and actor.layer == 2 and actor.drawn_cels.size() == 1 and actor.drawn_cels[0].position == wanted
			var name_sign = screen.board.signs[ii]
			signs_placed = signs_placed and name_sign.node.position == Vector2([93, 180, 268, 355][ii], 206) and name_sign.parts[0].text + name_sign.parts[1].text + name_sign.parts[2].text == dancer.name
			highlights = highlights and name_sign.face.ink == (245 if ii == 0 else 3)
			var inks = [name_sign.parts[0].ink, name_sign.parts[1].ink, name_sign.parts[2].ink]
			highlights = highlights and inks == [[6, 1, 1], [6, 1, 1], [1, 6, 1], [1, 1, 1]][level]
		runner.assert_true(stage.background_key == Rr2Assets.DANCE_PLAY_BACKGROUND and stage.palette_key == Rr2Assets.DANCE_PLAY_PALETTE and dancers_placed, "level %d shows four dancers on their bales with dancer 0 raised" % level)
		runner.assert_true(signs_placed and screen.board.level_digit.text == str(level + 1), "level %d shows four signs and its digit" % level)
		runner.assert_true(highlights, "level %d highlights its sign letters and the selected sign" % level)
		var fixed = screen.board.hen.sheet.key == Rr2Assets.DANCE_HEN and screen.board.hen.is_active() and screen.board.mouse.sheet.key == Rr2Assets.DANCE_MOUSE and screen.board.mouse.is_active() and screen.rabbit.idler.is_active()
		runner.assert_true(fixed and _shown(screen.board.eggs) == 0 and not screen.board.basket.is_active(), "level %d shows the hen, mouse, and rabbit with no eggs" % level)
		var small = level >= 2
		var wanted_letters = rules.board_letters().map(func(letter): return letter.to_lower())
		var letters_right = screen.board.letters.size() == 26
		for ii in screen.board.letters.size():
			var label = screen.board.letters[ii]
			var letter = char("a".unicode_at(0) + ii)
			letters_right = letters_right and label.text == (letter if small else letter.to_upper()) and label.ink == (6 if wanted_letters.has(letter) else 1)
		runner.assert_true(letters_right, "level %d draws its alphabet board" % level)
		harness.stop()

func _test_select_and_place(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	var rules = screen.rules
	_click_bale(harness, 2)
	var key = Rr2Assets.dance_name_sound(0, rules.dancers[2].sound_key_index)
	var selected = rules.selected == 2 and screen.board.signs[2].face.ink == 245 and screen.troupe.actors[2].track_index == 2 and screen.rabbit.namer.is_active()
	runner.assert_true(selected and harness.host.sound.is_playing_key(key), "clicking another bale selects it and requests its name")
	harness.step(3)
	runner.assert_true(screen.rabbit.idler.is_active(), "the rabbit returns to idle after the name")
	_click_floor(harness, 1)
	var dancer = rules.dancers[2]
	var floor_position: Vector2i = Rr2Assets.DANCE_STAGE_POSITIONS[dancer.kind][1] + Vector2i(0, -4)
	harness.step(12)
	var on_floor = screen.board.signs[2].node.position == Vector2(180, 66) and screen.troupe.actors[2].track_index == 4 and screen.troupe.actors[2].drawn_cels[0].position == floor_position
	runner.assert_true(on_floor and rules.selected == 0, "clicking a floor column places the dancer and selects the next waiting one")
	_place(harness, 0, 1)
	var swapped = rules.dancers[0].column == 1 and rules.dancers[2].place == Rr2Dancer.Place.BALE and rules.dancers[2].column == 0 and rules.selected == 2
	runner.assert_true(swapped and screen.board.signs[2].node.position == Vector2(93, 206) and screen.board.signs[0].node.position == Vector2(180, 66), "placing on an occupied column swaps the dancers")
	harness.stop()

func _test_keyboard(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	var rules = screen.rules
	harness.press(KEY_RIGHT)
	runner.assert_true(rules.selected == 1 and harness.host.sound.is_playing_key(Rr2Assets.dance_name_sound(0, rules.dancers[1].sound_key_index)), "Right selects the next dancer and says its name")
	harness.press(KEY_LEFT)
	harness.press(KEY_UP)
	var jumping = screen.troupe.actors[0].track_index == 3 and screen.board.signs[0].node.position == Vector2(93, 66)
	harness.step(12)
	var up_position: Vector2i = Rr2Assets.DANCE_UP_POSITIONS[rules.dancers[0].kind][0]
	runner.assert_true(jumping and screen.troupe.actors[0].drawn_cels[0].position.y < up_position.y - 20, "Up jumps the dancer over its column")
	harness.press(KEY_RIGHT)
	var sliding = screen.troupe.actors[0].track_index == 4 and rules.dancers[0].column == 1
	harness.press(KEY_ENTER)
	runner.assert_true(sliding and rules.dancers[0].place == Rr2Dancer.Place.FLOOR and screen.board.signs[0].node.position == Vector2(180, 66), "Up, Right, Enter places the dancer one column to the right")
	harness.press(KEY_UP)
	harness.press(KEY_DOWN)
	runner.assert_true(rules.dancers[rules.selected].place == Rr2Dancer.Place.BALE, "Down returns a held dancer to its bale")
	harness.stop()

func _test_wrong_order(runner: Node) -> void:
	var harness = _start(runner, 3)
	var screen = harness.screen()
	var rules = screen.rules
	_arrange(harness, [1, 0, 2, 3])
	var first = rules.dancer_with_rank(0)
	var second = rules.dancer_with_rank(1)
	var third = rules.dancer_with_rank(2)
	var dropped = rules.dancers[first].place == Rr2Dancer.Place.BALE and rules.dancers[second].place == Rr2Dancer.Place.BALE and rules.dancers[third].place == Rr2Dancer.Place.FLOOR
	var bobbing = screen.troupe.actors[third].track_index == 5 and screen.board.signs[first].node.position.y == 206
	runner.assert_true(dropped and bobbing and screen.phase == Rr2DanceScreen.Phase.PLAY, "a wrong order drops the misplaced dancers and keeps the right ones")
	runner.assert_true(not harness.host.sound.is_playing() and rules.try_count == 1 and rules.correct_count == 0 and harness.module.session.try_count(PROFILE_NAME, ACTIVITY, 3) == 1, "a wrong order is silent and adds one try")
	_place(harness, first, 1)
	_place(harness, second, 0)
	runner.assert_true(screen.board.signs[first].parts[0].ink == 6 and screen.board.signs[first].parts[1].ink == 6, "the second wrong order on level 4 highlights two letters")
	harness.stop()

func _test_right_order(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	var rules = screen.rules
	var dance = rules.dance / 2
	var music = Rr2Assets.dance_music(rules.dance)
	harness.finishes_sounds = false
	_solve(harness)
	var praising = screen.phase == Rr2DanceScreen.Phase.PRAISING and harness.host.sound.is_playing_key(Rr2Assets.DANCE_PRAISE_SPEECH[dance]) and screen.rabbit.praiser.is_active()
	runner.assert_true(praising and rules.correct_count == 1 and rules.try_count == 1 and _shown(screen.board.eggs) == 0, "a right order requests the dance line and scores")
	harness.step(60)
	runner.assert_true(screen.phase == Rr2DanceScreen.Phase.PRAISING, "the dance waits for its line")
	harness.host.sound.notify_playback_finished()
	harness.step(2)
	var performers = screen.troupe.dancing
	var dancing = screen.phase == Rr2DanceScreen.Phase.DANCING and performers.size() == 4 and _shown(screen.troupe.actors) == 0 and screen.rabbit.dancer.is_active()
	for ii in performers.size():
		var dancer = rules.dancers[ii]
		dancing = dancing and _placed(performers[ii], "DANCE:%d" % (4200 + 4 * dance + dancer.kind), Rr2Assets.DANCE_STAGE_POSITIONS[dancer.kind][dancer.column], 2)
	runner.assert_true(dancing and harness.host.sound.is_playing_key(music), "the dancing sheets play with the dance music")
	harness.finishes_sounds = true
	var redealt = _wait(harness, func(): return screen.phase == Rr2DanceScreen.Phase.PLAY)
	runner.assert_true(redealt and _shown(screen.board.eggs) == 1 and screen.troupe.dancing.is_empty() and rules.selected == 0 and screen.board.signs.all(func(name_sign): return name_sign.node.position.y == 206), "the next round is dealt with one more egg")
	harness.stop()

func _test_round_end_skip(runner: Node) -> void:
	for route in ["click", "enter"]:
		var harness = _start(runner, 0)
		var screen = harness.screen()
		harness.finishes_sounds = false
		_solve(harness)
		if route == "click":
			harness.click(Vector2(5, 5))
		else:
			harness.press(KEY_ENTER)
		runner.assert_true(screen.phase == Rr2DanceScreen.Phase.PLAY and not harness.host.sound.is_playing() and screen.rules.item_count == 1, "%s during the round end deals the next round" % route)
		harness.stop()

func _test_rewards_and_level_up(runner: Node) -> void:
	var harness = _start(runner, 0, 9, 0)
	var screen = harness.screen()
	_solve(harness)
	runner.assert_true(screen.rules.gem_count == 1 and not screen.board.basket.is_active(), "the tenth egg adds a basket egg")
	_wait(harness, func(): return screen.phase == Rr2DanceScreen.Phase.PLAY)
	runner.assert_true(screen.rules.item_count == 0 and _shown(screen.board.eggs) == 0 and screen.board.basket.is_active(), "the next round empties the egg row")
	harness.stop()
	harness = _start(runner, 0, 9, 2)
	screen = harness.screen()
	var finished = _finish_round(harness)
	var session = harness.module.session
	var moved = screen.rules.level == 1 and screen.board.level_digit.text == "2" and session.level(PROFILE_NAME, ACTIVITY) == 1 and screen.rules.gem_count == 0 and not screen.board.basket.is_active()
	runner.assert_true(finished and moved and session.activity_flags(PROFILE_NAME, ACTIVITY, 0) & Rr2DanceScreen.LEVEL_COMPLETE_FLAG != 0 and session.gem_count(PROFILE_NAME, ACTIVITY, 0) == 0, "three basket eggs move to the next level")
	harness.stop()
	harness = _start(runner, 3, 9, 2)
	screen = harness.screen()
	finished = _finish_round(harness)
	runner.assert_true(finished and screen.rules.level == 3 and screen.rules.gem_count == 0 and screen.rules.level_complete, "level 4 stays")
	harness.stop()

func _test_saved_progress(runner: Node) -> void:
	var harness = _start(runner, 1, 3, 1)
	_finish_round(harness)
	harness.press(KEY_ESCAPE)
	harness.step()
	var left = harness.base_script() == MAIN_MENU_SCREEN and harness.module.stage.actor_step_milliseconds == Rr2Assets.MAIN_MENU_STEP_MILLISECONDS
	runner.assert_true(left, "Escape returns to the main menu and restores the actor step")
	harness.module.show_activity(ACTIVITY)
	harness.host.clock.step_ticks(1)
	_enter_play(harness)
	var rules = harness.screen().rules
	runner.assert_true(rules.item_count == 4 and rules.gem_count == 1 and rules.correct_count == 1 and rules.try_count == 1 and _shown(harness.screen().board.eggs) == 4, "counters are saved and restored on re-entry")
	harness.stop()

func _test_completed_level_click(runner: Node) -> void:
	_prepare(0)
	var session = Rr2Session.load_from(SAVE_DIRECTORY)
	session.set_score(PROFILE_NAME, ACTIVITY, 0, 8, 9)
	session.set_activity_flags(PROFILE_NAME, ACTIVITY, 0, Rr2DanceScreen.LEVEL_COMPLETE_FLAG)
	session.save()
	var harness = _launch(runner)
	_enter_play(harness)
	var rules = harness.screen().rules
	var kept = rules.correct_count == 8
	_click_bale(harness, 0)
	var flags = harness.module.session.activity_flags(PROFILE_NAME, ACTIVITY, 0)
	runner.assert_true(kept and rules.correct_count == 0 and rules.try_count == 0 and flags & Rr2DanceScreen.LEVEL_COMPLETE_FLAG == 0, "a bale click after a completed level zeroes the score")
	harness.stop()

func _test_hen_panel_and_exit(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	harness.click(Vector2(Rr2Assets.DANCE_HEN_HOTSPOT.get_center()))
	runner.assert_true(_requested(harness, Rr2Assets.DANCE_HEN_EFFECT), "a hen click requests its call")
	harness.click(Vector2(Rr2Assets.DANCE_MOUSE_HOTSPOT.get_center()))
	var opening = screen.rabbit.idler.track_index == 7 and screen.board.mouse.track_index == 1
	var opened = _wait(harness, func(): return harness.top_script() == PANEL_SCRIPT)
	runner.assert_true(opening and opened and harness.module.flow.top_screen().context == ACTIVITY, "the mouse opens the panel with context dance")
	harness.module.session.set_level(PROFILE_NAME, ACTIVITY, 2)
	harness.module.restart_level_on_base_screen()
	var rebuilt = screen.rules.level == 2 and screen.board.level_digit.text == "3" and screen.board.letters[0].text == "a"
	runner.assert_true(rebuilt and screen.phase == Rr2DanceScreen.Phase.DEMO, "a level change rebuilds for the new level and replays the demo")
	harness.module.close_overlay()
	harness.step(2)
	harness.press(KEY_ENTER)
	harness.click(Vector2(5, 5))
	harness.click(Vector2(Rr2Assets.DANCE_MOUSE_HOTSPOT.get_center()))
	_wait(harness, func(): return harness.top_script() == PANEL_SCRIPT)
	harness.module.close_overlay()
	runner.assert_true(_wait(harness, func(): return harness.module.flow.overlays().is_empty() and screen.phase == Rr2DanceScreen.Phase.PLAY) and screen.board.mouse.track_index == 0, "closing the panel restores the mouse")
	harness.press(KEY_ESCAPE)
	harness.step()
	runner.assert_true(harness.base_script() == MAIN_MENU_SCREEN and harness.exit_count == 0, "Escape from play returns to the main menu")
	harness.stop()

func _test_muted(runner: Node) -> void:
	var harness = _start(runner, 0, 0, 0, false)
	var finished = _finish_round(harness)
	runner.assert_true(finished and harness.screen().rules.item_count == 1, "with speech off a right order still advances")
	harness.stop()
