extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrk_activity_depth/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrk", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.finishes_sounds = false
	harness.module = RrkModule.new()
	harness.start_module()
	var session = harness.module.session
	session.create_profile(PLAYER_NAME)
	session.set_active_profile(PLAYER_NAME)
	for path in range(1, RrkAssets.PATH_COUNT + 1):
		session.mark_scene_e_intro_played(path)
		session.mark_intro_played(path)
	_test_canoe_match(runner, _open(harness, "skill_site", 1))
	_test_diner_lineup(runner, _open(harness, "skill_site", 2))
	_test_number_lumber(runner, _open(harness, "skill_site", 3))
	_test_counting_lake(runner, harness, _open(harness, "skill_site", 5))
	_test_camp_clock(runner, _open(harness, "play_and_learn", 1))
	_test_action_reaction(runner, _open(harness, "play_and_learn", 2))
	_test_scrapbook(runner, _open(harness, "play_and_learn", 3))
	_test_library(runner, _open(harness, "play_and_learn", 5))
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _open(harness: Harness, screen_name: String, path: int) -> RrkCampScreen:
	harness.module.replace_screen(screen_name, path)
	harness.step(CHANGE_TICKS)
	return harness.module.flow.base_screen() as RrkCampScreen

func _in_front(front: Node2D, back: Node2D) -> bool:
	if front.z_index != back.z_index:
		return front.z_index > back.z_index
	return front.get_index() > back.get_index()

func _front_to_back(actors: Array) -> bool:
	return range(1, actors.size()).all(func(ii): return _in_front(actors[ii - 1], actors[ii]))

func _test_canoe_match(runner: Node, screen: RrkCanoeMatchScreen) -> void:
	var tarps = screen.cards.tarps
	runner.assert_true(_front_to_back([tarps[4], tarps[3], tarps[2], tarps[1], tarps[0], screen.cards.pictures[4][0]]), "canoe match: a lower tarp covers the one above it, pictures stay under the tarps")
	runner.assert_true(_front_to_back([screen.mattie.player, screen.reader.player, screen.supplies, tarps[4]]), "canoe match: Mattie stands in front of Reader, both before the props")
	var overlap = screen.hotspots.spot_rect(screen.MATTIE_SPOT).intersection(screen.hotspots.spot_rect(screen.READER_SPOT))
	runner.assert_true(screen.hotspots.spot_at(Vector2(overlap.get_center())) == screen.MATTIE_SPOT, "canoe match: a click where they overlap reaches Mattie")

func _test_diner_lineup(runner: Node, screen: RrkDinerLineupScreen) -> void:
	screen.session().award_supply(2)
	screen.reward.begin()
	runner.assert_true(_in_front(screen.reward.gopher, screen.mattie.player), "diner lineup: the gopher brings the supply in front of Mattie")
	screen.reward._after_lines()
	runner.assert_true(screen.reward.exits != null and _in_front(screen.reward.exits, screen.board.items[0]), "diner lineup: the leaving gopher passes in front of the counter food")

func _test_number_lumber(runner: Node, screen: RrkNumberLumberScreen) -> void:
	runner.assert_true(_in_front(screen.river.waiting_jetski, screen.babs.jumper), "number lumber: Babs lands behind the side of the jet ski")

func _test_counting_lake(runner: Node, harness: Harness, screen: RrkCountingLakeScreen) -> void:
	harness.module.show_screen(screen.SPIKE_SPEED_SCREEN)
	harness.step(CHANGE_TICKS)
	var dialog = harness.module.flow.top_screen() as RrkSpikeSpeedScreen
	var controls = dialog.buttons + [dialog.pointer, dialog.done_button]
	runner.assert_true(controls.all(func(control): return _in_front(control, dialog.players[0])), "counting lake: the speed dialog's buttons are in front of its panel")
	harness.module.go_back()
	harness.step(CHANGE_TICKS)

func _test_camp_clock(runner: Node, screen: RrkCampClockScreen) -> void:
	screen._next_story()
	runner.assert_true(_in_front(screen.speaker, screen.pictures[0]), "camp clock: the loudspeaker hangs over the first picture")

func _test_action_reaction(runner: Node, screen: RrkActionReactionScreen) -> void:
	runner.assert_true(_front_to_back([screen.exit_sprite, screen.lights[0], screen.reader, screen.instructions]), "action reaction: exit, light, Reader, screen from front to back")
	screen._finish_clip()
	runner.assert_true(screen.picture != null and _in_front(screen.reader, screen.picture), "action reaction: Reader's head is in front of the story picture")

func _test_scrapbook(runner: Node, screen: RrkSeasonsScrapbookScreen) -> void:
	var board = screen.board
	runner.assert_true(_front_to_back([board.squirrel, board.leaves, board.animations[0], board.water, board.sun, board.reader]), "seasons scrapbook: the season animations play in front of Reader")

func _test_library(runner: Node, screen: RrkCampLibraryScreen) -> void:
	var behind = screen.shelf.characters.values() + [screen.shelf.centipede, screen.book_highlight, screen.shelf_highlight]
	runner.assert_true(behind.all(func(actor): return _in_front(screen.mattie, actor)), "camp library: Mattie is in front of the shelf and its characters")
	screen.pages.open_page()
	runner.assert_true(_in_front(screen.pages.icons[0], screen.pages.frames[0]), "camp library: a choice stays visible inside its box")
