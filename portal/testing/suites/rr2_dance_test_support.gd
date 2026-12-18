extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const PACK_PATH = "res://retail/rr2.tlczip"
const SAVE_DIRECTORY = "user://test_rr2_dance/"
const PROFILE_NAME = "Amy"
const ACTIVITY = "dance"
const STEP_LIMIT = 900
const SEED = 7

var _seen_demo_level = -1

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: Rr2Module
	var played: Array = []

	func _module() -> TlcShellModule:
		return module

	func screen() -> Rr2DanceScreen:
		return module.flow.base_screen() as Rr2DanceScreen

	func record(key: String) -> void:
		played.append(key)

func _prepare(level: int, items: int = 0, gems: int = 0, speech: bool = true, demo_seen: bool = true) -> void:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var session = Rr2Session.load_from(SAVE_DIRECTORY)
	session.create_profile(PROFILE_NAME)
	session.mark_control_panel_opened(PROFILE_NAME)
	session.set_level(PROFILE_NAME, ACTIVITY, level)
	session.set_speech_enabled(PROFILE_NAME, speech)
	session.set_item_count(PROFILE_NAME, ACTIVITY, level, items)
	session.set_gem_count(PROFILE_NAME, ACTIVITY, level, gems)
	_seen_demo_level = level if demo_seen else -1
	session.save()

func _launch(runner: Node) -> Harness:
	var harness = Harness.new()
	harness.attach(runner, "rr2", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = Rr2Module.new()
	harness.start_module()
	harness.host.sound.finished.connect(harness.record)
	harness.module.stage.random.seed = SEED
	harness.module.sign_in(PROFILE_NAME)
	if _seen_demo_level >= 0:
		var flags = harness.module.session.activity_flags(PROFILE_NAME, ACTIVITY, _seen_demo_level)
		harness.module.session.set_activity_flags(PROFILE_NAME, ACTIVITY, _seen_demo_level, flags | Rr2DanceScreen.DEMO_SEEN_FLAG)
	harness.module.show_activity(ACTIVITY)
	harness.host.clock.step_ticks(1)
	return harness

func _enter_play(harness: Harness) -> void:
	harness.press(KEY_ENTER)
	harness.host.clock.step_ticks(1)

func _start(runner: Node, level: int, items: int = 0, gems: int = 0, speech: bool = true) -> Harness:
	_prepare(level, items, gems, speech)
	var harness = _launch(runner)
	_enter_play(harness)
	return harness

func _start_demo(runner: Node, level: int, items: int = 0) -> Harness:
	_prepare(level, items, 0, true, false)
	var harness = _launch(runner)
	_enter_play(harness)
	return harness

func _wait(harness: Harness, condition: Callable) -> bool:
	return harness.step_until(condition, STEP_LIMIT) >= 0

func _requested(harness: Harness, key: String) -> bool:
	return harness.played.has(key) or harness.host.sound.is_playing_key(key)

func _click_bale(harness: Harness, column: int) -> void:
	harness.click(Vector2(Rr2Assets.DANCE_BALE_HOTSPOTS[column].get_center()))

func _click_floor(harness: Harness, column: int) -> void:
	harness.click(Vector2(Rr2Assets.DANCE_FLOOR_HOTSPOTS[column].get_center()))

func _place(harness: Harness, dancer_index: int, column: int) -> void:
	_click_bale(harness, harness.screen().rules.dancers[dancer_index].column)
	_click_floor(harness, column)

func _arrange(harness: Harness, columns_by_rank: Array) -> void:
	var rules = harness.screen().rules
	for rank in columns_by_rank.size():
		_place(harness, rules.dancer_with_rank(rank), columns_by_rank[rank])

func _solve(harness: Harness) -> void:
	_arrange(harness, [0, 1, 2, 3])

func _finish_round(harness: Harness) -> bool:
	_solve(harness)
	return _wait(harness, func(): return harness.screen().phase == Rr2DanceScreen.Phase.PLAY)

func _shown(actors: Array) -> int:
	return actors.filter(func(actor): return actor.is_active()).size()

func _placed(actor: TlcActor, sheet_key: String, base_position: Vector2i, layer: int) -> bool:
	return actor.sheet.key == sheet_key and actor.base_position == base_position and actor.layer == layer
