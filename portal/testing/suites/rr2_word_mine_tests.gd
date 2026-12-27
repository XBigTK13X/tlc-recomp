extends "res://testing/suites/rr2_word_mine_test_support.gd"

const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const WORD_MINE_SCREEN = "res://game/rr2/word_mine/word_mine_screen.gd"
const MAIN_MENU_SCREEN = "res://game/rr2/screen/rr2_main_menu_screen.gd"
const PANEL_SCRIPT = "res://game/rr2/overlay/rr2_control_panel.gd"

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_keys(runner)
	_test_layout(runner)
	_test_stored_rewards(runner)
	_test_sign_text(runner)
	_test_wrong_pick(runner)
	_test_correct_pick(runner)
	_test_selection_and_lock(runner)
	_test_typing(runner)
	_test_gold_item(runner)
	_test_gem(runner)
	_test_level_up(runner)
	_test_mat_and_level_change(runner)
	_test_leaving_and_sign(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "Word Mine logs no errors " + str(errors))

func _test_keys(runner: Node) -> void:
	var pack = TlcPack.open_path(PACK_PATH)
	var words = Rr2Words.from_pack(pack)
	var sheets = pack.keys(TlcPack.KIND_SHEETS)
	var sounds = pack.keys(TlcPack.KIND_SOUNDS)
	var missing: Array = []
	for level in Rr2Assets.ACTIVITY_LEVEL_COUNT:
		for offset in Rr2Assets.WORD_MINE_GEM_OFFSET + 1:
			var key = Rr2Assets.word_mine_tile_sheet(level, offset)
			if not sheets.has(key):
				missing.append(key)
	for pair_index in words.compound_pairs().size():
		if pair_index == Rr2WordMineRules.UNUSED_PAIR:
			continue
		if not sheets.has(Rr2Assets.word_mine_picture(pair_index)):
			missing.append(Rr2Assets.word_mine_picture(pair_index))
		for sound_id in Rr2Assets.WORD_MINE_PAIR_SOUNDS[pair_index]:
			if not sounds.has(Rr2Assets.word_mine_sound(sound_id)):
				missing.append(Rr2Assets.word_mine_sound(sound_id))
	var records: Array = words.patterns().map(func(record): return Rr2Assets.word_mine_record_sound(Rr2WordMineRules.TYPING_LEVEL, record.sound_id))
	for level in [Rr2WordMineRules.PREFIX_LEVEL, Rr2WordMineRules.SUFFIX_LEVEL]:
		for group_index in words.family_group_count(level):
			records.append_array(words.family_words(level, group_index).map(func(record): return Rr2Assets.word_mine_record_sound(level, record.sound_id)))
	missing.append_array(records.filter(func(key): return not sounds.has(key)))
	runner.assert_true(missing.is_empty(), "every Word Mine helper key resolves in the pack " + str(missing.slice(0, 8)))
	pack.close()

func _placed(actor: TlcActor, sheet_key: String, base_position: Vector2i, layer: int) -> bool:
	return actor.sheet.key == sheet_key and actor.base_position == base_position and actor.layer == layer

