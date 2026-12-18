extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const PACK_PATH = "res://retail/rr2.tlczip"
const SAVE_DIRECTORY = "user://test_rr2_vowel_pond/"
const PROFILE_NAME = "Amy"
const ACTIVITY = "vowel_pond"
const STEP_LIMIT = 3000
const SEED = 7

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: Rr2Module
	var played: Array = []

	func _module() -> TlcShellModule:
		return module

	func screen() -> Rr2VowelPondScreen:
		return module.flow.base_screen() as Rr2VowelPondScreen

	func record(key: String) -> void:
		played.append(key)

func _enter(runner: Node, level: int, items: int = 0, gems: int = 0, speech: bool = true, lesson_heard: bool = true, skip_title: bool = true) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var session = Rr2Session.load_from(SAVE_DIRECTORY)
	session.create_profile(PROFILE_NAME)
	session.mark_control_panel_opened(PROFILE_NAME)
	session.set_level(PROFILE_NAME, ACTIVITY, level)
	session.set_speech_enabled(PROFILE_NAME, speech)
	session.set_item_count(PROFILE_NAME, ACTIVITY, level, items)
	session.set_gem_count(PROFILE_NAME, ACTIVITY, level, gems)
	if lesson_heard:
		session.set_activity_flags(PROFILE_NAME, ACTIVITY, level, Rr2VowelPondScreen.LESSON_HEARD_FLAG)
	session.save()
	var harness = Harness.new()
	harness.attach(runner, "rr2", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = Rr2Module.new()
	harness.start_module()
	harness.module.stage.random.seed = SEED
	harness.module.sign_in(PROFILE_NAME)
	harness.host.sound.finished.connect(harness.record)
	harness.module.show_activity(ACTIVITY)
	harness.host.clock.step_ticks(1)
	if skip_title:
		harness.press(KEY_ENTER)
		harness.host.clock.step_ticks(1)
	return harness

func _start(runner: Node, level: int, items: int = 0, gems: int = 0, speech: bool = true) -> Harness:
	var harness = _enter(runner, level, items, gems, speech)
	_ready(harness)
	return harness

func _wait(harness: Harness, condition: Callable) -> bool:
	return harness.step_until(condition, STEP_LIMIT) >= 0

func _ready(harness: Harness) -> bool:
	var skippable = [Rr2VowelPondScreen.Phase.TITLE, Rr2VowelPondScreen.Phase.TEACHING, Rr2VowelPondScreen.Phase.ANNOUNCING]
	for ii in skippable.size() + 1:
		if not _wait(harness, func(): return harness.screen().phase != Rr2VowelPondScreen.Phase.RESOLVING):
			return false
		if not skippable.has(harness.screen().phase):
			break
		harness.press(KEY_ENTER)
	return _wait(harness, func(): return harness.screen().phase == Rr2VowelPondScreen.Phase.IDLE and harness.screen().swimmers.is_waiting())

func _fish_where(harness: Harness, matching: bool) -> bool:
	for ii in Rr2VowelPondRules.FISH_COUNT * 2:
		if not _ready(harness):
			return false
		if (harness.screen().swimmers.fish.side > 0) == matching:
			return true
		harness.screen().swimmers.let_go()
	return false

func _catch(harness: Harness, correct: bool) -> bool:
	if not _fish_where(harness, correct):
		return false
	var side = maxi(1, harness.screen().swimmers.fish.side)
	harness.press(KEY_LEFT if side == 1 else KEY_RIGHT)
	return harness.screen().phase == Rr2VowelPondScreen.Phase.RESOLVING

func _catch_round(harness: Harness) -> bool:
	var count = 6 if harness.screen().rules.level == Rr2VowelPondRules.PAIR_LEVEL else 3
	for ii in count:
		if not _catch(harness, true):
			return false
	return _wait(harness, func(): return harness.screen().phase != Rr2VowelPondScreen.Phase.RESOLVING)

func _point(rect: Rect2i) -> Vector2:
	return Vector2(rect.get_center())

func _in_order(played: Array, wanted: Array) -> bool:
	var found = 0
	for key in played:
		if found < wanted.size() and key == wanted[found]:
			found += 1
	return found == wanted.size()

func _requested(harness: Harness, key: String) -> bool:
	return harness.host.sound.is_playing_key(key) or harness.played.has(key)

func _shown(actors: Array) -> int:
	return actors.filter(func(actor): return actor.is_active()).size()

func _placed(actor: TlcActor, sheet_key: String, base_position: Vector2i, layer: int) -> bool:
	return actor.sheet.key == sheet_key and actor.base_position == base_position and actor.layer == layer
