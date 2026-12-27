extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const State = RrfMissingNotesScreen.State
const NO_KEY = RrfMissingNotesBoard.NO_KEY
const NO_PLACE = RrfMissingNotesRules.NO_PLACE
const GAP = RrfMissingNotesRules.GAP

const SAVE_DIRECTORY = "user://test_rrf_missing_notes/"
const PACK_PATH = "res://retail/rrf.tlczip"
const PLAYER_NAME = "Amy"
const SCREEN_NAME = "missing_notes"
const SEED = 58
const TICK_LIMIT = 900
const CHANGE_TICKS = 3
const PRESSED_TICKS = 3

class Harness:
	extends ShellTestSupport.ShellHarness

	static var key_points: Dictionary = {}

	var module: RrfModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrfMissingNotesScreen:
		return module.flow.base_screen() as RrfMissingNotesScreen

	func state() -> RrfMissingNotesScreen.State:
		return screen().state

	func board() -> RrfMissingNotesBoard:
		return screen().board

	func talk() -> RrfMissingNotesTalk:
		return screen().talk

	func rules() -> RrfMissingNotesRules:
		return screen().rules

	func table() -> Dictionary:
		return screen().words().table(RrfAssets.TABLE_MISSING_NOTES)

	func effects() -> Array[String]:
		return screen().effects

	func playing_keys() -> Array:
		return host.sound_pool._voices.filter(func(voice): return voice != null).map(func(voice): return voice.key)

	func speak_step() -> void:
		finish_voices()
		step()

	func speak_until(condition: Callable) -> bool:
		for ii in TICK_LIMIT:
			if condition.call():
				return true
			speak_step()
		return false

	func wait() -> bool:
		return speak_until(func(): return state() == State.WAITING and not talk().is_speaking())

	func arrive(is_cut: bool = true) -> void:
		module.replace_screen(SCREEN_NAME)
		step(CHANGE_TICKS)
		if is_cut and state() == State.GREETING:
			key(KEY_SPACE)

	func key(keycode: Key) -> void:
		module.flow.handle_input(EngineTestSupport.key_press(keycode))

	func point_of(spot: String) -> Vector2:
		return Vector2(screen().hotspots.spot_rect(spot).get_center())

	func click_spot(spot: String) -> void:
		click(point_of(spot))

	func key_point(piano_key: int) -> Vector2:
		if not key_points.has(piano_key):
			key_points[piano_key] = _find_key_point(piano_key)
		return key_points[piano_key]

	func _find_key_point(piano_key: int) -> Vector2:
		var rect = screen().hotspots.spot_rect("keys")
		var found: Array[Vector2] = []
		for yy in range(rect.position.y, rect.end.y, 3):
			for xx in range(rect.position.x, rect.end.x, 3):
				if board().key_at(Vector2i(xx, yy)) == piano_key:
					found.append(Vector2(xx, yy))
		return found[found.size() / 2] if not found.is_empty() else Vector2(-1, -1)

	func press_key(piano_key: int) -> void:
		click(key_point(piano_key))

	func right_key() -> int:
		return rules().notes()[rules().current()]

	func wrong_key() -> int:
		return (right_key() + 1) % RrfMissingNotesRules.KEY_COUNT

	func press_right() -> void:
		press_key(right_key())
		step(PRESSED_TICKS)

	func complete_phrase() -> void:
		wait()
		while state() == State.WAITING:
			press_right()

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	for test_name in [
		"_test_layout", "_test_row", "_test_playing", "_test_playing_locks", "_test_arrow", "_test_right", "_test_gap",
		"_test_wrong", "_test_under_line", "_test_gestures", "_test_keys_drawn", "_test_complete", "_test_tune",
		"_test_pierre", "_test_levels", "_test_cursors", "_test_exits", "_test_dead_keys",
	]:
		var harness = _open(runner)
		call(test_name, runner, harness)
		harness.stop()

func _open(runner: Node) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrf", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrfAssets.NATIVE_SIZE)
	harness.module = RrfModule.new()
	harness.start_module()
	harness.module.random_pick.random.seed = SEED
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	harness.module.session.clear_first_visit(SCREEN_NAME)
	harness.module.session.mark_hour_shown(12)
	harness.arrive()
	return harness

