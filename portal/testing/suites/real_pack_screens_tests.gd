extends RefCounted

const TestSupport = preload("res://testing/suites/test_support.gd")
const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const GAME_PREFIX = "--game="
const SAVE_DIRECTORY = "user://test_real_pack_screens/"
const PLAYER_NAME = "Amy"
const PLACEHOLDER_MARK = "placeholder"
const SETTLE_TICKS = 6
const PLAY_TICKS = 40
const CLICK_COUNT = 24
const CLICK_TICKS = 6
const CLICK_SEED = 7
const NATIVE_SIZE = Vector2i(640, 480)
const KNOWN_GAPS = {
	"rr1": [],
	"rr2": [],
	"rr3": ["clue_hounds", "sneak_peek", "ed_words"],
	"rrk": ["team_screen", "kids_screen", "pop_education"],
	"rrf": ["hour_movie"],
	"rrs": ["transition", "tower_room", "runway_entrance", "skillway_entrance", "activity_room"],
}

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: TlcShellModule

	func _module() -> TlcShellModule:
		return module

func run(runner: Node) -> void:
	var wanted = TestSupport.argument_list(GAME_PREFIX)
	for game_id in KNOWN_GAPS:
		if not wanted.is_empty() and not wanted.has(game_id):
			continue
		var pack_path = "res://retail/%s.tlczip" % game_id
		if not FileAccess.file_exists(pack_path):
			print("SKIP: no retail pack at " + pack_path)
			continue
		_test_game(runner, game_id, pack_path)
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_game(runner: Node, game_id: String, pack_path: String) -> void:
	var gaps: Array = KNOWN_GAPS[game_id].duplicate()
	var visits = _visits(game_id)
	for screen_name in visits:
		var harness = _open(runner, game_id, pack_path)
		var counter = ErrorCounter.new()
		OS.add_logger(counter)
		visits[screen_name].call(harness.module)
		harness.step(SETTLE_TICKS)
		var scripts = [harness.base_script(), harness.top_script()]
		harness.step(PLAY_TICKS)
		_click_around(harness)
		OS.remove_logger(counter)
		var is_placeholder = scripts.any(func(path): return path.contains(PLACEHOLDER_MARK))
		runner.assert_true(is_placeholder == gaps.has(screen_name), "%s %s opens %s" % [game_id, screen_name, "its known placeholder" if gaps.has(screen_name) else "a real screen"])
		runner.assert_true(counter.error_count == 0, "%s %s plays without errors %s" % [game_id, screen_name, counter.messages.slice(0, 2)])
		harness.stop()
	for gap in gaps:
		runner.assert_true(visits.has(gap), "%s known gap %s is a visited screen" % [game_id, gap])

func _click_around(harness: Harness) -> void:
	var random = RandomNumberGenerator.new()
	random.seed = CLICK_SEED
	for ii in CLICK_COUNT:
		if harness.exit_count > 0:
			return
		var screen = harness.module.flow.top_screen()
		if screen == null:
			return
		var spots: Array = screen.hotspots._spots.map(func(spot): return spot.name)
		var point = Vector2(random.randi_range(0, harness.viewport.size.x - 1), random.randi_range(0, harness.viewport.size.y - 1))
		if not spots.is_empty() and ii % 4 != 3:
			point = Vector2(screen.hotspots.spot_rect(spots[random.randi_range(0, spots.size() - 1)]).get_center())
		harness.click(point)
		harness.step(CLICK_TICKS)

func _open(runner: Node, game_id: String, pack_path: String) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	var native_size = TlcStage.NATIVE_SIZE if game_id in ["rr1", "rr2", "rr3"] else NATIVE_SIZE
	harness.attach(runner, game_id, ShellTestSupport.SharedPacks.open_path(pack_path), SAVE_DIRECTORY, native_size)
	harness.module = _new_module(game_id)
	harness.start_module()
	var session = harness.module.session
	if game_id == "rrs":
		session.add_player(PLAYER_NAME)
		session.world_opened()
	else:
		session.create_profile(PLAYER_NAME)
		session.set_active_profile(PLAYER_NAME)
	return harness

