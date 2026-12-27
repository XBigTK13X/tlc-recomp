extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrs_skillway/"
const LinkSupport = preload("res://testing/suites/rrs_skillway_link_support.gd")
const PACK_PATH = "res://retail/rrs.tlczip"
const PLAYER = "Skillway Tester"
const SEED = 2700
const STEP_MILLISECONDS = 84
const STEP_LIMIT = 300
const PLACE_COUNT = 30
const RANDOM_STEPS = 50
const SECOND_PLACE = 1
const BOX_PICTURE = 5210
const BOX_CORNER = Vector2i(130, 300)
const PICTURE_ROW = 4
const EMPTY_SPOT = Vector2i(2, 2)

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrsModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrsSkillwayScreen:
		return module.flow.base_screen() as RrsSkillwayScreen

	func run_steps(count: int) -> void:
		for ii in count:
			host.clock.advanced.emit(STEP_MILLISECONDS)

	func run_until(condition: Callable) -> bool:
		for ii in STEP_LIMIT:
			if condition.call():
				return true
			run_steps(1)
		return condition.call()

	func played(sound_key: String) -> bool:
		return module.sound_handles.has(sound_key)

	func hold(keycode: Key) -> void:
		module.flow.handle_input(EngineTestSupport.key_press(keycode))

	func let_go(keycode: Key) -> void:
		var event = EngineTestSupport.key_press(keycode)
		event.pressed = false
		module.flow.handle_input(event)

	func enter_place(place: int) -> void:
		var session = module.session
		for player_name in session.profile_names():
			session.delete_profile(player_name)
		session.add_player(PLAYER)
		session.world_opened()
		session.record().skillway = place
		session.random.seed = SEED + place
		module.replace_screen("skillway")
		step(2)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrs", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrsAssets.NATIVE_SIZE)
	harness.module = RrsModule.new()
	harness.start_module()
	_test_places(runner, harness)
	_test_layers_and_palette(runner, harness)
	_test_tiles(runner, harness)
	_test_reaching(runner, harness)
	_test_row_sounds(runner, harness)
	_test_keys(runner, harness)
	_test_end_of_room(runner, harness)
	_test_links(runner, harness)
	_test_scripted_keys(runner, harness)
	_test_actors_follow(runner, harness)
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_places(runner: Node, harness: Harness) -> void:
	var table: Dictionary = harness.module.words().table(RrsAssets.TABLE_SKILLWAY)
	for place in PLACE_COUNT:
		harness.enter_place(place)
		var screen = harness.screen()
		runner.assert_true(screen != null, "place %d opens the room" % place)
		if screen == null:
			return
		var row: Dictionary = table.places[place]
		var shift = int(RrsAssets.SKILLWAY_START_SHIFTS.get(int(row.room), 0))
		var corner = Vector2i(RrsAssets.SKILLWAY_START_X + shift, 300 - 58 * int(row.levels_up))
		runner.assert_eq(screen.board.composition.key, str(row.start_composition), "place %d start picture" % place)
		runner.assert_eq(screen.walker.sam.position, corner, "place %d corner" % place)
		runner.assert_eq(screen.walker.sam.facing_left, bool(row.faces_left), "place %d side" % place)
		runner.assert_eq(screen.score_plate.value, 0, "place %d plate" % place)

func _test_layers_and_palette(runner: Node, harness: Harness) -> void:
	var front_rows = 0
	for place in PLACE_COUNT:
		var misplaced: Array[String] = []
		harness.enter_place(place)
		var screen = harness.screen()
		var start_palette: String = screen.stage.palette_key
		for composition_key in screen.board.picture_keys():
			screen.movement.build_picture(int(str(composition_key).get_slice(":", 1)))
			var composition = screen.board.composition
			for row_index in composition.rows.size():
				var actor = composition.row_actor(row_index)
				if actor == null:
					continue
				if int(composition.rows[row_index].number) >= RrsAssets.SKILLWAY_FRONT_NUMBER:
					front_rows += 1
					if actor.layer <= RrsSam.HEAD_LAYER:
						misplaced.append("%s row %d" % [composition_key, row_index])
				elif actor.layer >= RrsSam.LAYER:
					misplaced.append("%s row %d" % [composition_key, row_index])
			for tile in screen.board.tiles:
				if tile.actor.layer >= RrsSam.LAYER:
					misplaced.append("%s tiles" % composition_key)
		runner.assert_eq(misplaced, [] as Array[String], "place %d keeps Sam between the front and back rows" % place)
		runner.assert_eq(screen.stage.palette_key, start_palette, "place %d keeps the start palette" % place)
	runner.assert_true(front_rows > 0, "some rows stand in front")

