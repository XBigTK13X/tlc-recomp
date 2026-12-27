extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrk_camp_layer/"
const PACK_PATH = "res://retail/rrk.tlczip"
const CHANGE_TICKS = 3
const PLAYER_NAME = "Amy"
const FRAME_MILLISECONDS = 125
const FRAME_LIMIT = 120
const FIRST_FRAMES = [0, 13, 26, 39, 62]
const BONUS_FRAMES = [52, 56, 58, 54, 60]
const LABEL_POSITIONS = [Vector2i(406, 18), Vector2i(26, 20), Vector2i(26, 250), Vector2i(450, 250), Vector2i(260, 118)]
const ARROW_POSITIONS = [Vector2i(202, 237), Vector2i(272, 237), Vector2i(342, 237), Vector2i(413, 237)]
const EDGE_POINTS = [Vector2(10, 240), Vector2(320, 10), Vector2(630, 240), Vector2(320, 470)]
const ART_POINT = Vector2(320, 240)
const SITE_PATH = 2

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func top():
		return module.flow.top_screen()

	func base():
		return module.flow.base_screen()

	func press_spot(spot_name: String) -> void:
		click(Vector2(top().hotspots.spot_rect(spot_name).get_center()))
		step(3)

	func play_until(condition: Callable) -> bool:
		for ii in FRAME_LIMIT:
			if condition.call():
				return true
			top().advance_animation(FRAME_MILLISECONDS)
		return condition.call()

	func finish_sound(handle: int, key: String) -> void:
		host.sound_pool.finished.emit(handle, key)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_list_frames(runner)
	_test_list_edges(runner)
	_test_list_cover(runner)
	_test_level_set(runner)
	_test_level_clips(runner)
	_test_owl_ride(runner)

func _open(runner: Node, base_screen: String, base_path: int, prepare: Callable = Callable()) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrk", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = RrkModule.new()
	harness.start_module()
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.set_active_profile(PLAYER_NAME)
	if prepare.is_valid():
		prepare.call(harness.module.session)
	harness.module.replace_screen(base_screen, base_path)
	harness.step(CHANGE_TICKS)
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _open_list(runner: Node, counter: int, flag: int) -> Harness:
	var prepare = func(session):
		for path in range(1, 6):
			session.set_counter(path, counter)
			if flag == 1:
				session.award_bonus(path)
	var harness = _open(runner, "campsite", 0, prepare)
	harness.module.show_screen("supplies_list")
	harness.step(CHANGE_TICKS)
	return harness

func _test_list_frames(runner: Node) -> void:
	for state in [[0, 0], [12, 1]]:
		var harness = _open_list(runner, state[0], state[1])
		var screen = harness.top()
		var ok = screen is RrkSuppliesListScreen and screen.pictures.size() == 5 and screen.bonus_pictures.size() == 5 and screen.counters.size() == 5
		for ii in 5:
			if not ok:
				break
			var flag = state[1]
			ok = screen.pictures[ii].current_cel == FIRST_FRAMES[ii] + state[0]
			ok = ok and screen.bonus_pictures[ii].current_cel == BONUS_FRAMES[ii] + flag
			ok = ok and screen.counters[ii].current_cel == 5 + state[0] + flag
			ok = ok and screen.labels[ii].current_cel == ii and screen.labels[ii].placed_position() == LABEL_POSITIONS[ii]
			ok = ok and screen.counters[ii].placed_position() == LABEL_POSITIONS[ii] + Vector2i(0, 12)
			ok = ok and screen.pictures[ii].z_index < screen.bonus_pictures[ii].z_index and screen.bonus_pictures[ii].z_index < screen.counters[ii].z_index
			for jj in ii:
				ok = ok and not _bounds(screen.pictures[ii]).intersects(_bounds(screen.pictures[jj]).grow(-60))
		runner.assert_true(ok, "supplies_list shows picture, bonus, and counter cels for counter " + str(state[0]) + " and flag " + str(state[1]))
		_close(harness)

func _bounds(player: RrkAnimationPlayer) -> Rect2i:
	return Rect2i(player.placed_position(), player.cel_regions[player.current_cel].size)

func _test_list_edges(runner: Node) -> void:
	for ii in EDGE_POINTS.size():
		var harness = _open_list(runner, 3, 0)
		harness.click(EDGE_POINTS[ii])
		harness.step(CHANGE_TICKS)
		runner.assert_true(harness.top() is RrkCampsiteScreen, "edge " + str(ii) + " pops the supplies list")
		_close(harness)
	var inert = _open_list(runner, 3, 0)
	inert.click(ART_POINT)
	inert.step(CHANGE_TICKS)
	runner.assert_true(inert.top() is RrkSuppliesListScreen, "the art area does not pop the supplies list")
	inert.press(KEY_ESCAPE)
	inert.step(CHANGE_TICKS)
	runner.assert_true(inert.top() is RrkCampsiteScreen, "Escape pops the supplies list")
	_close(inert)