func _test_layout(runner: Node, harness: Harness) -> void:
	var screen = harness.screen()
	var board = harness.board()
	var base = screen.layer_base
	runner.assert_true(screen.stage.palette_key == RrfAssets.MISSING_NOTES_PALETTE and screen.stage.background_key == RrfAssets.MISSING_NOTES_BACKGROUND, "palette and picture")
	runner.assert_true(board.note_actors[0].layer == base + 1 and board.arrow_actor.layer == base + 2, "note and arrow layers")
	runner.assert_true(harness.talk().pierre.part_actors.all(func(actor): return actor.layer >= base + 3) and harness.talk().mat.part_actors.all(func(actor): return actor.layer >= base + 10), "character layers")
	runner.assert_true(harness.talk().mat.pose == 0 and harness.talk().pierre.pose == 0, "both in rest pose")
	runner.assert_true([board.arrow_actor, board.key_actor, board.pressed_actor, board.tile_actor, board.lit_actor].all(func(actor): return actor.drawn_cels.is_empty()), "no arrow, key, or tile")
	var opening: String = harness.talk().requested.back()
	runner.assert_true(harness.table().tune_openings.has(opening) and harness.playing_keys().all(func(sound_key): return sound_key == opening), "only the opening sounds, no music")

func _test_row(runner: Node, harness: Harness) -> void:
	var board = harness.board()
	var xs = board.places.map(func(place): return place.x)
	var ys = board.places.map(func(place): return place.y)
	runner.assert_true(board.places.size() == 16 and xs.min() == 139 and xs.max() == 520 and ys.min() == 272 and ys.max() == 280, "the sixteen places")
	var sheet = harness.screen().stage.pack.sheet(RrfAssets.MISSING_NOTES_NOTE_SHEET)
	for half in [3, 7]:
		var shown: Array[int] = []
		for place in 2 * half:
			shown.append(GAP if place == 1 else place % RrfMissingNotesRules.KEY_COUNT)
		board.lay(shown)
		var fits = true
		for place in shown.size():
			var drawn = board.note_actors[place].drawn_cels
			var frame = 0 if place == 1 else shown[place] + 1
			fits = fits and drawn[0].position == board.places[place + (1 if place >= half else 0)] and drawn[0].cel == sheet.frame_front_cel(0, frame).code
		runner.assert_true(fits, "row of " + str(half) + " notes twice")
		runner.assert_true(range(2 * half, RrfMissingNotesBoard.PLACE_COUNT).all(func(place): return board.note_actors[place].drawn_cels.is_empty()), "nothing behind the row")

func _test_playing(runner: Node, harness: Harness) -> void:
	var shown = harness.rules().shown()
	var half = shown.size() / 2
	var table = harness.table()
	var trace: Array = []
	var poses: Array = []
	var mat_frames = harness.talk().mat.shown_frames.duplicate()
	var mat_moved = false
	for ii in TICK_LIMIT:
		if harness.state() != State.PLAYING:
			break
		harness.speak_step()
		var board = harness.board()
		trace.append([board.lit_place, board.lit_key])
		poses.append([harness.talk().pierre.pose, harness.talk().pierre.shown_frames.duplicate()])
		mat_moved = mat_moved or harness.talk().mat.shown_frames != mat_frames
	var runs: Array = []
	for ii in trace.size():
		if runs.is_empty() or runs.back()[0] != trace[ii][0]:
			runs.append([trace[ii][0], trace[ii][1], 1, ii])
		else:
			runs.back()[2] += 1
	var lit = runs.filter(func(entry): return entry[0] != NO_PLACE)
	runner.assert_true(lit.map(func(entry): return entry[0]) == range(2 * half), "each place in order")
	runner.assert_true(lit.all(func(entry): return entry[2] == 10 and entry[1] == (NO_KEY if shown[entry[0]] == GAP else shown[entry[0]])), "a second on each, no key at a gap")
	var pauses: Array = []
	for ii in range(1, runs.size() - 1):
		if runs[ii][0] == NO_PLACE:
			pauses.append(runs[ii][2])
	var expected_pauses: Array = []
	for place in 2 * half - 1:
		expected_pauses.append(10 if place == half - 1 else 1)
	runner.assert_true(pauses == expected_pauses, "pauses " + str(pauses))
	var sounds = shown.map(func(note): return str(table.gap_sound) if note == GAP else str(table.note_sounds[note]))
	runner.assert_true(harness.effects() == Array(sounds, TYPE_STRING, "", null), "a sound for every place")
	runner.assert_true(poses[lit[0][3]] != poses[lit[0][3] + lit[0][2]], "Pierre has two piano poses")
	runner.assert_true(not mat_moved, "Mat does not move")
	runner.assert_true(harness.state() == State.WAITING and harness.board().lit_place == NO_PLACE and harness.talk().pierre.pose == 0, "row normal and Pierre at rest")

