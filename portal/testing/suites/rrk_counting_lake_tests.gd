extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const Routes = preload("res://testing/suites/rrk_exit_route_counting_lake.gd")
const Judge = RrkCountingLakeRules.Judge

const SAVE_DIRECTORY = "user://test_rrk_counting_lake/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const FRAME_MILLISECONDS = 125
const FRAME_LIMIT = 900
const LEVEL_LIMIT = 4

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrkCountingLakeScreen:
		return module.flow.base_screen() as RrkCountingLakeScreen

	func pool() -> TlcSoundPool:
		return host.sound_pool

	func press_spot(spot_name: String) -> void:
		click(Vector2(screen().hotspots.spot_rect(spot_name).get_center()))

	func finish_lines() -> void:
		for speaker in [screen().talker.mattie, screen().talker.boat]:
			if speaker.handle != TlcSoundPool.NO_HANDLE:
				pool().stop(speaker.handle)

	func play_until(condition: Callable) -> bool:
		for ii in FRAME_LIMIT:
			if condition.call():
				return true
			screen().advance_animation(FRAME_MILLISECONDS)
			if not condition.call():
				finish_lines()
		return condition.call()

	func settle() -> bool:
		return play_until(func(): return not screen().locked)

	func clips() -> Array:
		return screen().played_clips

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_layout(runner)
	_test_deal(runner)
	_test_moves(runner)
	_test_submit(runner)
	_test_right_answer(runner)
	_test_wrong_count(runner)
	_test_input_lock(runner)
	_test_spots(runner)
	_test_idle(runner)
	_test_exits(runner)
	_test_exit_routes(runner)

func _open(runner: Node, practice_level: int = 0, prepare: Callable = Callable()) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrk", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.finishes_sounds = false
	harness.module = RrkModule.new()
	harness.start_module()
	var session = harness.module.session
	session.create_profile(PLAYER_NAME)
	session.set_active_profile(PLAYER_NAME)
	if practice_level > 0:
		session.practice = true
		session.set_practice_level(5, practice_level)
	if prepare.is_valid():
		prepare.call(session)
	harness.module.show_screen("skill_site", 5)
	harness.step(CHANGE_TICKS)
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _ready(harness: Harness) -> bool:
	return harness.settle()

func _bubbles_done(harness: Harness) -> bool:
	var screen = harness.screen()
	return harness.play_until(func(): return screen.board.entries.all(func(entry): return entry.sprite.visible))

func _moved(harness: Harness, indices: Array) -> void:
	for index in indices:
		harness.screen().on_hotspot(RrkCountingLakeBoard.spot(index))

func _right_indices(screen: RrkCountingLakeScreen) -> Array:
	var round_data = screen.card_round
	var indices: Array = []
	for index in round_data.pieces.size():
		var piece = round_data.pieces[index]
		match round_data.level:
			1:
				if piece.kind == round_data.kind and indices.size() < round_data.target:
					indices.append(index)
			4:
				if index < 2:
					indices.append(index)
			_:
				if piece.size == round_data.size and piece.kind == round_data.kind:
					indices.append(index)
	return indices

func _wrong_index(screen: RrkCountingLakeScreen) -> int:
	var round_data = screen.card_round
	for index in round_data.pieces.size():
		if round_data.pieces[index].size != round_data.size:
			return index
	return 0

func _wrong_kind_index(screen: RrkCountingLakeScreen) -> int:
	for index in screen.card_round.pieces.size():
		if screen.card_round.pieces[index].kind != screen.card_round.kind:
			return index
	return 0

func _too_many(screen: RrkCountingLakeScreen) -> Array:
	var indices: Array = []
	for index in screen.card_round.pieces.size():
		if screen.card_round.pieces[index].kind == screen.card_round.kind and indices.size() <= screen.card_round.target:
			indices.append(index)
	return indices