func _test_tiles(runner: Node, harness: Harness) -> void:
	for place in PLACE_COUNT:
		harness.enter_place(place)
		var screen = harness.screen()
		var seen: Dictionary = {}
		var misplaced: Array[String] = []
		for composition_key in screen.board.picture_keys():
			screen.movement.build_picture(int(str(composition_key).get_slice(":", 1)))
			for tile in screen.board.tiles:
				seen[tile.slot] = composition_key
				var rectangle: Rect2i = tile.rectangle
				var is_inside = rectangle.position.x >= 4 and rectangle.end.x <= 636
				if not is_inside or tile.actor.event_index != screen.round_state.slots[tile.slot] + 1 or tile.actor.drawn_cels.back().position != rectangle.position:
					misplaced.append("%s slot %d" % [composition_key, tile.slot])
		runner.assert_eq(misplaced, [] as Array[String], "place %d draws its tiles in place" % place)
		var dealt = screen.round_state.slots.filter(func(tile): return tile >= 0).size()
		runner.assert_eq(seen.size(), dealt, "place %d shows every dealt tile" % place)

func _open_first_tile(harness: Harness) -> bool:
	var screen = harness.screen()
	for composition_key in screen.board.picture_keys():
		screen.movement.build_picture(int(str(composition_key).get_slice(":", 1)))
		if not screen.board.tiles.is_empty():
			return true
	return false

func _reach_at_tile(harness: Harness, tile_number: int) -> Dictionary:
	var screen = harness.screen()
	var tile: Dictionary = screen.board.tiles[0]
	screen.round_state.slots[tile.slot] = tile_number
	var hit: Rect2i = tile.hit
	screen._on_reached(Rect2i(hit.position - Vector2i(hit.size.x, 0), Vector2i(hit.size.x * 2, hit.size.y)), 0, false, false)
	return tile

func _test_reaching(runner: Node, harness: Harness) -> void:
	harness.enter_place(0)
	var has_tile = _open_first_tile(harness)
	runner.assert_true(has_tile, "the room has a tile")
	if not has_tile:
		return
	var screen = harness.screen()
	var count: int = screen.board.tiles.size()
	harness.click(Vector2(screen.board.tiles[0].rectangle.get_center()))
	harness.run_steps(2)
	runner.assert_eq(screen.board.tiles.size(), count, "a click takes no tile")
	var taken = _reach_at_tile(harness, 0)
	runner.assert_true(harness.played(RrsAssets.SKILLWAY_TILE_RIGHT_SOUND), "a fitting tile sounds")
	runner.assert_eq(screen.score_plate.value, 20, "a fitting tile gives 20")
	runner.assert_eq(screen.board.tiles.size(), count - 1, "one reach takes one tile")
	var picture: int = screen.board.picture
	screen.movement.build_picture(picture)
	runner.assert_true(screen.board.tiles.all(func(tile): return tile.slot != taken.slot), "a taken tile stays gone")
	if not _open_first_tile(harness):
		return
	_reach_at_tile(harness, 15)
	runner.assert_true(harness.played(RrsAssets.SKILLWAY_TILE_WRONG_SOUND), "a wrong tile sounds")
	runner.assert_eq(screen.score_plate.value, 10, "a wrong tile takes 10")
	for ii in 2:
		if _open_first_tile(harness):
			_reach_at_tile(harness, 15)
	runner.assert_eq(screen.score_plate.value, 0, "the points stop at 0")
	harness.enter_place(0)
	var reaches = []
	harness.screen().movement.reached.connect(func(_rectangle, _event_y, _faces_left, _reaches_right): reaches.append(true))
	harness.hold(KEY_SPACE)
	harness.let_go(KEY_SPACE)
	harness.run_steps(30)
	runner.assert_eq(reaches.size(), 1, "Space reaches once")