func _test_list_cover(runner: Node) -> void:
	var harness = _open_list(runner, 0, 0)
	var stage = harness.module.stage
	var hidden = true
	for child in stage.actor_layer.get_children():
		hidden = hidden and (child.visible == (child in harness.top().players))
	runner.assert_true(stage.background_key == RrkAssets.CAMP_SUPPLY_BACKGROUND and hidden, "the list shows its backdrop and hides the campsite actors")
	var narrated = harness.top().played_clips == [RrkAssets.CAMP_SUPPLY_SOUND]
	harness.module.go_back()
	harness.step(CHANGE_TICKS)
	var restored = stage.background_key == RrkAssets.CAMPSITE_BACKGROUND and stage.palette_key == RrkAssets.CAMPSITE_PALETTE
	runner.assert_true(narrated and restored, "the list plays its narration once and restores the campsite backdrop on pop")
	_close(harness)

func _open_level_set(runner: Node, start_level: int) -> Harness:
	var prepare = func(session):
		session.practice = true
		session.set_practice_level(SITE_PATH, start_level)
	var harness = _open(runner, "skill_site", SITE_PATH, prepare)
	harness.module.show_screen("level_set", SITE_PATH)
	harness.step(CHANGE_TICKS)
	return harness

func _test_level_set(runner: Node) -> void:
	var harness = _open_level_set(runner, 3)
	var screen = harness.top()
	runner.assert_true(screen is RrkLevelSetScreen and screen.arrow_position() == ARROW_POSITIONS[2], "the arrow starts on the current practice level")
	var ok = true
	for level_number in [1, 2, 4, 3]:
		harness.press_spot(RrkLevelSetScreen.level_spot(level_number))
		ok = ok and harness.module.session.practice_level(SITE_PATH) == level_number
		ok = ok and screen.arrow_position() == ARROW_POSITIONS[level_number - 1] and screen.level == level_number
	runner.assert_true(ok, "level buttons write ids 1 to 4 at once and the arrow follows")
	harness.click(Vector2(5, 5))
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.top() == screen, "a click outside the dialog is swallowed")
	harness.press_spot(RrkLevelSetScreen.DONE_SPOT)
	runner.assert_true(harness.top() is RrkDinerLineupScreen, "Done pops back to the site")
	_close(harness)
	var escaping = _open_level_set(runner, 1)
	escaping.press(KEY_ESCAPE)
	escaping.step(CHANGE_TICKS)
	runner.assert_true(escaping.top() is RrkDinerLineupScreen, "Escape closes the level chooser like Done")
	_close(escaping)

func _test_level_clips(runner: Node) -> void:
	var harness = _open_level_set(runner, 1)
	var screen = harness.top()
	var first = RrkAssets.CAMP_LEVEL_SET_SOUNDS[0]
	var second = RrkAssets.CAMP_LEVEL_SET_SOUNDS[1]
	var before = screen.played_clips == [first]
	harness.finish_sound(screen.clip_handles[0], first)
	runner.assert_true(before and screen.played_clips == [first, second], "the two level clips play in order")
	_close(harness)

func _test_owl_ride(runner: Node) -> void:
	var harness = _open(runner, "owl_ride", 3)
	var screen = harness.top()
	var stage = harness.module.stage
	var started = screen is RrkOwlRideScreen and screen.locked and screen.cursor_hidden and screen.hotspots.input_locked
	started = started and stage.background_key == RrkAssets.CAMP_OWL_BACKGROUNDS[0] and screen.ride.sequence_name == "Start"
	runner.assert_true(started, "the owl ride starts locked with the cursor hidden on the black backdrop playing Start")
	harness.press(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.top() == screen, "Escape and back are ignored during the ride")
	harness.module.handle_back()
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.top() == screen, "the back button is ignored during the ride")
	var swapped = harness.play_until(func(): return stage.background_key == RrkAssets.CAMP_OWL_BACKGROUNDS[1])
	runner.assert_true(swapped and screen.ride.sequence_name == "Finish", "Start ends on the campsite backdrop and Finish plays")
	var left = false
	for ii in FRAME_LIMIT:
		screen.advance_animation(FRAME_MILLISECONDS)
		harness.step(1)
		if harness.base() != screen:
			left = true
			break
	harness.step(CHANGE_TICKS)
	var campsite = harness.base()
	runner.assert_true(left and campsite is RrkCampsiteScreen and campsite.mode == 9, "Finish builds the campsite in mode 6 plus the path")
	_close(harness)