func _test_layout(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	runner.assert_true(screen != null and screen.stage.background_key == RrkAssets.COUNTING_LAKE_BACKGROUND and screen.stage.palette_key == RrkAssets.COUNTING_LAKE_BACKGROUND, "C1 the path 5 skill site is Counting Lake on its backdrop and palette")
	runner.assert_true(screen.list_player.current_cel == 0 and screen.list_player.placed_position() == Vector2i(2, 70), "C1 the list shows cel 0 at its sequence place at level 1")
	runner.assert_true(screen.items.all(func(item): return not item.visible) and screen.special_item == null, "C1 no gopher items before any supply")
	runner.assert_true(harness.host.music_player.current_key() == RrkAssets.counting_lake_sound("BACKGROUND") and harness.host.music_player.is_looping(), "C1 music loops when on")
	_ready(harness)
	runner.assert_true(screen.boat_player.placed_position() == Vector2i(460, 140) and screen.mattie_player.placed_position() == Vector2i(-27, 290), "C1 Mattie and the boat rest at their places")
	_close(harness)
	harness = _open(runner, 0, func(session):
		session.set_counter(5, 4)
		session.set_music_enabled(false))
	screen = harness.screen()
	runner.assert_true(screen.level == 2 and screen.lake_stage == 2 and screen.list_player.current_cel == 1, "C1 counter 4 is level 2 stage 2 with list cel 1")
	runner.assert_true(screen.items[0].visible and not screen.items[1].visible and screen.items[0].current_cel == 1, "C1 one gopher item shows at cel level - 1")
	runner.assert_true(harness.host.music_player.current_key() != RrkAssets.counting_lake_sound("BACKGROUND"), "C1 no music when off")
	_close(harness)
	harness = _open(runner, 1, func(session): session.set_counter(5, 4))
	runner.assert_true(harness.screen().items.all(func(item): return not item.visible) and harness.screen().lake_stage == 0, "C1 practice shows no supplies and starts at stage 0")
	_close(harness)

func _test_deal(runner: Node) -> void:
	for level in range(1, LEVEL_LIMIT + 1):
		var harness = _open(runner, level)
		var screen = harness.screen()
		var started = harness.clips().has(RrkAssets.counting_lake_sound("TRASHBUBBLEUP"))
		var hidden_first = screen.board.entries.all(func(entry): return not entry.sprite.visible)
		var shown = _bubbles_done(harness)
		var placed = shown and screen.board.entries.size() == screen.card_round.pieces.size()
		for entry in screen.board.entries:
			var piece: RrkCountingLakePiece = entry.piece
			var expected_cel = piece.cel if piece.cel < entry.sprite.cel_regions.size() else 0
			placed = placed and entry.sprite.current_cel == expected_cel and entry.sprite.cel_origin == screen.board.layout.water[piece.water_slot]
			placed = placed and entry.ring.visible and entry.ring.cel_origin == screen.board.layout.water[piece.water_slot] + RrkCountingLakeBoard.ring_offset(screen.card_round, piece)
			placed = placed and entry.ring.current_cel == RrkCountingLakeBoard.ring_cel(screen.card_round, piece)
		runner.assert_true(started and hidden_first and placed, "C2 level " + str(level) + " deal bubbles up, then every piece and ring sits at its water slot")
		_close(harness)

func _test_moves(runner: Node) -> void:
	var harness = _open(runner, 2)
	var screen = harness.screen()
	_bubbles_done(harness)
	_ready(harness)
	var before = harness.clips().size()
	_moved(harness, [0])
	var piece: RrkCountingLakePiece = screen.card_round.pieces[0]
	var entry: Dictionary = screen.board.entries[0]
	var layout = screen.board.layout
	var on_boat = piece.boat_slot == 0 and entry.sprite.cel_origin == layout.boat[0]
	var trash = harness.clips().slice(before).any(func(key): return key.begins_with("path5d:") and RrkAssets.COUNTING_LAKE_SOUND_NAMES[int(key.split(":")[1]) - RrkAssets.COUNTING_LAKE_SOUND_FIRST].begins_with("TRASHCLICK"))
	runner.assert_true(on_boat and trash, "C3 a water piece moves to boat slot 1 with a TRASHCLICK line")
	_moved(harness, [0])
	runner.assert_true(piece.boat_slot == -1 and entry.sprite.cel_origin == layout.water[piece.water_slot], "C3 a boat piece returns to its own water slot")
	_moved(harness, [0, 1, 2, 3])
	var filled = screen.rules.boat_pieces(screen.card_round).size() == layout.boat.size()
	var full_line = harness.clips().has(RrkAssets.counting_lake_sound("FULLDUMP"))
	runner.assert_true(filled and full_line and screen.card_round.pieces[3].boat_slot == -1, "C3 a full boat requests FULLDUMP and the piece stays in the water")
	_close(harness)

func _test_submit(runner: Node) -> void:
	var harness = _open(runner, 1)
	var screen = harness.screen()
	_ready(harness)
	var start = harness.clips().size()
	harness.press_spot("submit")
	var empty_first = harness.clips().slice(start)[0] == RrkAssets.counting_lake_sound("RRCLICK")
	harness.settle()
	var prompt = RrkCountingLakeRules.prompt_lines(screen.card_round)
	var repeated = harness.clips().slice(start).has(RrkAssets.counting_lake_sound(prompt[0]))
	runner.assert_true(empty_first and repeated, "C4 an empty submit says RRCLICK and repeats the prompt")
	_moved(harness, [_wrong_kind_index(screen)])
	start = harness.clips().size()
	harness.press_spot("boat")
	var judged = screen.rules.judge(screen.card_round)
	var lines = RrkCountingLakeRules.feedback_lines(screen.card_round, judged, 0)
	harness.settle()
	runner.assert_true(judged in [Judge.WRONG_KIND, Judge.NOT_CLOSE] and harness.clips().slice(start)[0] == RrkAssets.counting_lake_sound(lines[0]), "C4 the boat sprite submits and a wrong kind gets its feedback line first")
	_close(harness)

func _test_right_answer(runner: Node) -> void:
	for level in [1, 2, 3, 4]:
		var harness = _open(runner, level)
		var screen = harness.screen()
		_bubbles_done(harness)
		_ready(harness)
		var first_round = screen.card_round
		_moved(harness, _right_indices(screen))
		var right = screen.rules.judge(screen.card_round) == Judge.RIGHT
		var start = harness.clips().size()
		harness.press_spot("submit")
		var correct = harness.clips().slice(start).any(func(key): return key == RrkAssets.counting_lake_sound("MATCORRECT1") or key == RrkAssets.counting_lake_sound("MATCORRECT2"))
		var trash_played = harness.play_until(func(): return screen.boat_player.sequence_name == "GetTrash")
		var splash_shown = screen.splash.visible
		var vanished = harness.play_until(func(): return screen.board.visible_in_boat() == 0)
		var done = harness.settle()
		var numbers = harness.clips().slice(start).filter(_is_number_line)
		var counted = numbers.is_empty() == (level == 2 or level == 3)
		runner.assert_true(right and correct and trash_played and splash_shown and vanished and done and counted, "C5 level " + str(level) + " right answer says correct, counts, runs GetTrash with the splash")
		runner.assert_true(screen.card_round != first_round and screen.rounds_in_stage == 1 and screen.board.entries.size() == screen.card_round.pieces.size(), "C5 level " + str(level) + " the next board is dealt after one right round")
		_close(harness)
	var harness = _open(runner, 1)
	var screen = harness.screen()
	for round_index in 2:
		_bubbles_done(harness)
		_ready(harness)
		_moved(harness, _right_indices(screen))
		harness.press_spot("submit")
		harness.settle()
	runner.assert_true(screen.lake_stage == 1 and screen.rounds_in_stage == 0 and screen.gopher != null and not screen.gopher.visible, "C5 two right rounds end the stage with the gopher NoReward and stage 1")
	runner.assert_true(harness.module.session.counter(5) == 0, "C5 nothing is saved")
	_close(harness)

func _is_number_line(key: String) -> bool:
	if not key.begins_with("path5d:"):
		return false
	var name = RrkAssets.COUNTING_LAKE_SOUND_NAMES[int(key.split(":")[1]) - RrkAssets.COUNTING_LAKE_SOUND_FIRST]
	return name.begins_with("RR") and name.trim_prefix("RR").trim_suffix("A").trim_suffix("B").is_valid_int()

func _test_wrong_count(runner: Node) -> void:
	var harness = _open(runner, 2)
	var screen = harness.screen()
	_bubbles_done(harness)
	_ready(harness)
	for attempt in 3:
		_moved(harness, [_wrong_index(screen)])
		harness.press_spot("submit")
		harness.settle()
		if attempt < 2:
			runner.assert_true(screen.rules.boat_pieces(screen.card_round).size() == 1 and screen.wrong_count == attempt + 1, "C6 wrong answer " + str(attempt + 1) + " keeps the boat and counts")
			_moved(harness, [_wrong_index(screen)])
	runner.assert_true(screen.rules.boat_pieces(screen.card_round).is_empty() and screen.wrong_count == 0 and not screen.instruct and harness.clips().count(RrkAssets.counting_lake_sound("MATINSPICKUPGROUP")) == 2, "C6 the third wrong answer returns the pieces and plays the instruction again")
	_close(harness)
	harness = _open(runner, 1)
	screen = harness.screen()
	_bubbles_done(harness)
	_ready(harness)
	var too_many: Array = []
	for index in screen.card_round.pieces.size():
		if screen.card_round.pieces[index].kind == screen.card_round.kind and too_many.size() <= screen.card_round.target:
			too_many.append(index)
	_moved(harness, too_many)
	for attempt in 3:
		harness.press_spot("submit")
		harness.settle()
	runner.assert_true(not screen.instruct and harness.clips().count(RrkAssets.counting_lake_sound("MATINSPICKUP")) == 2 and screen.wrong_count == 0 and screen.rules.boat_pieces(screen.card_round).size() == too_many.size(), "C6 level 1 resets the count on the third wrong answer and keeps the boat")
	_close(harness)

func _test_input_lock(runner: Node) -> void:
	var harness = _open(runner, 2)
	var screen = harness.screen()
	runner.assert_true(screen.locked and screen.talker.active, "C7 the entry sequence and prompt lock input")
	_moved(harness, [0])
	harness.press_spot("submit")
	harness.press_spot("mattie")
	var clips_before = harness.clips().size()
	runner.assert_true(screen.card_round.pieces[0].boat_slot == -1 and harness.clips().size() == clips_before, "C7 clicks are ignored while a line or sequence runs")
	harness.press(KEY_ESCAPE)
	harness.module.handle_back()
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.screen() == screen, "C7 Escape and back wait for the lock")
	_close(harness)

