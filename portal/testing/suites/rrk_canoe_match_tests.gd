extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const Routes = preload("res://testing/suites/rrk_exit_route_canoe_match.gd")
const Category = RrkCanoeMatchRules.Category

const SAVE_DIRECTORY = "user://test_rrk_canoe_match/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const DEAL_LIMIT = 40

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrkCanoeMatchScreen:
		return module.flow.base_screen() as RrkCanoeMatchScreen

	func pool() -> TlcSoundPool:
		return host.sound_pool

	func press_spot(spot_name: String) -> void:
		click(Vector2(screen().hotspots.spot_rect(spot_name).get_center()))

	func finish(handle: int) -> void:
		pool().stop(handle)

	func play_until(condition: Callable) -> bool:
		for ii in Routes.FRAME_LIMIT:
			if condition.call():
				return true
			screen().advance_animation(Routes.FRAME_MILLISECONDS)
			if not condition.call():
				for talker in [screen().mattie, screen().reader]:
					if talker.handle != TlcSoundPool.NO_HANDLE:
						finish(talker.handle)
		return condition.call()

	func open(cell: int) -> void:
		press_spot(RrkCanoeMatchCards.spot(cell))
		play_until(func(): return not screen().mattie.active)

	func deal(category: int) -> bool:
		for ii in DEAL_LIMIT:
			screen().new_round()
			if screen().cards.card_round.category == category:
				finish(screen().effect_handle)
				screen().reader.stop()
				return true
		return false

	func clips_after(start: int) -> Array:
		return screen().played_clips.slice(start)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_layout(runner)
	_test_pictures(runner)
	_test_click(runner)
	_test_judgement(runner)
	_test_hint(runner)
	_test_last_match(runner)
	_test_characters(runner)
	_test_exits(runner)

func _open(runner: Node, practice_level: int = 0, prepare: Callable = Callable(), first_visit: bool = false) -> Harness:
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
		session.set_practice_level(1, practice_level)
	if not first_visit:
		session.mark_intro_played(1)
	if prepare.is_valid():
		prepare.call(session)
	harness.module.show_screen("skill_site", 1)
	harness.step(CHANGE_TICKS)
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _closed(screen: RrkCanoeMatchScreen, cell: int) -> bool:
	var first: Dictionary = screen.cards.tarps[cell].sequences["Up" + str(cell + 1)].placements[0]
	return screen.cards.tarps[cell].current_cel == int(first.frame) and screen.cards.tarps[cell].placed_position() == Vector2i(int(first.x), int(first.y))

func _shown(screen: RrkCanoeMatchScreen, cells: Array) -> bool:
	return cells.all(func(cell): return screen.cards.pictures[cell].all(func(picture): return picture.visible))

