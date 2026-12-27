extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const PACK_PATH = "res://retail/rr3.tlczip"
const SAVE_DIRECTORY = "user://test_rr3_scoop/"
const PROFILE_NAME = "Amy"
const SCOOP = "whats_the_scoop"
const SCOOP_SCREEN = "res://game/rr3/whats_the_scoop/scoop_screen.gd"
const MAIN_MENU_SCREEN = "res://game/rr3/screen/rr3_main_menu_screen.gd"
const ALL_INSTRUCTIONS_SEEN = 0xFFFFF
const STEP_LIMIT = 800
const SEED = 11

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: Rr3Module
	var played: Array = []

	func screen() -> Rr3ScoopScreen:
		return module.flow.base_screen() as Rr3ScoopScreen

	func record(key: String) -> void:
		played.append(key)

	func wait_phase(phase: Rr3ScoopScreen.Phase) -> bool:
		return step_until(func(): return screen() != null and screen().phase == phase, STEP_LIMIT) >= 0

	func click_rect(rect: Rect2i) -> void:
		click(Vector2(rect.get_center()))

	func live_sheets() -> Array:
		return screen().actors().filter(func(actor): return actor.is_active()).map(func(actor): return actor.sheet.key)

	func actor_of(sheet_key: String) -> TlcActor:
		for actor in screen().actors():
			if actor.sheet.key == sheet_key and actor.is_active():
				return actor
		return null

	func wait_sheet(sheet_key: String) -> bool:
		return step_until(func(): return actor_of(sheet_key) != null, STEP_LIMIT) >= 0

	func wrong_desk(offset: int = 1) -> int:
		return (screen().rules.phrase.desk + offset) % Rr3ScoopRules.DESK_COUNT

	func ink_at(point: Vector2i) -> int:
		return int(screen().board.image.get_data()[(point.y * screen().board.image.get_width() + point.x) * 2])

	func board_shows(sheet_key: String, cel_index: int, point: Vector2i, rows: int = -1) -> bool:
		var sheet = pack.sheet(sheet_key)
		var cel = sheet.atlas_texture.get_image().get_region(sheet.cel_regions[cel_index])
		var pixels = cel.get_data()
		for yy in cel.get_height() if rows < 0 else rows:
			for xx in cel.get_width():
				var offset = (yy * cel.get_width() + xx) * 2
				if pixels[offset + 1] != 0 and ink_at(point + Vector2i(xx, yy)) != pixels[offset]:
					return false
		return true

	func _module() -> TlcShellModule:
		return module

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_keys(runner)
	_test_layout(runner)
	_test_input(runner)
	_test_sheet_sounds(runner)
	_test_replay(runner)
	_test_right(runner)
	_test_wrong(runner)
	_test_rounds(runner)
	_test_instruction_and_options(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "What's the Scoop logs no errors " + str(errors))