func _test_spots(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	_ready(harness)
	var start = harness.clips().size()
	harness.press_spot("mattie")
	var prompt = RrkCountingLakeRules.prompt_lines(screen.card_round)
	runner.assert_true(screen.locked and harness.clips().slice(start)[0] == RrkAssets.counting_lake_sound(prompt[0]), "C8 a Mattie click repeats the prompt")
	harness.settle()
	var expectations = {
		"giggle": RrkAssets.CAMP_COMMON_GIGGLE_SOUNDS,
		"thunder": [RrkAssets.counting_lake_sound("FXTHUNDER")],
		"reveille": [RrkAssets.counting_lake_sound("FXREVILLE")],
		"buoy_0": [RrkAssets.counting_lake_sound("FXHORN")],
		"buoy_1": [RrkAssets.counting_lake_sound("FXHORN")],
	}
	for spot_name in expectations:
		start = harness.clips().size()
		harness.press_spot(spot_name)
		runner.assert_true(harness.clips().size() == start + 1 and expectations[spot_name].has(harness.clips()[start]), "C8 the " + spot_name + " spot requests its sound")
	start = harness.clips().size()
	harness.press_spot("animal")
	var animal = harness.clips()[start] if harness.clips().size() > start else ""
	var animal_names = range(1, RrkAssets.COUNTING_LAKE_ANIMAL_SOUND_COUNT + 1).map(func(number): return RrkAssets.counting_lake_sound("FXANIMAL" + str(number)))
	runner.assert_true(animal_names.has(animal), "C8 the animal spot requests one of the twelve animal sounds")
	_close(harness)

func _test_idle(runner: Node) -> void:
	var harness = _open(runner, 1)
	var screen = harness.screen()
	_bubbles_done(harness)
	_ready(harness)
	screen.idle(0)
	runner.assert_true(screen.boat_player.sequence_name == "Blink" and not screen.locked, "C9 idle plays the boat Blink")
	screen.idle(1)
	runner.assert_true(screen.boat_player.sequence_name == "LookAround", "C9 idle plays the boat LookAround")
	screen.idle_elapsed = RrkAssets.COUNTING_LAKE_IDLE_MILLISECONDS - TlcSequence.MILLISECONDS_PER_TICK
	screen.boat_player.play_sequence("Rest")
	harness.step(1)
	runner.assert_true(screen.boat_player.sequence_name in ["Blink", "LookAround"] and screen.idle_elapsed == 0, "C9 ten seconds without input play an idle sequence")
	_moved(harness, _too_many(screen))
	runner.assert_true(screen.rules.judge(screen.card_round) == Judge.TOO_MANY, "C9 the boat holds too many")
	var start = harness.clips().size()
	screen.idle(0)
	var prompt = RrkCountingLakeRules.prompt_lines(screen.card_round)
	runner.assert_true(screen.locked and harness.clips().size() > start and harness.clips()[start] == RrkAssets.counting_lake_sound("MATPUTBACKTRASH"), "C9 idle with a wrong boat says the put back line")
	harness.settle()
	runner.assert_true(harness.clips().has(RrkAssets.counting_lake_sound(prompt[0])) and screen.mattie_player.sequence_name in ["Wink", "Rest"], "C9 then the prompt and a Mattie Wink")
	_close(harness)

func _test_exits(runner: Node) -> void:
	for way in ["back", "Escape", "leave"]:
		for practice_level in [0, 1]:
			var harness = _open(runner, practice_level)
			var screen = harness.screen()
			harness.press(KEY_ESCAPE)
			harness.module.handle_back()
			harness.step(CHANGE_TICKS)
			var stayed = harness.screen() == screen
			_ready(harness)
			var played_clips = screen.played_clips
			var start = played_clips.size()
			match way:
				"back":
					harness.module.handle_back()
				"Escape":
					harness.press(KEY_ESCAPE)
				_:
					harness.press_spot("leave")
					harness.settle()
					harness.play_until(func(): return harness.module.current_route.name != "skill_site")
			harness.step(CHANGE_TICKS)
			var expected = "practice" if practice_level > 0 else "entrance"
			var goodbye = played_clips.slice(start).size() >= 3 if way == "leave" else true
			var lines_ok = true
			if way == "leave":
				var played = played_clips.slice(start)
				lines_ok = played.slice(0, 3) == ["MATBYE", "RRBYE", "MATSEEYA"].map(func(line): return RrkAssets.counting_lake_sound(line))
			runner.assert_true(stayed and goodbye and lines_ok and harness.module.current_route.name == expected, "C10 " + way + " leaves to the " + expected + (" after the three goodbye lines" if way == "leave" else " at once"))
			_close(harness)

func _test_exit_routes(runner: Node) -> void:
	for route in Routes.ROUTES:
		var harness = _open(runner)
		var routes = preload("res://testing/suites/rrk_exit_routes.gd").new()
		var portal_host = Node.new()
		portal_host.set_script(preload("res://testing/suites/rrk_exit_route_host.gd"))
		portal_host.module = harness.module
		portal_host.game_host = harness.host
		runner.assert_true(routes.leave(portal_host, route), "exit route " + route + " leaves the game")
		portal_host.free()
		_close(harness)