func _test_row_sounds(runner: Node, harness: Harness) -> void:
	var screen: RrsSkillwayScreen = null
	var found = {}
	for place in PLACE_COUNT:
		harness.enter_place(place)
		screen = harness.screen()
		found = _find_sound_row(screen)
		if not found.is_empty():
			break
	runner.assert_true(not found.is_empty(), "a row has a sound")
	if found.is_empty():
		return
	screen.silence_sounds()
	found.actor.cel_drawing.emit(int(found.sound.event))
	runner.assert_true(harness.played(str(found.sound.key)), "a row sound plays at its event")
	for overlay_key in [KEY_TAB, KEY_ESCAPE]:
		harness.press(overlay_key)
		harness.step(2)
		screen.silence_sounds()
		found.actor.cel_drawing.emit(int(found.sound.event))
		runner.assert_true(not harness.played(str(found.sound.key)), "no row sound under an overlay")
		harness.module.go_back()
		harness.step(2)

func _find_sound_row(screen: RrsSkillwayScreen) -> Dictionary:
	for composition_key in screen.board.picture_keys():
		screen.movement.build_picture(int(str(composition_key).get_slice(":", 1)))
		var composition = screen.board.composition
		for row_index in composition.rows.size():
			var actor = composition.row_actor(row_index)
			if actor != null and not composition.rows[row_index].sounds.is_empty():
				return {"actor": actor, "sound": composition.rows[row_index].sounds[0]}
	return {}

func _test_keys(runner: Node, harness: Harness) -> void:
	harness.enter_place(0)
	harness.press(KEY_ENTER)
	harness.run_steps(2)
	runner.assert_true(harness.module.flow.overlays().is_empty(), "Enter does nothing")
	harness.press(KEY_TAB)
	harness.step(2)
	runner.assert_true(harness.module.flow.top_screen() is RrsBezel, "Tab opens the bezel")
	harness.module.go_back()
	harness.step(2)
	var options_key = EngineTestSupport.key_press(KEY_P)
	options_key.ctrl_pressed = true
	harness.module.flow.handle_input(options_key)
	harness.step(2)
	runner.assert_true(harness.module.flow.top_screen() is RrsOptions, "Ctrl+P opens the options board")
	harness.module.go_back()
	harness.step(2)
	harness.press(KEY_ESCAPE)
	harness.step(2)
	runner.assert_true(harness.module.flow.top_screen() is RrsQuitQuestion, "Escape asks to quit")
	harness.module.go_back()
	harness.step(2)
	harness.module.handle_back()
	harness.step(2)
	runner.assert_true(harness.module.flow.top_screen() is RrsQuitQuestion, "back asks to quit")
	harness.module.go_back()
	harness.step(2)

func _test_end_of_room(runner: Node, harness: Harness) -> void:
	harness.enter_place(0)
	var screen = harness.screen()
	var opened = harness.screens.size()
	screen.movement.finish_room()
	screen.movement.finish_room()
	runner.assert_true(screen.has_left, "the room is left")
	runner.assert_true(not screen.allows_quit_question() and not screen.allows_bezel(), "input after the end does nothing")
	harness.step(3)
	runner.assert_true(harness.module.flow.base_screen() is RrsProgressScreen, "the end opens progress")
	runner.assert_eq(harness.screens.size(), opened + 1, "the room is left once")

func _test_links(runner: Node, harness: Harness) -> void:
	var table: Dictionary = harness.module.words().table(RrsAssets.TABLE_SKILLWAY)
	for place in PLACE_COUNT:
		harness.enter_place(place)
		var screen = harness.screen()
		var pictures: Dictionary = screen.board.movement_pictures()
		var start = int(str(table.places[place].start_composition).get_slice(":", 1))
		var seen: Dictionary = {start: true}
		var waiting = [start]
		var has_way_out = false
		while not waiting.is_empty():
			var number: int = waiting.pop_back()
			var present = LinkSupport.region_numbers(pictures[number])
			has_way_out = has_way_out or [30, 31, 32, 33].any(func(region): return region in present)
			for target in LinkSupport.links_from(runner, pictures, number):
				if not seen.has(target):
					seen[target] = true
					waiting.append(target)
		runner.assert_eq(seen.size(), pictures.size(), "place %d reaches every picture" % place)
		runner.assert_true(has_way_out, "place %d has a way out" % place)