func _start(runner: Node, level: int = 0, rounds: int = 0, instructions_seen: bool = true) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var session = Rr3Session.load_from(SAVE_DIRECTORY)
	session.create_profile(PROFILE_NAME)
	session.set_active_profile(PROFILE_NAME)
	session.set_level(PROFILE_NAME, SCOOP, level)
	session.set_round_count(PROFILE_NAME, SCOOP, rounds)
	if instructions_seen:
		session.set_level_instruction_mask(PROFILE_NAME, ALL_INSTRUCTIONS_SEEN)
	session.set_second_instruction_mask(PROFILE_NAME, ALL_INSTRUCTIONS_SEEN)
	session.save()
	var harness = Harness.new()
	harness.attach(runner, "rr3", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = Rr3Module.new()
	harness.start_module()
	harness.module.stage.random.seed = SEED
	harness.host.sound.finished.connect(harness.record)
	harness.module.restart_activity(SCOOP)
	harness.step_until(func(): return harness.screen() != null, STEP_LIMIT)
	return harness

func _saved() -> Rr3Session:
	return Rr3Session.load_from(SAVE_DIRECTORY)

func _test_keys(runner: Node) -> void:
	var pack = TlcPack.open_path(PACK_PATH)
	var words = Rr3Words.from_pack(pack)
	var sheets = pack.keys(TlcPack.KIND_SHEETS)
	var sounds = pack.keys(TlcPack.KIND_SOUNDS)
	var wanted_sheets = [Rr3Assets.SCOOP_LABELS, Rr3Assets.SCOOP_PHRASE_PLATE, Rr3Assets.SCOOP_PHRASE_ARRIVAL, Rr3Assets.SCOOP_PHRASE_DEPARTURE,
		Rr3Assets.SCOOP_REVEAL, Rr3Assets.SCOOP_FOREGROUND_PIECES, Rr3Assets.SCOOP_DESK_EDGE, Rr3Assets.SCOOP_DIALOG_OPEN, Rr3Assets.SCOOP_DIALOG_TALK,
		Rr3Assets.SCOOP_DIALOG_CLOSE_FIRST, Rr3Assets.SCOOP_DIALOG_CLOSE_LATER, Rr3Assets.SCOOP_DIALOG_BOX]
	wanted_sheets.append_array(Rr3Assets.SCOOP_BOARD_PICTURES + Rr3Assets.SCOOP_DESK_IDLES + Rr3Assets.SCOOP_RIGHT_REACTIONS + Rr3Assets.SCOOP_WRONG_REACTIONS)
	var missing = wanted_sheets.filter(func(key): return not sheets.has(key))
	var voices = [Rr3Assets.SCOOP_VOICE_NO, Rr3Assets.SCOOP_VOICE_SORRY, Rr3Assets.SCOOP_VOICE_PART_IS, Rr3Assets.SCOOP_VOICE_PART_END]
	for desk in Rr3ScoopRules.DESK_COUNT:
		voices.append(Rr3Assets.scoop_desk_voice(desk, false))
		for variant in Rr3ScoopRules.RIGHT_VOICE_VARIANT_COUNT:
			voices.append(Rr3Assets.scoop_desk_voice(desk, true, variant))
	for level in Rr3Assets.ACTIVITY_LEVEL_COUNT:
		for part_index in Rr3ScoopRules.PART_COUNTS[level]:
			for record in words.scoop_phrases(level, part_index):
				voices.append(Rr3Assets.scoop_phrase_voice(words.scoop_sound_container(level), int(record.sound_id)))
			for kind in Rr3ScoopDialog.VOICE_KINDS.values():
				voices.append(Rr3Assets.scoop_feedback_voice(words.scoop_feedback_sound_id(kind, part_index)))
	missing.append_array(voices.filter(func(key): return not sounds.has(key)))
	runner.assert_true(missing.is_empty(), "every Scoop key resolves in the pack " + str(missing.slice(0, 8)))
	pack.close()

func _test_layout(runner: Node) -> void:
	for level in Rr3Assets.ACTIVITY_LEVEL_COUNT:
		var harness = _start(runner, level, level)
		harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
		var screen = harness.screen()
		var label = "level " + str(level)
		runner.assert_true(harness.module.stage.palette_key == Rr3Assets.SCOOP_BOARD_PALETTES[level] and screen.board.level == level, label + " uses its palette")
		runner.assert_true(harness.ink_at(Vector2i(2, 2)) == Rr3Assets.ACTIVITY_FRAME_FILL_INK, label + " fills the band")
		runner.assert_true(screen.frame.digit.cel == Rr3Assets.ACTIVITY_LEVEL_DIGIT_FIRST_CEL + level and screen.frame.digit.position == Vector2(Rr3Assets.ACTIVITY_LEVEL_DIGIT_POSITION), label + " shows its digit")
		var positions = screen.frame.tokens.map(func(token): return token.position)
		runner.assert_true(positions == range(level).map(func(ii): return Vector2(32 + 8 * ii, 303)), label + " shows one token per stored round")
		runner.assert_true(harness.board_shows(Rr3Assets.SCOOP_BOARD_PICTURES[level], 0, Rr3Assets.SCOOP_BOARD_PICTURE_POSITION, 100), label + " shows its board picture")
		for desk in range(1, Rr3ScoopRules.DESK_COUNT):
			var point: Vector2i = Rr3Assets.SCOOP_LABEL_RECTS[desk].position + Vector2i(0, Rr3Assets.SCOOP_LABEL_PART_OFFSET_Y)
			runner.assert_true(harness.board_shows(Rr3Assets.SCOOP_LABELS, screen.rules.desk_parts[desk], point), label + " labels desk " + str(desk))
		var bar = screen.frame.get_children().filter(func(node): return node is Rr3CelSprite and node.sheet.key == Rr3Assets.ACTIVITY_BAR and node.cel == 0)
		runner.assert_true(bar.size() == 1 and bar[0].position == Vector2(Rr3Assets.ACTIVITY_BAR_POSITION), label + " places the bottom bar")
		var black_changed = []
		for desk in Rr3ScoopRules.DESK_COUNT:
			var box: Rect2i = Rr3Assets.SCOOP_LABEL_RECTS[desk]
			var found = false
			for yy in box.size.y:
				for xx in box.size.x:
					found = found or harness.ink_at(box.position + Vector2i(xx, yy)) == Rr3Assets.SCOOP_HIGHLIGHT_INK
			black_changed.append(found)
		runner.assert_true(black_changed == [true, false, false, false], label + " highlights desk 0 only " + str(black_changed))
		runner.assert_true(screen.board.idles.all(func(idle): return idle.is_active() and idle.layer - screen.layer_base == Rr3ScoopBoard.IDLE_LAYER), label + " runs the desk idles on layer 1")
		runner.assert_true(screen.board.desk_edge.layer > screen.board.idles[0].layer and screen.board.foreground.all(func(piece): return piece.layer > screen.board.desk_edge.layer), label + " keeps the edge and foreground above the idles")
		runner.assert_true(screen.frame.prompt_index == Rr3Assets.ACTIVITY_PROMPT_CHOOSE and screen.frame.meter_pieces.is_empty(), label + " starts with the choose prompt")
		runner.assert_true(screen.board.plate != null and screen.board.phrase_block.runs.size() > 0, label + " shows the phrase")
		var block = screen.board.phrase_block
		var expected_y = Rr3Assets.SCOOP_PHRASE_RECT.position.y + (Rr3Assets.SCOOP_PHRASE_SINGLE_LINE_OFFSET if block.text_size().y < Rr3Assets.SCOOP_PHRASE_SINGLE_LINE_LIMIT else 0)
		runner.assert_true(block.origin.y == expected_y, label + " places the phrase by its height")
		harness.stop()

func _test_input(runner: Node) -> void:
	var harness = _start(runner)
	runner.assert_true(harness.wait_sheet(Rr3Assets.SCOOP_PHRASE_ARRIVAL), "a phrase arrives")
	var screen = harness.screen()
	harness.press(KEY_RIGHT)
	harness.press(KEY_ENTER)
	runner.assert_true(screen.rules.selected_desk == 0 and screen.phase == Rr3ScoopScreen.Phase.BUSY, "input during a sequence is dropped")
	harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
	harness.press(KEY_LEFT)
	runner.assert_true(screen.rules.selected_desk == 3 and screen.board.highlighted_desk == 3, "Left wraps the highlight")
	harness.press(KEY_RIGHT)
	runner.assert_true(screen.board.highlighted_desk == 0 and screen.phase == Rr3ScoopScreen.Phase.WAITING, "Right wraps back without answering")
	harness.press(KEY_SPACE)
	runner.assert_true(screen.phase == Rr3ScoopScreen.Phase.WAITING, "other keys do nothing")
	harness.press(KEY_ENTER)
	runner.assert_true(screen.phase == Rr3ScoopScreen.Phase.BUSY, "Enter answers the highlighted desk")
	harness.press(KEY_ESCAPE)
	harness.step_until(func(): return harness.base_script() == MAIN_MENU_SCREEN, STEP_LIMIT)
	runner.assert_true(harness.base_script() == MAIN_MENU_SCREEN, "Escape leaves during a sequence")
	harness.stop()
	for rects in [Rr3Assets.SCOOP_DESK_RECTS, Rr3Assets.SCOOP_REPORTER_RECTS]:
		harness = _start(runner)
		harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
		screen = harness.screen()
		var desk = harness.wrong_desk()
		harness.click_rect(rects[desk])
		runner.assert_true(screen.board.highlighted_desk == desk and screen.rules.wrong_count == 0 and screen.phase == Rr3ScoopScreen.Phase.BUSY, "a click moves the highlight and answers")
		harness.step(2)
		runner.assert_true(screen.rules.wrong_count == 1, "the clicked desk is the answer")
		harness.click_rect(Rr3Assets.ACTIVITY_BACK_RECT)
		harness.step_until(func(): return harness.base_script() == MAIN_MENU_SCREEN, STEP_LIMIT)
		runner.assert_true(harness.base_script() == MAIN_MENU_SCREEN, "the back region leaves")
		harness.stop()

func _test_sheet_sounds(runner: Node) -> void:
	var harness = _start(runner)
	harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
	var screen = harness.screen()
	var arrival = harness.pack.sheet(Rr3Assets.SCOOP_PHRASE_ARRIVAL).tracks[0].filter(func(event): return event.code == Rr3Assets.EVENT_SOUND_START)
	var expected = harness.module.bank_sound(Rr3Assets.SCOOP_BOARD_BANK, arrival[0].offset_x + Rr3Assets.SCOOP_ARRIVAL_SOUND_BASE)
	runner.assert_true(expected != "" and harness.played.has(expected), "sheet sound ops use the board bank entry plus the base")
	var event = TlcAnimationEvent.create(0, 0, Rr3Assets.EVENT_SOUND_START, 0)
	var idle_sound = harness.module.bank_sound(Rr3Assets.SCOOP_BOARD_BANK, Rr3Assets.SCOOP_IDLE_SOUND_BASE)
	harness.finishes_sounds = false
	harness.host.sound.stop()
	screen.voices.speaking = true
	screen.board.idles[0].screen_callback.emit(event.code, event)
	runner.assert_true(not harness.host.sound.is_playing(), "sheet effects are silent while a voice clip plays")
	screen.voices.speaking = false
	screen.board.idles[0].screen_callback.emit(event.code, event)
	runner.assert_true(harness.host.sound.current_key() == idle_sound, "sheet effects play otherwise")
	harness.stop()

func _test_replay(runner: Node) -> void:
	var harness = _start(runner, 1)
	harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
	var screen = harness.screen()
	var voice = screen.phrase_voice(screen.rules.phrase)
	harness.finishes_sounds = false
	harness.click_rect(Rr3Assets.SCOOP_PHRASE_REGION)
	harness.step(2)
	runner.assert_true(harness.host.sound.current_key() == voice and screen.board.phrase_block.runs[0].ink == Rr3Assets.SCOOP_HIGHLIGHT_INK, "a phrase click speaks and highlights")
	harness.click_rect(Rr3Assets.SCOOP_DESK_RECTS[0])
	runner.assert_true(screen.rules.wrong_count == 0 and screen.rules.points == 0, "clicks are ignored during the replay")
	harness.host.sound.notify_playback_finished()
	harness.step(2)
	runner.assert_true(screen.phase == Rr3ScoopScreen.Phase.WAITING and screen.board.phrase_block.runs[0].ink == Rr3Assets.SCOOP_TEXT_INK, "the highlight ends with the clip")
	harness.module.set_sound(false)
	harness.click_rect(Rr3Assets.SCOOP_PHRASE_REGION)
	harness.step(2)
	runner.assert_true(harness.host.sound.current_key() == voice, "sound off runs the replay in silence")
	harness.host.sound.notify_playback_finished()
	harness.module.set_sound(true)
	harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
	harness.module.set_voice(false)
	harness.played.clear()
	harness.click_rect(Rr3Assets.SCOOP_PHRASE_REGION)
	runner.assert_true(screen.phase == Rr3ScoopScreen.Phase.WAITING and not harness.host.sound.is_playing(), "voice off replays nothing")
	harness.stop()

func _test_right(runner: Node) -> void:
	for desk in Rr3ScoopRules.DESK_COUNT:
		var harness = _start(runner)
		harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
		var screen = harness.screen()
		screen.rules.phrase.desk = desk
		harness.played.clear()
		harness.click_rect(Rr3Assets.SCOOP_DESK_RECTS[desk])
		var label = "desk " + str(desk)
		runner.assert_true(harness.wait_sheet(Rr3Assets.SCOOP_PHRASE_DEPARTURE) and screen.board.plate == null, label + " sends the phrase away")
		runner.assert_true(harness.wait_sheet(Rr3Assets.SCOOP_RIGHT_REACTIONS[desk]), label + " reacts")
		var voices = range(Rr3ScoopRules.RIGHT_VOICE_VARIANT_COUNT).map(func(variant): return Rr3Assets.scoop_desk_voice(desk, true, variant))
		var heard = func(): return harness.played.any(func(key): return voices.has(key))
		var waited = harness.step_until(heard, STEP_LIMIT)
		runner.assert_true(waited >= Rr3Assets.SCOOP_RIGHT_VOICE_DELAY_TICKS[desk], label + " delays its voice " + str(waited))
		var point = harness.module.bank_sound(Rr3Assets.SCOOP_BOARD_BANK, Rr3Assets.ACTIVITY_POINT_BANK_INDEX)
		harness.step_until(func(): return screen.frame.meter_pieces.size() == 1, STEP_LIMIT)
		var gap = harness.step_until(func(): return screen.frame.meter_pieces.size() == 2, STEP_LIMIT)
		runner.assert_true(gap == Rr3Assets.ACTIVITY_POINT_MILLISECONDS / TlcSequence.MILLISECONDS_PER_TICK, label + " counts points 500 ms apart " + str(gap))
		harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
		runner.assert_true(harness.played.count(point) == 2 and screen.rules.points == 2, label + " plays two point sounds")
		var positions = screen.frame.meter_pieces.map(func(piece): return Vector2i(piece.position))
		runner.assert_true(positions == [Rr3Assets.ACTIVITY_METER_RECTS[0].position, Rr3Assets.ACTIVITY_METER_RECTS[1].position], label + " fills the first two meter pieces")
		harness.stop()

func _test_wrong(runner: Node) -> void:
	var harness = _start(runner)
	harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
	var screen = harness.screen()
	var words = screen.words
	var phrase = screen.rules.phrase
	var target_part = phrase.part_index
	for attempt in Rr3ScoopRules.TRY_LIMIT:
		var label = "try " + str(attempt + 1)
		var desk = harness.wrong_desk()
		var chosen_part = screen.rules.desk_parts[desk]
		harness.played.clear()
		harness.click_rect(Rr3Assets.SCOOP_DESK_RECTS[desk])
		runner.assert_true(harness.wait_sheet(Rr3Assets.SCOOP_WRONG_REACTIONS[desk]), label + " reacts")
		runner.assert_true(harness.step_until(func(): return screen.dialog.text_block != null, STEP_LIMIT) >= 0, label + " opens the dialog")
		runner.assert_true(screen.dialog.box.base_position == Rr3Assets.SCOOP_DIALOG_BOX_POSITION and screen.dialog.text_block.runs.any(func(run): return run.ink == 181 and run.text == phrase.text), label + " shows the phrase in the box")
		harness.press(KEY_ENTER)
		runner.assert_true(screen.phase == Rr3ScoopScreen.Phase.BUSY and not screen.dialog.close_requested, label + " ignores input while speaking")
		harness.wait_phase(Rr3ScoopScreen.Phase.DIALOG)
		var kind = Rr3ScoopDialog.VOICE_KINDS.values()[attempt]
		var part = chosen_part if attempt == 0 else target_part
		var part_voice = Rr3Assets.scoop_feedback_voice(words.scoop_feedback_sound_id(kind, part))
		var spoken = screen.phrase_voice(phrase)
		var expected = [[Rr3Assets.SCOOP_VOICE_NO, spoken, part_voice], [Rr3Assets.SCOOP_VOICE_SORRY, spoken, part_voice], [Rr3Assets.SCOOP_VOICE_NO, spoken, Rr3Assets.SCOOP_VOICE_PART_IS, part_voice, Rr3Assets.SCOOP_VOICE_PART_END]][attempt]
		runner.assert_true(harness.played.has(Rr3Assets.scoop_desk_voice(desk, false)) and screen.dialog.voice_keys == expected, label + " speaks the desk then the dialog " + str(screen.dialog.voice_keys))
		runner.assert_true(harness.played.filter(func(key): return expected.has(key)) == expected, label + " plays the dialog voices in order")
		var revealed = attempt == Rr3ScoopRules.TRY_LIMIT - 1
		runner.assert_true(screen.frame.prompt_index == (Rr3Assets.ACTIVITY_PROMPT_GO_ON if revealed else Rr3Assets.ACTIVITY_PROMPT_TRY_AGAIN), label + " shows its prompt")
		if revealed:
			runner.assert_true(screen.board.highlighted_desk == phrase.desk, "the third miss highlights the right desk")
		match attempt:
			0: harness.press(KEY_ENTER)
			1: harness.click_rect(Rect2i(0, 300, 434, 84))
			2: harness.click(Vector2(480, 340) - Vector2(200, 330))
		var closing = Rr3Assets.SCOOP_DIALOG_CLOSE_FIRST if attempt == 0 else Rr3Assets.SCOOP_DIALOG_CLOSE_LATER
		runner.assert_true(harness.wait_sheet(closing) and screen.dialog.box == null, label + " closes")
		if revealed:
			runner.assert_true(harness.wait_sheet(Rr3Assets.SCOOP_PHRASE_DEPARTURE) and harness.actor_of(Rr3Assets.SCOOP_REVEAL) == null and screen.board.plate == null, "the phrase leaves first")
			runner.assert_true(harness.wait_sheet(Rr3Assets.SCOOP_REVEAL) and harness.actor_of(Rr3Assets.SCOOP_PHRASE_DEPARTURE) == null, "the reveal follows")
		harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
	runner.assert_true(screen.rules.points == 0 and screen.rules.phrase != phrase, "a reveal gives no points and moves on")
	harness.click_rect(Rr3Assets.SCOOP_DESK_RECTS[harness.wrong_desk()])
	harness.wait_phase(Rr3ScoopScreen.Phase.DIALOG)
	harness.press(KEY_ESCAPE)
	harness.step_until(func(): return harness.base_script() == MAIN_MENU_SCREEN, STEP_LIMIT)
	runner.assert_true(harness.base_script() == MAIN_MENU_SCREEN, "Escape leaves from the dialog")
	harness.stop()

func _answer_round(harness: Harness) -> void:
	var screen = harness.screen()
	screen.rules.points = Rr3ScoopRules.ROUND_POINTS - 2
	harness.click_rect(Rr3Assets.SCOOP_DESK_RECTS[screen.rules.phrase.desk])
	harness.step(2)
	harness.step_until(func(): return harness.screen() != null and harness.screen().phase == Rr3ScoopScreen.Phase.WAITING, STEP_LIMIT * 4)

func _test_rounds(runner: Node) -> void:
	var harness = _start(runner, 1, 5)
	harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
	_answer_round(harness)
	var screen = harness.screen()
	runner.assert_true(_saved().round_count(PROFILE_NAME, SCOOP) == 6 and screen.frame.tokens.size() == 6, "ten points save the round and add a token")
	runner.assert_true(screen.rules.points == 0 and screen.frame.prompt_index == Rr3Assets.ACTIVITY_PROMPT_CHOOSE, "a new round starts from zero")
	_answer_round(harness)
	runner.assert_true(_saved().round_count(PROFILE_NAME, SCOOP) == 0 and _saved().level(PROFILE_NAME, SCOOP) == 2, "the seventh round moves up a level")
	screen = harness.screen()
	runner.assert_true(screen.board.level == 2 and harness.module.stage.palette_key == Rr3Assets.SCOOP_BOARD_PALETTES[2] and screen.frame.tokens.is_empty(), "the board is rebuilt at the new level")
	screen.rules.points = 4
	harness.press(KEY_ESCAPE)
	harness.step_until(func(): return harness.base_script() == MAIN_MENU_SCREEN, STEP_LIMIT)
	harness.module.restart_activity(SCOOP)
	harness.step_until(func(): return harness.base_script() == SCOOP_SCREEN, STEP_LIMIT)
	harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
	runner.assert_true(harness.screen().board.level == 2 and harness.screen().rules.points == 0, "re-entry keeps the level and restarts points")
	harness.stop()
	harness = _start(runner, Rr3Session.MAX_LEVEL, Rr3ScoopRules.ROUNDS_PER_DEADLINE - 1)
	harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
	_answer_round(harness)
	runner.assert_true(_saved().level(PROFILE_NAME, SCOOP) == Rr3Session.MAX_LEVEL and _saved().round_count(PROFILE_NAME, SCOOP) == 0, "the top level stays")
	harness.stop()

func _test_instruction_and_options(runner: Node) -> void:
	var harness = _start(runner, 0, 3, false)
	runner.assert_true(harness.step_until(func(): return harness.module.flow.top_screen() is Rr3InstructionDialog, STEP_LIMIT) >= 0 and harness.screen().rules.phrase == null, "the level instruction opens the round")
	harness.press(KEY_ENTER)
	harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
	_answer_round(harness)
	runner.assert_true(harness.module.flow.overlays().is_empty(), "the instruction shows once per level")
	var screen = harness.screen()
	harness.click_rect(Rr3Assets.ACTIVITY_OPTIONS_BUTTON_RECT)
	runner.assert_true(harness.module.flow.top_screen() is Rr3OptionsScreen, "the options button opens the overlay")
	harness.press(KEY_ESCAPE)
	harness.step(2)
	harness.module.session.set_level_instruction_mask(PROFILE_NAME, ALL_INSTRUCTIONS_SEEN)
	harness.module.open_level_picker(SCOOP)
	var dialog = harness.module.flow.top_screen() as TlcFormDialog
	harness.click_rect(dialog.hotspots.spot_rect("radio:%s:2" % Rr3LevelDialogs.LEVEL_GROUP))
	harness.click_rect(dialog.hotspots.spot_rect(dialog.button_spot(Rr3LevelDialogs.DONE)))
	var previous = screen.get_instance_id()
	harness.step_until(func(): return harness.screen() != null and harness.screen().get_instance_id() != previous, STEP_LIMIT)
	harness.wait_phase(Rr3ScoopScreen.Phase.WAITING)
	runner.assert_true(harness.screen().get_instance_id() != previous and harness.screen().restarted and harness.screen().board.level == 2 and harness.screen().frame.tokens.is_empty(), "a level change restarts on the board with no rounds")
	harness.stop()
