extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrk_leaving/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PROFILE = "Zed"
const CHANGE_TICKS = 3

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func quit_screen() -> RrkQuitScreen:
		return module.flow.top_screen() as RrkQuitScreen

	func click_spot(spot_name: String) -> void:
		var screen = module.flow.top_screen()
		click(Vector2(screen.hotspots.spot_rect(spot_name).get_center()))
		step(CHANGE_TICKS)

	func key(keycode: Key) -> void:
		module.flow.handle_input(EngineTestSupport.key_press(keycode))
		step(CHANGE_TICKS)

func run(runner: Node) -> void:
	_test_rules(runner)
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_layout(runner)
	_test_answers(runner)
	_test_outside_and_stacking(runner)
	_test_shutdown_saves(runner)
	_test_exit_routes(runner)

func _open(runner: Node, base: String = "campsite") -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrk", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = RrkModule.new()
	harness.start_module()
	harness.module.session.create_profile(PROFILE)
	harness.module.session.set_active_profile(PROFILE)
	harness.module.replace_screen(base, 0)
	harness.step(CHANGE_TICKS)
	harness.module.show_screen("quit_box")
	harness.step(CHANGE_TICKS)
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_rules(runner: Node) -> void:
	runner.assert_true(RrkLeaveRules.answer(KEY_Y) == RrkLeaveRules.Answer.YES, "Y answers yes")
	runner.assert_true(RrkLeaveRules.answer(KEY_N) == RrkLeaveRules.Answer.NO and RrkLeaveRules.answer(KEY_ESCAPE) == RrkLeaveRules.Answer.NO, "N and Escape answer no")
	runner.assert_true(RrkLeaveRules.answer(KEY_ENTER) == RrkLeaveRules.Answer.NONE and RrkLeaveRules.answer(KEY_SPACE) == RrkLeaveRules.Answer.NONE, "other keys answer nothing")
	var rows = [
		["intro", {"stage": 3}, "goto", "sign_in"],
		["intro", {"stage": 8}, "goto", "sign_in"],
		["intro", {"stage": 9}, "ignore", ""],
		["intro", {"stage": 13}, "ignore", ""],
		["sign_in", {}, "push_quit", "quit_box"],
		["campsite", {}, "push_quit", "quit_box"],
		["campsite", {"locked": true}, "ignore", ""],
		["sign_in_remove", {}, "answer", "no"],
		["sign_in_replay", {}, "answer", "right_button"],
		["practice", {}, "goto", "sign_in"],
		["supplies_list", {}, "pop", ""],
		["level_set", {}, "pop", ""],
		["owl_ride", {}, "ignore", ""],
		["pop", {}, "close_pad", ""],
		["pop_education", {}, "done", ""],
		["progress", {"page": "hub"}, "goto", "campsite"],
		["progress", {"page": "report"}, "done", ""],
		["dance_hall", {}, "goto", "campsite"],
		["team_screen", {}, "goto", "sign_in"],
		["quit_box", {}, "answer", "no"],
		["closing", {}, "ignore", ""],
		["trail", {}, "ignore", ""],
		["gateway", {"own_back": true}, "own_back", ""],
		["skill_site", {}, "push_quit", "quit_box"],
		["entrance", {"modal": true}, "modal", ""],
	]
	var rows_ok = true
	for row in rows:
		var action = RrkLeaveRules.back_action(row[0], row[1])
		rows_ok = rows_ok and action.kind == row[2] and action.target == row[3]
	runner.assert_true(rows_ok, "back_action matches every row of the back table")
	runner.assert_true(RrkLeaveRules.back_action("progress", {"page": "hub"}).mode == 12 and RrkLeaveRules.back_action("dance_hall").mode == 13, "the progress hub and dance hall go back to campsite modes 12 and 13")