func _test_playing_locks(runner: Node, harness: Harness) -> void:
	var requested = harness.talk().requested.size()
	for spot in ["keys", "pierre", "mat", "progress"]:
		harness.click_spot(spot)
	harness.click(Vector2(600, 20))
	runner.assert_true(harness.state() == State.PLAYING and harness.effects().is_empty() and harness.talk().requested.size() == requested, "only the strip works while playing")
	var screen = harness.screen()
	runner.assert_true(screen.cursor_at(Vector2i(harness.key_point(0))) == 2 and screen.cursor_at(Vector2i(harness.point_of("pierre"))) == 2 and screen.cursor_at(Vector2i(harness.point_of("exit"))) == 8, "cursors while playing")
	harness.click_spot("exit")
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_screen == "studio", "the strip leaves while playing")

func _test_arrow(runner: Node, harness: Harness) -> void:
	harness.wait()
	var board = harness.board()
	var place = board.places[0]
	runner.assert_true(board.arrow_place == 0 and board.arrow_actor.drawn_cels[0].position == place + Vector2i(5, -10), "arrow above the first place")
	var frames: Array = []
	for ii in 20:
		harness.step()
		frames.append(board.arrow_frame)
	var changes: Array = []
	for ii in range(1, frames.size()):
		if frames[ii] != frames[ii - 1]:
			changes.append(ii)
	runner.assert_true(changes.size() >= 3 and changes[1] - changes[0] == 5 and changes[2] - changes[1] == 5, "the arrow blinks every half second " + str(changes))

func _test_right(runner: Node, harness: Harness) -> void:
	harness.wait()
	var board = harness.board()
	var table = harness.table()
	var note = harness.right_key()
	var effect_count = harness.effects().size()
	harness.press_key(note)
	runner.assert_true(harness.state() == State.PRESSED and board.pressed_key == note and not board.tile_actor.drawn_cels.is_empty() and board.lit_place == 0, "key, tile and lit note")
	runner.assert_true(harness.effects().back() == str(table.note_sounds[note]) and harness.talk().gesture_requested == Array([str(table.note_gestures[note])], TYPE_STRING, "", null), "note sound and gesture")
	harness.press_key(note)
	harness.click_spot("pierre")
	harness.step(PRESSED_TICKS - 1)
	runner.assert_true(harness.state() == State.PRESSED and harness.effects().size() == effect_count + 1, "clicks do nothing while pressed")
	harness.step()
	runner.assert_true(harness.state() == State.WAITING and board.pressed_key == NO_KEY and board.tile_actor.drawn_cels.is_empty() and board.lit_place == NO_PLACE, "all off after three ticks")
	runner.assert_true(board.arrow_place == 1 and harness.rules().current() == 1, "arrow one place on")

func _test_gap(runner: Node, harness: Harness) -> void:
	harness.wait()
	var board = harness.board()
	while harness.rules().shown()[harness.rules().current()] != GAP:
		harness.press_right()
	var place = harness.rules().current()
	var sheet = harness.screen().stage.pack.sheet(RrfAssets.MISSING_NOTES_NOTE_SHEET)
	var question = sheet.frame_front_cel(0, 0).code
	harness.press_key(harness.right_key())
	var lit_sheet = harness.screen().stage.pack.sheet(RrfAssets.MISSING_NOTES_LIT_SHEET)
	runner.assert_true(board.lit_place == place and board.lit_actor.drawn_cels[0].cel == lit_sheet.frame_front_cel(0, 0).code, "the question mark lights")
	harness.step(PRESSED_TICKS)
	runner.assert_true(board.note_actors[place].drawn_cels[0].cel == question, "and stays a question mark")

