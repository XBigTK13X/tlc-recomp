extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const PACK_PATH = "res://retail/rr2.tlczip"
const SAVE_DIRECTORY = "user://test_rr2_word_mine/"
const PROFILE_NAME = "Amy"
const ACTIVITY = "word_mine"
const STEP_LIMIT = 2000
const SEED = 7

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: Rr2Module
	var played: Array = []

	func _module() -> TlcShellModule:
		return module

	func screen() -> Rr2WordMineScreen:
		return module.flow.base_screen() as Rr2WordMineScreen

	func record(key: String) -> void:
		played.append(key)

func _start(runner: Node, level: int, items: int = 0, gems: int = 0) -> Harness:
	var harness = _enter(runner, level, items, gems, true)
	harness.press(KEY_ENTER)
	harness.step()
	return harness

func _enter(runner: Node, level: int, items: int, gems: int, lessons_heard: bool, speech: bool = true) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var session = Rr2Session.load_from(SAVE_DIRECTORY)
	session.create_profile(PROFILE_NAME)
	session.mark_control_panel_opened(PROFILE_NAME)
	session.set_level(PROFILE_NAME, ACTIVITY, level)
	if lessons_heard:
		for ii in Rr2Assets.ACTIVITY_LEVEL_COUNT:
			session.set_activity_flags(PROFILE_NAME, ACTIVITY, ii, Rr2WordMineScreen.LESSON_HEARD_FLAG)
	session.set_speech_enabled(PROFILE_NAME, speech)
	session.set_item_count(PROFILE_NAME, ACTIVITY, level, items)
	session.set_gem_count(PROFILE_NAME, ACTIVITY, level, gems)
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
	return harness

func _wait(harness: Harness, condition: Callable) -> bool:
	return harness.step_until(condition, STEP_LIMIT) >= 0

func _idle(harness: Harness) -> bool:
	return _wait(harness, func(): return harness.screen().phase == Rr2WordMineScreen.Phase.IDLE and not harness.host.sound.is_playing())

func _point(rect: Rect2i) -> Vector2:
	return Vector2(rect.get_center())

func _tile_where(harness: Harness, correct: bool) -> int:
	var tiles = harness.screen().rules.current.tiles
	for ii in tiles.size():
		if tiles[ii].present and tiles[ii].correct == correct:
			return ii
	return -1

func _click_tile(harness: Harness, tile_index: int) -> void:
	harness.click(_point(Rr2Assets.WORD_MINE_TILE_RECTS[tile_index]))

func _in_order(played: Array, wanted: Array) -> bool:
	var found = 0
	for key in played:
		if found < wanted.size() and key == wanted[found]:
			found += 1
	return found == wanted.size()

func _type(harness: Harness, letters: String) -> void:
	for letter in letters:
		harness.press((KEY_A + letter.unicode_at(0) - "a".unicode_at(0)) as Key)

func _legal_ending(harness: Harness) -> String:
	var rules = harness.screen().rules
	var used = rules.current.tiles.map(func(cart): return cart.text)
	for ending in harness.module.words().legal_words(rules.current.target_index):
		if not used.has(ending) and ending.length() <= rules.current.max_letters:
			return ending
	return ""

func _answer(harness: Harness) -> bool:
	if harness.screen().rules.level == Rr2WordMineRules.TYPING_LEVEL:
		_type(harness, _legal_ending(harness))
		harness.press(KEY_ENTER)
	else:
		_click_tile(harness, _tile_where(harness, true))
	return harness.screen().phase == Rr2WordMineScreen.Phase.RESOLVING

func _answer_times(harness: Harness, count: int) -> bool:
	for ii in count:
		if not _answer(harness) or not _idle(harness):
			return false
	return true

func _requested(harness: Harness, key: String) -> bool:
	return harness.host.sound.is_playing_key(key) or harness.played.has(key)

func _shown(actors: Array) -> int:
	return actors.filter(func(actor): return actor.is_active()).size()