func _test_layout(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.quit_screen()
	runner.assert_true(screen != null, "the quit box is shown")
	runner.assert_true(screen.hotspots.spot_rect("yes") == RrkAssets.QUIT_YES_RECT and screen.hotspots.spot_rect("no") == RrkAssets.QUIT_NO_RECT, "the Yes and No regions sit at their retail rects")
	runner.assert_true(screen.hotspots.spot_rect("block") == screen.full_screen(), "a full-screen region swallows clicks")
	runner.assert_true(screen.box != null and screen.box.placed_position() == RrkAssets.QUIT_BOX_POSITION, "the box sits at its position")
	runner.assert_true(screen.yes_head != null and screen.yes_head.playing and screen.yes_head.sequence_name == "Yes" and screen.yes_head.placed_position() == RrkAssets.QUIT_YES_POSITION, "the Yes head plays its sequence from its start")
	runner.assert_true(screen.no_head != null and screen.no_head.playing and screen.no_head.sequence_name == "No" and screen.no_head.placed_position() == RrkAssets.QUIT_NO_POSITION, "the No head plays its sequence from its start")
	runner.assert_true(screen.question_started, "the question clip starts with the box")
	_close(harness)

func _test_answers(runner: Node) -> void:
	for answer in ["yes_click", "yes_key", "no_click", "no_key", "escape", "back"]:
		var harness = _open(runner)
		harness.module.session.set_counter(1, 3)
		match answer:
			"yes_click":
				harness.click_spot("yes")
			"yes_key":
				harness.key(KEY_Y)
			"no_click":
				harness.click_spot("no")
			"no_key":
				harness.key(KEY_N)
			"escape":
				harness.key(KEY_ESCAPE)
			"back":
				harness.module.handle_back()
				harness.step(CHANGE_TICKS)
		if answer.begins_with("yes"):
			var saved = RrkSession.load_from(SAVE_DIRECTORY)
			saved.set_active_profile(PROFILE)
			runner.assert_true(harness.exit_count == 1 and saved.counter(1) == 3, "Yes by " + answer + " saves the profile and leaves the game")
		else:
			runner.assert_true(harness.exit_count == 0 and harness.module.flow.top_screen() is RrkCampsiteScreen and not harness.module.flow.top_screen().locked, "No by " + answer + " returns to the screen below")
		_close(harness)

func _test_outside_and_stacking(runner: Node) -> void:
	var harness = _open(runner)
	harness.click(Vector2(5, 5))
	harness.step(CHANGE_TICKS)
	harness.key(KEY_ENTER)
	harness.key(KEY_SPACE)
	runner.assert_true(harness.quit_screen() != null and harness.exit_count == 0, "clicks outside the regions and other keys do nothing")
	harness.module.show_screen("quit_box")
	harness.step(CHANGE_TICKS)
	harness.module.flow.top_screen().say_no()
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.flow.top_screen() is RrkCampsiteScreen, "the box never stacks over itself")
	_close(harness)

func _test_shutdown_saves(runner: Node) -> void:
	var harness = _open(runner)
	harness.module.session.set_counter(2, 4)
	harness.module.shutdown()
	var saved = RrkSession.load_from(SAVE_DIRECTORY)
	saved.set_active_profile(PROFILE)
	runner.assert_true(saved.counter(2) == 4, "shutdown saves without a box answer")
	_close(harness)

func _test_exit_routes(runner: Node) -> void:
	for route in ["quit_box_yes", "quit_box_no", "quit_box_pop"]:
		var harness = _open(runner)
		harness.module.close_overlay()
		harness.step(CHANGE_TICKS)
		var routes = preload("res://testing/suites/rrk_exit_routes.gd").new()
		var portal_host = Node.new()
		portal_host.set_script(preload("res://testing/suites/rrk_exit_route_host.gd"))
		portal_host.module = harness.module
		portal_host.game_host = harness.host
		runner.assert_true(routes.leave(portal_host, route), "exit route " + route + " leaves the game")
		portal_host.free()
		_close(harness)
