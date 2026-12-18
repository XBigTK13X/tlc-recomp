extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const PACK_PATH = "res://retail/rr2.tlczip"
const SAVE_DIRECTORY = "user://test_rr2_match/"
const PROFILE_NAME = "Amy"
const ACTIVITY = "match"
const STEP_LIMIT = 600
const SEED = 7

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: Rr2Module

	func _module() -> TlcShellModule:
		return module

	func screen() -> Rr2MatchScreen:
		return module.flow.base_screen() as Rr2MatchScreen

func _prepare(level: int, items: int = 0, gems: int = 0, speech: bool = true, sound: bool = true) -> void:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var session = Rr2Session.load_from(SAVE_DIRECTORY)
	session.create_profile(PROFILE_NAME)
	session.mark_control_panel_opened(PROFILE_NAME)
	session.set_level(PROFILE_NAME, ACTIVITY, level)
	session.set_speech_enabled(PROFILE_NAME, speech)
	session.set_sound_enabled(PROFILE_NAME, sound)
	session.set_item_count(PROFILE_NAME, ACTIVITY, level, items)
	session.set_gem_count(PROFILE_NAME, ACTIVITY, level, gems)
	session.save()

func _launch(runner: Node, demo_heard: bool = true) -> Harness:
	var harness = Harness.new()
	harness.attach(runner, "rr2", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = Rr2Module.new()
	harness.start_module()
	harness.module.stage.random.seed = SEED
	harness.module.sign_in(PROFILE_NAME)
	if demo_heard:
		_mark_demo_heard(harness.module)
	harness.module.show_activity(ACTIVITY)
	harness.host.clock.step_ticks(1)
	return harness

func _start(runner: Node, level: int, items: int = 0, gems: int = 0, speech: bool = true, sound: bool = true, demo_heard: bool = true) -> Harness:
	_prepare(level, items, gems, speech, sound)
	var harness = _launch(runner, demo_heard)
	harness.press(KEY_ENTER)
	harness.host.clock.step_ticks(1)
	return harness

func _mark_demo_heard(module: Rr2Module) -> void:
	var level = module.level(ACTIVITY)
	var flags = module.session.activity_flags(PROFILE_NAME, ACTIVITY, level)
	module.session.set_activity_flags(PROFILE_NAME, ACTIVITY, level, flags | Rr2MatchScreen.DEMO_HEARD_FLAG)

func _wait(harness: Harness, condition: Callable) -> bool:
	return harness.step_until(condition, STEP_LIMIT) >= 0

func _playing(harness: Harness, key: String) -> bool:
	return harness.host.sound.is_playing_key(key)

func _click_card(harness: Harness, card_index: int) -> void:
	harness.click(Vector2(Rr2MatchBoard.card_rect(card_index).get_center()))

func _cards_of(harness: Harness, pair_number: int) -> Array:
	var cards = harness.screen().rules.cards
	return range(cards.size()).filter(func(card_index): return cards[card_index].pair == pair_number)

func _miss_cards(harness: Harness) -> Array:
	return [_cards_of(harness, 0)[0], _cards_of(harness, 1)[0]]

func _find_pairs(harness: Harness, count: int) -> void:
	for pair_number in count:
		for card_index in _cards_of(harness, pair_number):
			_click_card(harness, card_index)

func _clear_board(harness: Harness) -> void:
	_find_pairs(harness, Rr2MatchRules.PAIR_COUNT)
	harness.press(KEY_LEFT)
	harness.press(KEY_ENTER)

func _shown(actors: Array) -> int:
	return actors.filter(func(actor): return actor.is_active()).size()

func _placed(actor: TlcActor, sheet_key: String, base_position: Vector2i, layer: int) -> bool:
	return actor.sheet.key == sheet_key and actor.base_position == base_position and actor.layer == layer
