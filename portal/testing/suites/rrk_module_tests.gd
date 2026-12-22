extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrk_module/"
const CAMP_SCREENS = ["supplies_list", "level_set", "owl_ride"]
const POP_SCREENS = ["pop", "progress", "dance_hall"]
const SIGN_IN_SCREENS = ["sign_in", "sign_in_remove", "sign_in_replay", "practice"]
const PACK_PATH = "res://retail/rrk.tlczip"
const PLACEHOLDER_SCRIPT = "res://game/rrk/screen/rrk_placeholder_screen.gd"
const INTRO_SCRIPT = "res://game/rrk/screen/rrk_intro_screen.gd"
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
	harness.module = RrkModule.new()
	harness.start_module()
	var module = harness.module
	runner.assert_true(module.native_size() == Vector2i(640, 480) and module.current_route.name == RrkModule.FIRST_SCREEN and harness.base_script() == INTRO_SCRIPT, "the RRK module starts at the intro")
	runner.assert_true(not module.show_screen("nowhere") and not module.show_screen("trail") and not module.show_screen("trail", 6), "unknown screens and path screens without a path are refused")
	runner.assert_true(module.session.create_profile("Amy") and module.sign_in("Amy") and not module.sign_in("Nobody"), "the module signs a profile in")
	runner.assert_true(not module.words().table("ui_strings").is_empty(), "the pack tables load through the module")
	for screen_name in RrkModule.screen_names():
		if screen_name == RrkModule.FIRST_SCREEN or screen_name == "campsite" or screen_name == "trail" or screen_name == "gateway" or screen_name == "entrance" or screen_name == "play_and_learn" or screen_name == "skill_site" or SIGN_IN_SCREENS.has(screen_name) or CAMP_SCREENS.has(screen_name) or POP_SCREENS.has(screen_name) or screen_name == "quit_box" or screen_name == "spike_speed" or screen_name == "closing":
			continue
		_visit(runner, harness, screen_name)
	harness.press(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(module.current_route.name == "sign_in", "backing out of the intro skips to sign in")
	harness.press(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(module.flow.top_screen() is RrkQuitScreen, "backing out of sign in asks to quit")
	module.leave_game()
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.exit_count == 1 and RrkSession.load_from(SAVE_DIRECTORY).has_profile("Amy"), "backing out of the first screen leaves the game and saves")
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _visit(runner: Node, harness: Harness, screen_name: String) -> void:
	var module = harness.module
	var route_path = 1 if RrkModule.PATH_SCREENS.has(screen_name) else 0
	var start_route = module.current_route.duplicate()
	var start_screen = module.flow.base_screen()
	var overlay = RrkModule.OVERLAY_SCREENS.has(screen_name)
	runner.assert_true(module.show_screen(screen_name, route_path), screen_name + " accepts a route")
	harness.step(CHANGE_TICKS)
	var top = module.flow.top_screen()
	var opened = top.screen_name == screen_name and top.path == route_path and (module.flow.overlays().size() == 1) == overlay
	runner.assert_true(opened and harness.top_script() == PLACEHOLDER_SCRIPT, screen_name + " opens its placeholder")
	harness.press(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	var returned = module.flow.overlays().is_empty() and module.current_route == start_route if overlay else module.current_route == start_route
	runner.assert_true(returned and (overlay and module.flow.base_screen() == start_screen or not overlay), screen_name + " returns to the previous screen")
