extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")

const SAVE_DIRECTORY = "user://test_rr3_session/"
const CHANGE_TICKS = 5
const PACK_PATH = "res://retail/rr3.tlczip"

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: Rr3Module

	func _module() -> TlcShellModule:
		return module

func run(runner: Node) -> void:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	_test_create_and_delete(runner)
	_test_levels(runner)
	_test_stories(runner)
	_test_corrupt_file(runner)
	_test_module(runner)
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _fresh_session() -> Rr3Session:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	return Rr3Session.load_from(SAVE_DIRECTORY)

func _test_create_and_delete(runner: Node) -> void:
	var session = _fresh_session()
	runner.assert_true(session.profile_count() == 0 and not FileAccess.file_exists(session.save_path), "an RR3 first run has no profiles and writes nothing")
	runner.assert_true(session.create_profile("Amy") and session.set_active_profile("Amy") and session.save(), "an RR3 profile is created and saved")
	var zeroed = not session.all_finished("Amy") and session.level_instruction_mask("Amy") == 0 and session.second_instruction_mask("Amy") == 0
	for activity in Rr3Session.ACTIVITIES:
		zeroed = zeroed and session.level("Amy", activity) == 0 and session.round_count("Amy", activity) == 0 and not session.is_finished("Amy", activity) and session.story("Amy", activity).is_empty()
	runner.assert_true(zeroed, "a new RR3 profile starts with all progress zero")
	runner.assert_true(session.delete_profile("Amy") and session.active_profile == "" and session.save(), "the last RR3 profile can be deleted")
	runner.assert_true(Rr3Session.load_from(SAVE_DIRECTORY).profile_count() == 0, "an empty RR3 roster survives a reload")

func _test_levels(runner: Node) -> void:
	var session = _fresh_session()
	session.create_profile("Amy")
	var clamped = true
	for activity in Rr3Session.ACTIVITIES:
		session.set_round_count("Amy", activity, 3)
		clamped = clamped and session.set_level("Amy", activity, -2) == 0 and session.round_count("Amy", activity) == 3
		clamped = clamped and session.set_level("Amy", activity, 9) == Rr3Session.MAX_LEVEL and session.round_count("Amy", activity) == 0
	runner.assert_true(clamped, "RR3 levels clamp per activity and a changed level clears the round counter")
	runner.assert_true(session.set_level("Amy", "printing_press", 2) == 0 and session.level("Nobody", "ed_words") == 0, "RR3 ignores unknown activities and players")
	session.set_level("Amy", "clue_hounds", 1)
	session.set_round_count("Amy", "clue_hounds", 2)
	session.set_level_instruction_mask("Amy", 0x8001)
	session.set_second_instruction_mask("Amy", 6)
	session.save()
	var loaded = Rr3Session.load_from(SAVE_DIRECTORY)
	runner.assert_true(loaded.level("Amy", "clue_hounds") == 1 and loaded.round_count("Amy", "clue_hounds") == 2 and loaded.level("Amy", "ed_words") == 3, "RR3 levels and counters survive a reload")
	runner.assert_true(loaded.level_instruction_mask("Amy") == 0x8001 and loaded.second_instruction_mask("Amy") == 6, "RR3 instruction masks survive a reload")

func _test_stories(runner: Node) -> void:
	var session = _fresh_session()
	session.create_profile("Amy")
	session.create_profile("Ben")
	var saved_story = {"text_id": 40, "words": ["one", "two"], "picks": [1, 2]}
	for activity in Rr3Session.ACTIVITIES:
		session.set_story("Amy", activity, saved_story)
		session.set_finished("Amy", activity, true)
	saved_story.words.clear()
	session.save()
	var loaded = Rr3Session.load_from(SAVE_DIRECTORY)
	runner.assert_true(loaded.story("Amy", "sneak_peek") == {"text_id": 40, "words": ["one", "two"], "picks": [1, 2]}, "an RR3 story is copied and survives a reload with whole numbers")
	runner.assert_true(loaded.all_finished("Amy") and not loaded.all_finished("Ben") and loaded.story("Ben", "sneak_peek").is_empty(), "RR3 stories and finished flags belong to one player")
	loaded.delete_profile("Amy")
	loaded.create_profile("Amy")
	runner.assert_true(loaded.story("Amy", "sneak_peek").is_empty(), "a removed player leaves no stories to a later one")

func _test_corrupt_file(runner: Node) -> void:
	var session = _fresh_session()
	session.create_profile("Amy")
	session.save()
	var file = FileAccess.open(session.save_path, FileAccess.WRITE)
	file.store_string("{not json")
	file.close()
	var recovered = Rr3Session.load_from(SAVE_DIRECTORY)
	runner.assert_true(recovered.recovered_from_corrupt_file and recovered.profile_count() == 0 and recovered.sound_enabled(), "a corrupt RR3 save starts a fresh session")
	runner.assert_true(FileAccess.file_exists(session.save_path + TlcProfileStore.CORRUPT_SUFFIX), "the corrupt RR3 save is kept")

func _test_module(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var session = _fresh_session()
	session.create_profile("Amy")
	session.set_sound_enabled(false)
	session.save()
	var harness = Harness.new()
	harness.attach(runner, "rr3", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = Rr3Module.new()
	harness.start_module()
	var module = harness.module
	runner.assert_true(not module.back_exits_game() and harness.host.sound.player.volume_linear == 0.0 and harness.host.music_player.player.volume_linear == 0.0, "the RR3 module applies the saved sound setting and handles back itself")
	runner.assert_true(module.sign_in("Amy") and not module.words().scoop_parts(0).is_empty() and module.words().sentence_part_label("where") != "", "sign-in works and the pack tables load through the module")
	module.session.set_level("Amy", "ed_words", 2)
	module.show_main_menu()
	harness.step(CHANGE_TICKS)
	harness.press(KEY_ESCAPE)
	harness.step(2)
	var dialog = module.flow.top_screen() as TlcFormDialog
	harness.click(Vector2(dialog.hotspots.spot_rect(dialog.button_spot(Rr3QuestionDialog.YES)).get_center()))
	harness.step(2)
	runner.assert_true(harness.exit_count == 1 and Rr3Session.load_from(SAVE_DIRECTORY).level("Amy", "ed_words") == 2, "leaving from the main menu saves and asks to exit")
	harness.stop()