func _test_wrong(runner: Node, harness: Harness) -> void:
	harness.wait()
	harness.press_right()
	var board = harness.board()
	var table = harness.table()
	var key = harness.wrong_key()
	var gestures = harness.talk().gesture_requested.size()
	harness.press_key(key)
	runner.assert_true(harness.effects().back() == str(table.wrong_sounds[key]) and board.pressed_key == key and board.lit_place == NO_PLACE, "wrong sound, key and tile, no lit note")
	runner.assert_true(harness.talk().gesture_requested.size() == gestures, "no gesture")
	harness.step(PRESSED_TICKS)
	runner.assert_true(table.wrong.has(harness.talk().requested.back()) and harness.talk().is_speaking(), "Pierre's line")
	runner.assert_true(harness.state() == State.WAITING and board.arrow_place == 0 and harness.rules().current() == 0, "start over while waiting")

func _test_under_line(runner: Node, harness: Harness) -> void:
	harness.wait()
	harness.press_key(harness.wrong_key())
	harness.step(PRESSED_TICKS)
	var note = harness.right_key()
	var effect_count = harness.effects().size()
	harness.press_key(note)
	runner.assert_true(harness.state() == State.PRESSED and harness.board().pressed_key == note and harness.effects().size() == effect_count + 1, "key and sound at once")
	harness.press_key(note)
	harness.step(10)
	runner.assert_true(harness.state() == State.PRESSED and harness.rules().current() == 0 and harness.effects().size() == effect_count + 1, "judged only after the line")
	harness.speak_until(func(): return harness.state() != State.PRESSED)
	runner.assert_true(harness.state() == State.WAITING and harness.rules().current() == 1, "then judged")

func _test_gestures(runner: Node, harness: Harness) -> void:
	harness.wait()
	harness.press_right()
	runner.assert_true(harness.talk().is_gesturing(), "the gesture outlives the key")
	harness.press_key(harness.right_key())
	runner.assert_true(harness.talk().gesture_requested.size() == 2, "a second gesture replaces the first")
	harness.step(10)
	runner.assert_true(not harness.talk().is_gesturing() and harness.talk().mat.pose == 0, "it ends in the rest pose")

func _test_keys_drawn(runner: Node, harness: Harness) -> void:
	harness.wait()
	var board = harness.board()
	var screen = harness.screen()
	for key in RrfMissingNotesRules.KEY_COUNT:
		var point = Vector2i(harness.key_point(key))
		runner.assert_true(board.key_at(point) == key and screen.cursor_at(point) == 3, "key " + str(key))
	var rect = screen.hotspots.spot_rect("keys")
	var shared = 0
	var is_left_first = true
	var blank = Vector2i(-1, -1)
	for yy in range(rect.position.y, rect.end.y):
		for xx in range(rect.position.x, rect.end.x):
			var point = Vector2i(xx, yy)
			var drawn = range(RrfMissingNotesRules.KEY_COUNT).filter(func(key): return board.is_key_drawn(key, point))
			if drawn.is_empty():
				blank = point
			elif drawn.size() > 1:
				shared += 1
				is_left_first = is_left_first and board.key_at(point) == drawn[0]
	runner.assert_true(shared > 0 and is_left_first, "the left key wins a shared pixel")
	harness.click(Vector2(blank))
	runner.assert_true(screen.cursor_at(blank) == 2 and harness.state() == State.WAITING, "outside a key nothing happens")

func _test_complete(runner: Node, harness: Harness) -> void:
	harness.wait()
	var tune = harness.rules().tune()
	while harness.rules().current() < harness.rules().notes().size() - 1:
		harness.press_right()
	harness.press_right()
	var effect_count = harness.effects().size()
	runner.assert_true(harness.state() == State.SOLVED and harness.board().arrow_place == NO_PLACE and harness.table().praise.has(harness.talk().requested.back()), "praise without the arrow")
	harness.click(harness.key_point(0))
	harness.click_spot("pierre")
	runner.assert_true(harness.state() == State.SOLVED and harness.effects().size() == effect_count, "no input during the praise")
	harness.speak_until(func(): return harness.state() == State.PLAYING)
	runner.assert_true(harness.rules().phrase() == 1 and harness.rules().tune() == tune, "next phrase of the tune")
	runner.assert_true(harness.table().phrase_openings.has(harness.talk().requested.back()) and harness.wait(), "then playing")