func _test_layout(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	runner.assert_true(screen != null and screen.stage.background_key == RrkAssets.CANOE_MATCH_BACKGROUND, "B1 the path 1 skill site is Canoe Match on its backdrop")
	runner.assert_true(screen.cards.tarps.size() == 10 and range(10).all(func(cell): return _closed(screen, cell)), "B1 ten tarps are closed")
	runner.assert_true(screen.mattie.player.placed_position() == Vector2i(124, 280) and screen.reader.player.placed_position() == Vector2i(83, 169), "B1 Mattie and Reader rest at their places")
	var list_shown = screen.players.any(func(player): return player.name.begins_with("Path1D_10") and player.placed_position() == RrkAssets.CANOE_MATCH_LIST_POSITION)
	runner.assert_true(list_shown and not screen.supplies.visible and not screen.poem.visible, "B1 the list shows, with no supply or poem yet")
	runner.assert_true(harness.host.music_player.current_key() == RrkAssets.CANOE_MATCH_MUSIC and harness.host.music_player.is_looping(), "B1 music loops when on")
	_close(harness)
	harness = _open(runner, 0, func(session):
		session.set_counter(1, RrkProgress.BONUS_TRIGGER_COUNT)
		session.award_bonus(1)
		session.set_counter(1, 4)
		session.set_music_enabled(false))
	screen = harness.screen()
	var item: Dictionary = screen.supplies.sequences["Item4"].placements[0]
	runner.assert_true(screen.supplies.visible and screen.supplies.current_cel == int(item.frame) and screen.poem.visible, "B1 the supply picture and owned poem show")
	runner.assert_true(harness.host.music_player.current_key() != RrkAssets.CANOE_MATCH_MUSIC, "B1 no music when off")
	_close(harness)
	harness = _open(runner, 1, func(session): session.set_counter(1, 4))
	runner.assert_true(not harness.screen().supplies.visible and not harness.screen().poem.visible, "B1 practice shows no supplies")
	_close(harness)

func _test_pictures(runner: Node) -> void:
	var harness = _open(runner, 1)
	var table: Dictionary = harness.module.words().table(RrkAssets.TABLE_CANOE_MATCH)
	for level in [1, 4]:
		harness.module.session.set_practice_level(1, level)
		for category in Category.values():
			var dealt = harness.deal(category)
			var screen = harness.screen()
			var placed = dealt
			for cell in 10:
				var plan = RrkCanoeMatchCards.picture_plan(table, screen.cards.card_round, cell)
				placed = placed and not plan.is_empty() and screen.cards.pictures[cell].size() == plan.size()
				for ii in mini(plan.size(), screen.cards.pictures[cell].size()):
					var picture: RrkAnimationPlayer = screen.cards.pictures[cell][ii]
					var area = screen.cards.tarps[cell].cel_origin
					placed = placed and picture.current_cel == plan[ii].frame and picture.cel_origin == plan[ii].position
					placed = placed and absi(picture.cel_origin.y - area.y) < 80 and picture.z_index < screen.cards.tarps[cell].z_index
			runner.assert_true(placed, "B2 category " + str(category) + " level " + str(level) + " pictures sit at their table positions under the tarps")
	_close(harness)

func _test_click(runner: Node) -> void:
	var harness = _open(runner, 2)
	for category in [Category.SHAPES, Category.OBJECTS, Category.NUMBERS]:
		harness.deal(category)
		var screen = harness.screen()
		var cell = Routes.matching_pairs(screen.cards.card_round)[0][0]
		var names = RrkCanoeMatchCards.name_sounds(screen.cards.card_round, cell)
		var start = screen.played_clips.size()
		harness.press_spot(RrkCanoeMatchCards.spot(cell))
		var opening = screen.cards.tarps[cell].sequence_name == "Up" + str(cell + 1)
		var locked = screen.locked and screen.hotspots.input_locked
		harness.play_until(func(): return not screen.mattie.active)
		var expected = 1 if category == Category.NUMBERS else 2
		runner.assert_true(opening and names.size() == expected and harness.clips_after(start) == [RrkAssets.CANOE_MATCH_TARP_SOUND] + names, "B3 category " + str(category) + " opens with the tarp sound and " + str(expected) + " names")
		runner.assert_true(locked and not screen.locked and not screen.hotspots.is_enabled(RrkCanoeMatchCards.spot(cell)), "B3 input waits for the name and the open tarp ignores clicks")
	_close(harness)

func _test_judgement(runner: Node) -> void:
	var harness = _open(runner, 1)
	harness.deal(Category.NUMBERS)
	var screen = harness.screen()
	var pairs = Routes.matching_pairs(screen.cards.card_round)
	var missed = [pairs[0][0], pairs[1][0]]
	harness.open(missed[0])
	harness.open(missed[1])
	var reclosed = missed.all(func(cell): return screen.cards.tarps[cell].sequence_name == "Down" + str(cell + 1) and screen.hotspots.is_enabled(RrkCanoeMatchCards.spot(cell)))
	runner.assert_true(reclosed and not screen.locked, "B4 a mismatch closes both tarps and reopens them to clicks")
	harness.open(pairs[0][0])
	harness.open(pairs[0][1])
	var correct = screen.correct_handle
	runner.assert_true(screen.played_clips[-1] in RrkAssets.CANOE_MATCH_CORRECT_SOUNDS and _shown(screen, pairs[0]), "B4 a match plays a correct sound")
	harness.finish(correct)
	runner.assert_true(not _shown(screen, pairs[0]) and screen.correct_handle == TlcSoundPool.NO_HANDLE, "B4 the pictures hide when the sound ends")
	harness.open(pairs[1][0])
	harness.open(pairs[1][1])
	correct = screen.correct_handle
	harness.press_spot(RrkCanoeMatchCards.spot(pairs[2][0]))
	runner.assert_true(not _shown(screen, pairs[1]) and not harness.pool().is_active(correct), "B4 the next tarp click stops the sound and hides the pictures")
	_close(harness)

func _test_hint(runner: Node) -> void:
	var harness = _open(runner, 3)
	for case in [[Category.SHAPES, RrkAssets.CANOE_MATCH_SHAPE_HINT_SOUND], [Category.OBJECTS, RrkAssets.CANOE_MATCH_OBJECT_HINT_SOUND]]:
		harness.deal(case[0])
		var screen = harness.screen()
		var cards: Array = screen.cards.card_round.cards
		var swapped: Array = []
		for first_cell in 10:
			for second_cell in 10:
				if swapped.is_empty() and first_cell != second_cell and cards[second_cell].mirrors(cards[first_cell]) and not cards[second_cell].matches(cards[first_cell]):
					swapped = [first_cell, second_cell]
		var start = screen.played_clips.size()
		for attempt in 3:
			harness.open(swapped[0])
			harness.open(swapped[1])
			harness.play_until(func(): return not screen.reader.active)
		runner.assert_true(harness.clips_after(start).count(case[1]) == 2, "B5 category " + str(case[0]) + " hints a swapped pair twice a round")
	_close(harness)

func _test_last_match(runner: Node) -> void:
	var harness = _open(runner, 1)
	harness.deal(Category.LETTERS)
	var screen = harness.screen()
	var previous = screen.cards.card_round
	for pair in Routes.matching_pairs(previous):
		harness.open(pair[0])
		harness.open(pair[1])
	var excited = screen.played_clips[-1] in RrkAssets.CANOE_MATCH_EXCITED_SOUNDS
	runner.assert_true(excited and screen.locked and screen.reader.player.sequence_name in ["StartExcited", "TalkExcited"], "B6 the fifth match locks input for an excited line")
	harness.play_until(func(): return screen.cards.card_round != previous)
	var start = screen.played_clips.size()
	runner.assert_true(screen.played_clips[-1] == RrkAssets.CANOE_MATCH_EFFECT_SOUND and not screen.locked and range(10).all(func(cell): return _closed(screen, cell)), "B6 practice deals a new closed board with the effect")
	harness.finish(screen.effect_handle)
	harness.play_until(func(): return not screen.reader.active)
	var lines = harness.clips_after(start)
	runner.assert_true(lines.size() == 1 and lines[0] in RrkAssets.CANOE_MATCH_ROUND_SOUNDS, "B6 the round line follows the effect")
	_close(harness)

func _test_characters(runner: Node) -> void:
	var harness = _open(runner, 1)
	harness.deal(Category.NUMBERS)
	var screen = harness.screen()
	for case in [["mattie", RrkAssets.CANOE_MATCH_MATTIE_CLICK_SOUNDS], ["reader", [RrkAssets.CANOE_MATCH_READER_CLICK_SOUND]], ["giggle", RrkAssets.CAMP_COMMON_GIGGLE_SOUNDS]]:
		var start = screen.played_clips.size()
		harness.press_spot(case[0])
		harness.play_until(func(): return screen.played_clips.size() > start)
		harness.press_spot(case[0])
		var lines = harness.clips_after(start)
		runner.assert_true(lines.size() == 1 and lines[0] in case[1] and not screen.locked, "B7 " + case[0] + " speaks once while busy")
		harness.play_until(func(): return not screen.mattie.active and not screen.reader.active)
	for draw in 4:
		var start = screen.played_clips.size()
		screen.idle(draw)
		var spoken = harness.clips_after(start)
		var wagging = screen.mattie.player.sequence_name == "TailWag"
		var expected = [] if draw == 1 or draw == 2 else [RrkAssets.CANOE_MATCH_MATTIE_CLICK_SOUNDS[0 if draw == 0 else 1]]
		runner.assert_true(spoken == expected and wagging == (draw != 2), "B7 idle draw " + str(draw))
		harness.play_until(func(): return not screen.mattie.active and screen.mattie.player.sequence_name == "Rest")
	screen.board_done = true
	var count = screen.played_clips.size()
	screen.idle(0)
	screen.idle(3)
	runner.assert_true(screen.played_clips.size() == count, "B7 the spoken idles stop after the fifth match")
	_close(harness)

func _test_exits(runner: Node) -> void:
	for way in ["back", "Escape"]:
		for practice_level in [0, 1]:
			var harness = _open(runner, practice_level)
			var screen = harness.screen()
			harness.press_spot(RrkCanoeMatchCards.spot(0))
			harness.press_spot("back")
			harness.press(KEY_ESCAPE)
			harness.module.handle_back()
			harness.step(CHANGE_TICKS)
			var stayed = harness.screen() == screen
			harness.play_until(func(): return not screen.locked)
			if way == "back":
				harness.press_spot("back")
			else:
				harness.press(KEY_ESCAPE)
			harness.step(CHANGE_TICKS)
			var expected = "practice" if practice_level > 0 else "entrance"
			runner.assert_true(stayed and harness.module.current_route.name == expected and not harness.host.music_player.current_key() == RrkAssets.CANOE_MATCH_MUSIC, "B8 " + way + " waits for the lock and goes to the " + expected)
			_close(harness)
