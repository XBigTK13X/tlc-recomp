extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrk_module/"
const PACK_PATH = "res://retail/rrk.tlczip"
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