func _test_tune(runner: Node, harness: Harness) -> void:
	var tune = harness.rules().tune()
	for phrase in 3:
		harness.complete_phrase()
		harness.speak_until(func(): return harness.state() == State.PLAYING)
	runner.assert_true(harness.module.session.rounds(SCREEN_NAME) == 0 and harness.rules().phrase() == 3, "three phrases count nothing")
	harness.complete_phrase()
	runner.assert_true(harness.module.session.rounds(SCREEN_NAME) == 1, "the fourth counts the round")
	harness.speak_until(func(): return harness.state() == State.PLAYING)
	runner.assert_true(harness.module.session.rounds(SCREEN_NAME) == 1 and harness.rules().phrase() == 0 and harness.rules().tune() != tune, "a new tune follows once")

func _test_pierre(runner: Node, harness: Harness) -> void:
	harness.wait()
	harness.press_right()
	harness.press_right()
	harness.click_spot("pierre")
	runner.assert_true(harness.state() == State.PLAYING and harness.board().arrow_place == NO_PLACE and harness.table().tune_openings.has(harness.talk().requested.back()), "Pierre plays again")
	harness.wait()
	runner.assert_true(harness.board().arrow_place == 2 and harness.rules().current() == 2, "the arrow is where it was")

func _test_levels(runner: Node, harness: Harness) -> void:
	harness.module.session.count_round(SCREEN_NAME)
	for phrase in 4:
		harness.complete_phrase()
		var rounds_then = harness.module.session.rounds(SCREEN_NAME)
		harness.speak_until(func(): return harness.state() == State.PLAYING)
		var half = harness.rules().shown().size() / 2
		var first_gaps = harness.rules().shown().slice(0, half).count(GAP)
		runner.assert_true(first_gaps == (1 if rounds_then >= 2 else 0), "gaps by level at phrase " + str(phrase))
	harness.complete_phrase()
	harness.speak_until(func(): return harness.state() == State.PLAYING)
	harness.arrive()
	runner.assert_true(harness.rules().phrase() == 0, "entering again starts at a first phrase")

func _test_cursors(runner: Node, harness: Harness) -> void:
	harness.wait()
	var screen = harness.screen()
	for region in RrfAssets.MISSING_NOTES_REGIONS:
		if region.spot != "keys":
			runner.assert_true(screen.cursor_at(Vector2i(harness.point_of(region.spot))) == region.cursor, "cursor on " + region.spot)
	runner.assert_true(screen.cursor_at(Vector2i(600, 20)) == 2, "cursor on the background")

func _test_exits(runner: Node, harness: Harness) -> void:
	var reaches = {
		"waiting": func(): harness.wait(),
		"opening": func(): pass,
		"playing": func(): harness.speak_until(func(): return harness.board().lit_place != NO_PLACE),
		"pressed": func():
			harness.wait()
			harness.press_key(harness.right_key()),
		"wrong line": func():
			harness.wait()
			harness.press_key(harness.wrong_key())
			harness.step(PRESSED_TICKS),
		"praise": func(): harness.complete_phrase(),
	}
	var ways = [func(): harness.click_spot("exit"), func(): harness.key(KEY_ESCAPE), func(): harness.module.handle_back()]
	var index = 0
	for reach_name in reaches:
		harness.arrive()
		reaches[reach_name].call()
		var talk = harness.talk()
		var voices = talk.requested.duplicate()
		ways[index % ways.size()].call()
		index += 1
		harness.step(CHANGE_TICKS)
		var is_silent = harness.playing_keys().all(func(sound_key): return not voices.has(sound_key))
		runner.assert_true(harness.module.current_screen == "studio" and is_silent and not talk.is_speaking(), "leaves from " + reach_name)

func _test_dead_keys(runner: Node, harness: Harness) -> void:
	harness.wait()
	var requested = harness.talk().requested.size()
	var effect_count = harness.effects().size()
	for keycode in [KEY_ENTER, KEY_BACKSPACE, KEY_LEFT, KEY_RIGHT, KEY_A]:
		harness.key(keycode)
	harness.step()
	runner.assert_true(harness.state() == State.WAITING and harness.rules().current() == 0 and harness.talk().requested.size() == requested and harness.effects().size() == effect_count, "keys do nothing")