func _new_module(game_id: String) -> TlcShellModule:
	match game_id:
		"rr1":
			return Rr1Module.new()
		"rr2":
			return Rr2Module.new()
		"rr3":
			return Rr3Module.new()
		"rrk":
			return RrkModule.new()
		"rrf":
			return RrfModule.new()
	return RrsModule.new()

func _visits(game_id: String) -> Dictionary:
	match game_id:
		"rr1":
			return _rr1_visits()
		"rr2":
			return _rr2_visits()
		"rr3":
			return _rr3_visits()
		"rrk":
			return _rrk_visits()
		"rrf":
			return _rrf_visits()
	return _named_visits(RrsModule.screen_names())

func _rrf_visits() -> Dictionary:
	var visits = _named_visits(RrfModule.screen_names())
	visits["travel"] = func(module): module.travel_to("treehouse")
	return visits

func _named_visits(screen_names: Array) -> Dictionary:
	var visits = {}
	for screen_name in screen_names:
		visits[screen_name] = func(module): module.show_screen(screen_name)
	return visits

func _rr1_visits() -> Dictionary:
	var visits = {
		"walk_up": func(module): module.show_walk_up(),
		"entrance": func(module): module.show_entrance(),
		"sign_in": func(module): module.show_sign_in(),
		"station_hub": func(module): module.show_station_hub(),
		"sort_play": func(module): module.show_sort_play(),
		"train_play": func(module): module.show_train_play(),
		"match_play": func(module): module.show_match_play(0),
		"label_play": func(module): module.show_label_play(false),
		"quit": func(module): module.open_quit_dialog(),
	}
	for activity in ["match", "label", "sort", "train"]:
		visits[activity] = func(module): module.show_activity(activity)
		visits[activity + "_panel"] = func(module): module.open_control_panel(activity)
	return visits

func _rr2_visits() -> Dictionary:
	var visits = {
		"title_presents": func(module): module.show_title_presents(),
		"title_station": func(module): module.show_title_station(),
		"sign_in": func(module): module.show_sign_in(),
		"main_menu": func(module): module.show_main_menu(),
		"match_play": func(module): module.show_match(),
		"dance_play": func(module): module.show_dance(),
		"control_panel": func(module): module.open_control_panel(),
		"quit": func(module): module.open_quit_dialog(),
	}
	for activity in Rr2Session.ACTIVITIES:
		visits[activity] = func(module): module.show_activity(activity)
		visits[activity + "_ride"] = func(module): module.show_train_ride(activity)
	return visits

func _rr3_visits() -> Dictionary:
	var visits = {
		"sign_in": func(module): module.show_sign_in(),
		"main_menu": func(module): module.show_main_menu(),
		"printing_press": func(module): module.show_activity("printing_press"),
		"press_board": func(module): module.show_press_board(),
		"scoop_board": func(module): module.show_scoop_board(),
		"options": func(module): module.open_options(),
		"level_grid": func(module): module.open_level_grid(),
		"quit": func(module): module.open_quit_question(),
	}
	for activity in Rr3Session.ACTIVITIES:
		visits[activity] = func(module): module.show_activity(activity)
	return visits

func _rrk_visits() -> Dictionary:
	var visits = {}
	for screen_name in RrkModule.screen_names():
		if screen_name == "site_cut":
			visits[screen_name] = func(module): module.show_screen(screen_name, RrkAssets.PathNumber.TWO)
			continue
		if not RrkModule.PATH_SCREENS.has(screen_name):
			visits[screen_name] = func(module): module.show_screen(screen_name)
			continue
		for path in range(1, 6):
			visits["%s_%d" % [screen_name, path]] = func(module): module.show_screen(screen_name, path)
	return visits