func _test_layout(runner: Node) -> void:
	for level in Rr2Assets.ACTIVITY_LEVEL_COUNT:
		var harness = _start(runner, level)
		var screen = harness.screen()
		var board = screen.board
		var fixed = harness.module.stage.background_key == Rr2Assets.WORD_MINE_PLAY_BACKGROUND
		fixed = fixed and _placed(board.ambient, Rr2Assets.WORD_MINE_AMBIENT, Vector2i(240, 244), 0) and _placed(board.mat, Rr2Assets.WORD_MINE_MAT, Vector2i(15, 306), 1)
		fixed = fixed and _placed(screen.word_sign.board_actor, Rr2Assets.WORD_MINE_SIGN, Vector2i(202, 154), 0) and _placed(board.level_cover, Rr2Assets.WORD_MINE_LEVEL_COVER, Vector2i(397, 172), 7)
		fixed = fixed and _placed(board.body, Rr2Assets.WORD_MINE_BODY, Vector2i(20, 144), 4) and _placed(board.head, Rr2Assets.WORD_MINE_HEAD, Vector2i(29, 79), 5) and _placed(board.idle_head, Rr2Assets.WORD_MINE_IDLE_HEAD, Vector2i(29, 79), 5)
		fixed = fixed and _placed(board.poses[3], Rr2Assets.WORD_MINE_REACTIONS[3], Vector2i(20, 144), 5) and _placed(board.gold_convert, Rr2Assets.WORD_MINE_GOLD_CONVERT, Vector2i(112, 330), 2)
		fixed = fixed and _placed(board.gold[9], Rr2Assets.WORD_MINE_GOLD_ITEM, Vector2i(328, 334), 0) and board.sparkles.size() == 3
		var hidden = _shown(board.poses + board.gems + board.gold + board.sparkles + [board.level_cover, board.idle_head, board.answer_cart, board.wrong_cart, board.outline, board.pick_puff, board.tile_burst]) == 0
		runner.assert_true(fixed and hidden, "level %d places the fixed actors and hides the rest" % level)
		var base = Rr2Assets.WORD_MINE_TILE_SHEET_BASES[level]
		var count = 3 if level == 3 else 6
		var tiles = board.tiles.size() == count and _shown(board.tiles) == count
		for ii in board.tiles.size():
			tiles = tiles and _placed(board.tiles[ii], "WM:" + str(base + ii), Rr2Assets.WORD_MINE_TILE_RECTS[ii].position, 0)
			tiles = tiles and board.tile_labels[ii].visible == (level != 3) and board.tile_labels[ii].text == screen.rules.current.tiles[ii].text
		tiles = tiles and _placed(board.answer_cart, "WM:" + str(base + 6), Vector2i(350, 94), 5) and _placed(board.wrong_cart, "WM:" + str(base + 7), Vector2i(346, 94), 3)
		tiles = tiles and board.outline.sheet.key == "WM:" + str(base + 8) and _placed(board.gems[2], "WM:" + str(base + 9), Vector2i(466, 294), 8)
		runner.assert_true(tiles, "level %d uses its tile sheets and shows %d carts" % [level, count])
		runner.assert_true(board.rectangles.size() == (3 if level == 3 else 0) and screen.word_sign.level_digit.text == str(level + 1), "level %d shows its rectangles and digit" % level)
		harness.stop()

func _test_stored_rewards(runner: Node) -> void:
	var harness = _start(runner, 1, 4, 2)
	var board = harness.screen().board
	runner.assert_true(_shown(board.gold) == 4 and _shown(board.gems) == 2 and board.gold[3].is_active() and board.gems[1].is_active(), "stored gold and gems are shown on entry")
	harness.stop()

func _at(label: TlcTextLabel, point_x: int, text: String) -> bool:
	return label.text == text and label.anchor_point == Vector2i(point_x, 174)