func _test_scripted_keys(runner: Node, harness: Harness) -> void:
	harness.enter_place(SECOND_PLACE)
	var screen = harness.screen()
	var start: int = screen.movement.picture
	harness.hold(KEY_LEFT)
	runner.assert_true(harness.run_until(func(): return screen.movement.picture != start), "walking left changes the picture")
	harness.let_go(KEY_LEFT)
	runner.assert_eq(screen.movement.picture, start - 1, "to the one before")
	runner.assert_eq(screen.board.picture, start - 1, "and the board follows")
	runner.assert_true(harness.run_until(func(): return screen.movement.figure.is_standing()), "he stops")
	screen.movement.build_picture(BOX_PICTURE)
	screen.movement.figure.stand_at(BOX_CORNER, false)
	harness.hold(KEY_UP)
	runner.assert_true(harness.run_until(func(): return screen.movement.level == 1), "Up climbs the box")
	harness.let_go(KEY_UP)
	runner.assert_true(harness.run_until(func(): return screen.movement.figure.is_standing()), "he stands on it")
	harness.hold(KEY_LEFT)
	runner.assert_true(harness.run_until(func(): return screen.movement.level == 0), "walking off steps down")
	harness.let_go(KEY_LEFT)
	_test_fall(runner, harness)

func _test_fall(runner: Node, harness: Harness) -> void:
	for place in PLACE_COUNT:
		harness.enter_place(place)
		var screen = harness.screen()
		var pictures: Dictionary = screen.board.movement_pictures()
		for number in pictures:
			var present = LinkSupport.region_numbers(pictures[number])
			if not 20 in present or 16 in present or 17 in present or not pictures.has(number - PICTURE_ROW):
				continue
			var falls = []
			screen.movement.fell.connect(func(): falls.append(true))
			screen.movement.build_picture(number)
			var pit: Rect2i = pictures[number].regions.filter(func(region): return region.number == 20)[0].rectangle
			screen.movement.figure.stand_at(Vector2i(pit.get_center().x - 42, 300), false)
			runner.assert_true(harness.run_until(func(): return not falls.is_empty()), "over a pit he falls")
			runner.assert_true(harness.run_until(func(): return screen.movement.figure.is_standing() and not screen.movement.is_locked), "and lands")
			runner.assert_eq(screen.movement.picture, number - PICTURE_ROW, "in the picture below")
			runner.assert_eq(falls.size(), 1, "with one fall")
			return
	runner.assert_true(false, "a picture with a pit")

func _test_actors_follow(runner: Node, harness: Harness) -> void:
	var random = RandomNumberGenerator.new()
	random.seed = SEED
	var keys = [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_SPACE]
	for place in PLACE_COUNT:
		harness.enter_place(place)
		var screen = harness.screen()
		var held: Key = KEY_LEFT
		for ii in RANDOM_STEPS:
			if ii % 8 == 0:
				harness.let_go(held)
				held = keys[random.randi_range(0, keys.size() - 1)]
				harness.hold(held)
			harness.run_steps(1)
			if screen.has_left:
				break
			if not _matches(screen):
				runner.assert_true(false, "place %d step %d shows the figure" % [place, ii])
				break
		harness.let_go(held)
		harness.step(2)

func _matches(screen: RrsSkillwayScreen) -> bool:
	var figure = screen.movement.figure
	var walker = screen.walker
	if figure.is_standing():
		return walker.sam.position == figure.corner and walker.sam.facing_left == figure.faces_left and walker.mover.drawn_cels.is_empty() and not walker.sam.body.drawn_cels.is_empty()
	if walker.mover.drawn_cels.is_empty():
		return false
	return walker.mover.sheet.key == RrsAssets.SKILLWAY_MOVE_SHEET % figure.sheet \
		and walker.mover.event_index == figure.last_event \
		and walker.mover.mirrored == figure.faces_left \
		and walker.mover.drawn_cels.back().position == figure.bounds().position