func _test_sign_text(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	var word_sign = screen.word_sign
	var current = screen.rules.current
	var width = word_sign.shown_label.measure(current.shown)
	current.blank_first = false
	word_sign.show_prompt(current, "")
	var given_first = _at(word_sign.shown_label, 286 - width, current.shown) and _at(word_sign.blank_label, 286, "____")
	current.blank_first = true
	word_sign.show_prompt(current, "")
	var given_second = _at(word_sign.shown_label, 286, current.shown) and _at(word_sign.blank_label, 286 - word_sign.blank_label.measure("____"), "____")
	runner.assert_true(given_first and given_second, "L0 sign text sits on the side of the blank")
	var pair_index = current.target_index
	runner.assert_true(word_sign.picture.sheet.key == "WM:" + str(12072 + 3 * pair_index) and word_sign.picture.layer == 1, "L0 shows the picture of the compound word")
	harness.stop()
	for level in [1, 2, 3]:
		harness = _start(runner, level)
		screen = harness.screen()
		word_sign = screen.word_sign
		current = screen.rules.current
		width = word_sign.shown_label.measure(current.shown)
		var placed = false
		if level == 1:
			placed = _at(word_sign.shown_label, 266, current.shown) and _at(word_sign.blank_label, 266 + width, "____")
		elif level == 2:
			placed = _at(word_sign.shown_label, 310 - width, current.shown) and _at(word_sign.blank_label, 310 - word_sign.blank_label.measure("____") - width, "____")
		else:
			var blank = "____" if current.max_letters == 5 else "_ _ _"
			placed = _at(word_sign.shown_label, 266, current.shown) and _at(word_sign.rest_label, 266 + width, blank)
		runner.assert_true(placed and word_sign.picture == null, "L%d sign text matches the layout" % level)
		harness.stop()

func _test_wrong_pick(runner: Node) -> void:
	for level in [0, 1]:
		var harness = _start(runner, level)
		var screen = harness.screen()
		var tile_index = _tile_where(harness, false)
		var line = screen.pick_line(screen.rules.current.tiles[tile_index])
		var prompt = [screen.word_sign.shown_label.text, screen.word_sign.blank_label.text]
		harness.played = []
		_click_tile(harness, tile_index)
		var settled = _idle(harness)
		runner.assert_true(settled and _in_order(harness.played, [line, Rr2Assets.WORD_MINE_CART_LEAVES_SOUND, Rr2Assets.word_mine_sound(11809), Rr2Assets.WORD_MINE_WRONG_CART_SOUND, Rr2Assets.WORD_MINE_WRONG_CART_END_SOUND]), "L%d wrong pick requests its sounds in order %s" % [level, str(harness.played)])
		runner.assert_true(not screen.board.tiles[tile_index].is_active() and not screen.board.tile_labels[tile_index].visible and not screen.board.level_cover.is_active(), "L%d wrong cart stays gone" % level)
		runner.assert_true([screen.word_sign.shown_label.text, screen.word_sign.blank_label.text] == prompt and screen.rules.try_count == 1, "L%d wrong pick leaves the sign and counts a try" % level)
		harness.stop()

func _resting(actor: TlcActor) -> bool:
	return actor.is_active() and actor.track_index == Rr2Assets.SheetTrack.FIRST

func _test_correct_pick(runner: Node) -> void:
	for level in [0, 2]:
		var harness = _start(runner, level)
		var screen = harness.screen()
		var tile_index = _tile_where(harness, true)
		var tile = screen.rules.current.tiles[tile_index]
		var wanted = [screen.pick_line(tile), Rr2Assets.WORD_MINE_CART_LEAVES_SOUND, Rr2Assets.WORD_MINE_ANSWER_CART_SOUND, screen.answer_line(tile)]
		var first_target = screen.rules.current.target_index
		harness.played = []
		_click_tile(harness, tile_index)
		var filled = _wait(harness, func(): return screen.word_sign.blank_label.text == tile.text)
		runner.assert_true(filled and screen.word_sign.board_actor.state == TlcActor.ActorState.IDLE, "L%d correct pick fills the sign" % level)
		var settled = _idle(harness)
		runner.assert_true(settled and _in_order(harness.played, wanted), "L%d correct pick requests its sounds in order %s" % [level, str(harness.played)])
		if level == 0:
			runner.assert_true(screen.rules.current.target_index != first_target and screen.word_sign.blank_label.text == "____" and _shown(screen.board.tiles) == 6, "L0 starts a new round after one answer")
		else:
			var listed = screen.word_sign.list_labels[0]
			runner.assert_true(listed.text == tile.text + screen.rules.current.shown and listed.anchor_point == Vector2i(310 - listed.measure(listed.text), 205) and screen.word_sign.blank_label.text == "____", "L2 lists the built word and shows the prompt again")
			runner.assert_true(not screen.board.is_posing() and _resting(screen.board.head) and _resting(screen.board.body), "the rabbit rests again after its reaction")
		harness.stop()

func _test_selection_and_lock(runner: Node) -> void:
	var harness = _start(runner, 1)
	var screen = harness.screen()
	harness.press(KEY_RIGHT)
	var first = screen.rules.selected_tile == 0 and screen.board.outline.is_active() and screen.board.outline.base_position == Vector2i(68, 35)
	harness.press(KEY_DOWN)
	harness.press(KEY_RIGHT)
	var moved = screen.rules.selected_tile == 4 and screen.board.outline.base_position == Vector2i(221, 75)
	harness.step()
	runner.assert_true(first and moved and screen.board.outline_label.text == screen.rules.current.tiles[4].text, "arrow keys move the outline and its text")
	var sparkled = _wait(harness, func(): return _shown(screen.board.sparkles) > 0)
	runner.assert_true(sparkled, "sparkles play around the selection")
	harness.press(KEY_ENTER)
	runner.assert_true(screen.phase == Rr2WordMineScreen.Phase.RESOLVING and not screen.rules.current.tiles[4].present and not screen.board.outline.is_active(), "Enter picks the selected tile")
	var tries = screen.rules.try_count
	var other = _tile_where(harness, false)
	_click_tile(harness, other)
	for keycode in [KEY_RIGHT, KEY_ENTER, KEY_ESCAPE]:
		harness.press(keycode)
	harness.click(_point(Rr2Assets.WORD_MINE_SIGN_SPOT))
	harness.click(_point(Rr2Assets.PANEL_ACTIVITY_OPEN_SPOTS[0]))
	runner.assert_true(screen.rules.try_count == tries and screen.rules.current.tiles[other].present and screen.rules.selected_tile == -1 and screen.phase == Rr2WordMineScreen.Phase.RESOLVING, "input during resolution changes nothing")
	var settled = _idle(harness)
	runner.assert_true(settled and harness.base_script() == WORD_MINE_SCREEN and harness.module.flow.overlays().is_empty(), "Escape during resolution is not buffered")
	harness.stop()

func _test_typing(runner: Node) -> void:
	var harness = _start(runner, 3)
	var screen = harness.screen()
	harness.finishes_sounds = false
	_click_tile(harness, 0)
	harness.press(KEY_R)
	var typed = screen.word_sign.blank_label.text == "r" and _requested(harness, Rr2Assets.WORD_MINE_TYPING_SOUND) and screen.rules.current.tiles[0].present
	var blanks = Rr2Assets.WORD_MINE_TYPING_BLANKS[screen.rules.current.max_letters]
	typed = typed and screen.word_sign.rest_label.text == blanks[1] and screen.rules.selected_tile == -1
	runner.assert_true(typed, "a typed letter updates the sign and requests the typing sound")
	_type(harness, "zq")
	runner.assert_true(screen.board.outline.is_active() and screen.rules.selected_tile == 0 and screen.word_sign.rest_label.text == blanks[3], "three letters outline the first cart")
	harness.press(KEY_BACKSPACE)
	runner.assert_true(screen.word_sign.blank_label.text == "rz" and not screen.board.outline.is_active(), "Backspace erases a letter and the outline")
	_type(harness, "q")
	harness.host.sound.stop()
	harness.played = []
	harness.press(KEY_ENTER)
	runner.assert_true(_requested(harness, Rr2Assets.WORD_MINE_TYPING_SOUND) and screen.word_sign.blank_label.text == "" and not screen.board.outline.is_active() and screen.rules.try_count == 1 and screen.phase == Rr2WordMineScreen.Phase.IDLE, "a rejected word clears and stays open")
	var pattern = screen.rules.current.target_index
	harness.press(KEY_ENTER)
	runner.assert_true(screen.rules.current.target_index != pattern and screen.word_sign.shown_label.text == screen.rules.current.shown and screen.rules.try_count == 1, "Enter on nothing typed changes the pattern")
	harness.finishes_sounds = true
	harness.step()
	var ending = _legal_ending(harness)
	var answered = _answer(harness) and _wait(harness, func(): return screen.word_sign.board_actor.state == TlcActor.ActorState.IDLE)
	runner.assert_true(answered and screen.word_sign.blank_label.text == ending, "an accepted word sends a cart and fills the sign")
	var settled = _idle(harness)
	runner.assert_true(settled and _shown(screen.board.tiles) == 2 and screen.word_sign.list_labels[0].text == screen.rules.current.shown + ending, "the accepted word is listed and its cart is gone")
	harness.stop()

func _test_gold_item(runner: Node) -> void:
	for level in [1, 3]:
		var harness = _start(runner, level)
		var screen = harness.screen()
		var first_target = screen.rules.current.target_index
		var built = _answer_times(harness, 2)
		var listed = screen.word_sign.list_labels.filter(func(label): return label.text != "").size()
		runner.assert_true(built and listed == 2 and _shown(screen.board.gold) == 0, "L%d lists two built words before the third" % level)
		harness.played = []
		var answered = _answer(harness)
		var wiped = _wait(harness, func(): return not screen.board.mat.visible)
		var hidden = not screen.board.ambient.visible and not screen.board.body.visible and not screen.word_sign.board_actor.visible and not screen.word_sign.shown_label.visible
		var wipe_ticks = harness.step_until(func(): return screen.board.mat.visible, STEP_LIMIT)
		runner.assert_true(answered and wiped and hidden and wipe_ticks == 10, "L%d third answer wipes for 10 ticks (%d)" % [level, wipe_ticks])
		var settled = _idle(harness)
		runner.assert_true(settled and harness.played.has(Rr2Assets.WORD_MINE_GOLD_SOUND) and _shown(screen.board.gold) == 1 and screen.board.gold[0].layer == 1, "L%d third answer adds a gold item" % level)
		runner.assert_true(screen.rules.current.target_index != first_target and screen.word_sign.list_labels[0].text == "" and screen.rules.answered_tiles.is_empty(), "L%d third answer starts a new round" % level)
		runner.assert_true(Rr2Session.load_from(SAVE_DIRECTORY).item_count(PROFILE_NAME, ACTIVITY, level) == 1, "L%d saves the gold item" % level)
		harness.stop()

func _test_gem(runner: Node) -> void:
	for gems in [0, 1]:
		var harness = _start(runner, 0, 9, gems)
		var screen = harness.screen()
		harness.played = []
		var answered = _answer_times(harness, 3)
		var wanted = [Rr2Assets.WORD_MINE_GOLD_SOUND, Rr2Assets.WORD_MINE_FULL_GOLD_SPEECH, Rr2Assets.WORD_MINE_NEXT_GEM_SPEECH, Rr2Assets.WORD_MINE_GEM_SOUND]
		runner.assert_true(answered and _in_order(harness.played, wanted), "the tenth item says its lines and shows a gem %s" % str(harness.played))
		runner.assert_true(_shown(screen.board.gems) == gems + 1 and _shown(screen.board.gold) == 0 and screen.rules.gem_count == gems + 1 and screen.board.gems[gems].layer == 8, "%d held gems become %d and the gold empties" % [gems, gems + 1])
		harness.stop()

func _test_level_up(runner: Node) -> void:
	for level in [0, 3]:
		var harness = _start(runner, level, 9, 2)
		var screen = harness.screen()
		harness.played = []
		var answered = _answer_times(harness, 3)
		var next_level = mini(level + 1, 3)
		var lines = Rr2Assets.WORD_MINE_LEVEL_FINISHED_SPEECH[level]
		runner.assert_true(answered and _in_order(harness.played, [Rr2Assets.WORD_MINE_FULL_GOLD_SPEECH, Rr2Assets.WORD_MINE_GEM_SOUND, lines[0], lines[1]]) and not harness.played.has(Rr2Assets.WORD_MINE_NEXT_GEM_SPEECH), "the third gem says the level lines %s" % str(harness.played))
		var rebuilt = screen.rules.level == next_level and screen.word_sign.level_digit.text == str(next_level + 1) and _shown(screen.board.gems) == 0 and screen.board.mat.visible
		var saved = Rr2Session.load_from(SAVE_DIRECTORY)
		runner.assert_true(rebuilt and saved.level(PROFILE_NAME, ACTIVITY) == next_level, "level %d rebuilds at level %d and saves it" % [level, next_level])
		runner.assert_true(saved.activity_flags(PROFILE_NAME, ACTIVITY, level) & Rr2WordMineScreen.LEVEL_COMPLETE_FLAG != 0 and saved.gem_count(PROFILE_NAME, ACTIVITY, level) == 0, "level %d is stored as completed" % level)
		harness.stop()

func _test_mat_and_level_change(runner: Node) -> void:
	var harness = _start(runner, 0)
	var screen = harness.screen()
	harness.click(_point(Rr2Assets.PANEL_ACTIVITY_OPEN_SPOTS[0]))
	runner.assert_true(harness.module.flow.overlays().is_empty() and screen.board.mat.layer == 0 and screen.board.idle_head.track_index == 3, "the mat plays before the panel opens")
	var opened = _wait(harness, func(): return harness.top_script() == PANEL_SCRIPT)
	runner.assert_true(opened and screen.board.mat.state == TlcActor.ActorState.HELD and harness.module.flow.top_screen().context == ACTIVITY, "the panel opens when the mat is done")
	harness.module.close_overlay()
	harness.step(2)
	runner.assert_true(screen.phase == Rr2WordMineScreen.Phase.IDLE and screen.board.mat.state == TlcActor.ActorState.IDLE and screen.board.mat.layer == 1, "closing the panel returns the mat to its first cel")
	var session = harness.module.session
	_click_tile(harness, _tile_where(harness, false))
	_idle(harness)
	session.set_level(PROFILE_NAME, ACTIVITY, 2)
	harness.module.restart_level_on_base_screen()
	harness.step()
	var rebuilt = screen.rules.level == 2 and screen.word_sign.level_digit.text == "3" and screen.board.tiles[0].sheet.key == Rr2Assets.word_mine_tile_sheet(2, 0) and screen.rules.try_count == 0
	var cleared = session.activity_flags(PROFILE_NAME, ACTIVITY, 0) == 0 and screen.phase == Rr2WordMineScreen.Phase.LESSON
	runner.assert_true(rebuilt and cleared and session.try_count(PROFILE_NAME, ACTIVITY, 0) == 1, "a level change saves the old level, clears the lesson flags, rebuilds, and replays the lesson")
	harness.stop()

func _test_leaving_and_sign(runner: Node) -> void:
	var harness = _start(runner, 0, 3, 1)
	var screen = harness.screen()
	harness.finishes_sounds = false
	var current = screen.rules.current
	var pair_sounds = Rr2Assets.WORD_MINE_PAIR_SOUNDS[current.target_index]
	harness.click(_point(Rr2Assets.WORD_MINE_SIGN_SPOT))
	var half = harness.host.sound.current_key() == Rr2Assets.word_mine_sound(pair_sounds[1 if current.blank_first else 0])
	harness.host.sound.notify_playback_finished()
	var compound = _wait(harness, func(): return harness.host.sound.current_key() == Rr2Assets.word_mine_sound(pair_sounds[2]))
	runner.assert_true(half and compound, "the L0 sign says the given half then the compound")
	harness.finishes_sounds = true
	_idle(harness)
	_answer_times(harness, 1)
	_click_tile(harness, _tile_where(harness, false))
	_idle(harness)
	harness.press(KEY_ESCAPE)
	harness.step()
	runner.assert_true(harness.base_script() == MAIN_MENU_SCREEN, "Escape returns to the main menu")
	harness.module.show_activity(ACTIVITY)
	harness.step()
	harness.press(KEY_ENTER)
	screen = harness.screen()
	var kept = screen.rules.correct_count == 1 and screen.rules.try_count == 2 and screen.rules.item_count == 3 and screen.rules.gem_count == 1
	runner.assert_true(kept and _shown(screen.board.gold) == 3 and _shown(screen.board.gems) == 1, "counters, gold, and gems persist across a re-entry")
	harness.stop()
	for level in [1, 3]:
		harness = _start(runner, level)
		screen = harness.screen()
		harness.finishes_sounds = false
		var target = screen.rules.current.target_index
		var words = harness.module.words()
		var record = words.patterns()[target] if level == 3 else words.family_words(level, target)[0]
		harness.click(_point(Rr2Assets.WORD_MINE_SIGN_SPOT))
		runner.assert_true(harness.host.sound.current_key() == Rr2Assets.word_mine_record_sound(level, record.sound_id) and screen.board.head.track_index == 1, "L%d sign click requests the label speech" % level)
		harness.stop()
