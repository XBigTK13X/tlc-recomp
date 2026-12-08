extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")

const SAVE_DIRECTORY = "user://test_rr2_session/"
const MAIN_MENU_SCREEN = "res://game/rr2/screen/rr2_main_menu_screen.gd"
const QUIT_YES_POINT = Vector2(150, 190)
const PACK_PATH = "res://retail/rr2.tlczip"
const PLACEHOLDER_ACTIVITIES = ["dance"]

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: Rr2Module

	func _module() -> TlcShellModule:
		return module

func run(runner: Node) -> void:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	_test_first_run(runner)
	_test_create_and_delete(runner)
	_test_cap(runner)
	_test_levels(runner)
	_test_toggles_and_flags(runner)
	_test_round_trip(runner)
	_test_corrupt_file(runner)
	_test_module(runner)
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _fresh_session() -> Rr2Session:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	return Rr2Session.load_from(SAVE_DIRECTORY)

func _test_first_run(runner: Node) -> void:
	var session = _fresh_session()
	runner.assert_true(session.profile_count() == 0 and session.active_profile == "", "an RR2 first run has no profiles")
	runner.assert_true(not FileAccess.file_exists(session.save_path), "loading an RR2 session does not create the save file")

func _test_create_and_delete(runner: Node) -> void:
	var session = _fresh_session()
	runner.assert_true(session.create_profile("Zed") and session.create_profile("Amy") and session.profile_names() == ["Amy", "Zed"], "RR2 profiles are created and listed sorted")
	runner.assert_true(not session.create_profile("Amy") and not session.create_profile("") and not session.create_profile(" Amy") and not session.create_profile("Abcdefghijklmnopq"), "RR2 refuses duplicate, empty, leading-space, and 17-character names")
	runner.assert_true(session.create_profile("Abcdefghijklmnop"), "RR2 accepts a 16-character name")
	session.set_active_profile("Amy")
	runner.assert_true(session.delete_profile("Amy") and session.active_profile == "", "deleting the active RR2 profile clears it")
	for profile_name in session.profile_names():
		session.delete_profile(profile_name)
	runner.assert_true(session.profile_count() == 0 and not session.delete_profile("Zed"), "RR2 profiles delete down to zero")

func _test_cap(runner: Node) -> void:
	var session = _fresh_session()
	for ii in Rr2Session.MAX_PROFILES:
		session.create_profile(ShellTestSupport.numbered_name(ii))
	runner.assert_true(session.profile_count() == 99 and session.is_full() and not session.create_profile("Extra"), "the RR2 roster stops at 99 profiles")

func _test_levels(runner: Node) -> void:
	var session = _fresh_session()
	session.create_profile("Amy")
	for activity in Rr2Session.ACTIVITIES:
		runner.assert_true(session.level("Amy", activity) == 0, activity + " starts at level 0")
		runner.assert_true(session.set_level("Amy", activity, 3) == 3 and session.set_level("Amy", activity, 4) == 3 and session.set_level("Amy", activity, -1) == 0, activity + " levels clamp to 0..3")
	runner.assert_true(session.set_level("Amy", "unknown", 2) == 0 and session.level("Nobody", "match") == 0, "unknown activities and profiles read level 0")
	runner.assert_true(Rr2Session.activity_name(Rr2Assets.Activity.VOWEL_POND) == "vowel_pond" and Rr2Session.activity_name(Rr2Assets.Activity.DANCE) == "dance", "activity names follow the activity order")

func _test_toggles_and_flags(runner: Node) -> void:
	var session = _fresh_session()
	session.create_profile("Amy")
	session.create_profile("Bob")
	runner.assert_true(session.speech_enabled("Amy") and session.sound_enabled("Amy") and not session.control_panel_opened_before("Amy"), "a new RR2 profile has both toggles on and has not opened the panel")
	session.set_speech_enabled("Amy", false)
	session.set_sound_enabled("Amy", false)
	session.mark_control_panel_opened("Amy")
	runner.assert_true(not session.speech_enabled("Amy") and not session.sound_enabled("Amy") and session.control_panel_opened_before("Amy"), "toggles and the panel flag change")
	runner.assert_true(session.speech_enabled("Bob") and session.sound_enabled("Bob") and not session.control_panel_opened_before("Bob"), "toggles and the panel flag are per profile")
	for activity in Rr2Session.ACTIVITIES:
		for level_index in 4:
			session.set_activity_flags("Amy", activity, level_index, 3)
	session.set_activity_flags("Bob", "match", 0, 3)
	runner.assert_true(session.sign_in("Amy") and session.active_profile == "Amy", "sign-in makes the profile active")
	var cleared = Rr2Session.ACTIVITIES.all(func(activity): return range(4).all(func(level_index): return session.activity_flags("Amy", activity, level_index) == 2))
	runner.assert_true(cleared and session.activity_flags("Bob", "match", 0) == 3, "sign-in clears bit 0 of that profile's 16 flags only")
	runner.assert_true(not session.sign_in("Nobody") and session.active_profile == "Amy", "signing in an unknown name changes nothing")

func _test_round_trip(runner: Node) -> void:
	var session = _fresh_session()
	session.create_profile("Amy")
	session.sign_in("Amy")
	session.set_level("Amy", "dance", 2)
	session.set_score("Amy", "match", 1, 5, 7)
	session.set_activity_flags("Amy", "word_mine", 3, 2)
	session.set_speech_enabled("Amy", false)
	session.mark_control_panel_opened("Amy")
	runner.assert_true(session.save() and not FileAccess.file_exists(session.save_path + Rr2Session.TEMPORARY_SUFFIX), "the RR2 save replaces the file atomically")
	var loaded = Rr2Session.load_from(SAVE_DIRECTORY)
	runner.assert_true(loaded.active_profile == "Amy" and loaded.level("Amy", "dance") == 2 and loaded.correct_count("Amy", "match", 1) == 5 and loaded.try_count("Amy", "match", 1) == 7, "levels and scores survive a reload")
	runner.assert_true(loaded.activity_flags("Amy", "word_mine", 3) == 2 and not loaded.speech_enabled("Amy") and loaded.sound_enabled("Amy") and loaded.control_panel_opened_before("Amy"), "flags and toggles survive a reload")
	_write_save(JSON.stringify({"profiles": {"Amy": {"levels": {"match": 9, "dance": "two"}, "correct": {"match": [4]}, "tries": 3, "speech": {}}}}))
	var damaged = Rr2Session.load_from(SAVE_DIRECTORY)
	runner.assert_true(damaged.level("Amy", "match") == 3 and damaged.level("Amy", "dance") == 0 and damaged.correct_count("Amy", "match", 0) == 4 and damaged.try_count("Amy", "match", 0) == 0 and damaged.speech_enabled("Amy"), "out-of-range and mistyped fields are clamped or defaulted")

func _test_corrupt_file(runner: Node) -> void:
	_fresh_session()
	_write_save("{ not json")
	var session = Rr2Session.load_from(SAVE_DIRECTORY)
	runner.assert_true(session.recovered_from_corrupt_file and session.profile_count() == 0, "a corrupt RR2 save starts a fresh session")
	runner.assert_true(FileAccess.file_exists(session.save_path + Rr2Session.CORRUPT_SUFFIX), "the corrupt RR2 save is kept aside")

func _write_save(text: String) -> void:
	var file = FileAccess.open(SAVE_DIRECTORY.path_join(Rr2Session.FILE_NAME), FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _test_module(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var session = _fresh_session()
	session.create_profile("Amy")
	session.set_speech_enabled("Amy", false)
	session.save()
	var harness = Harness.new()
	harness.attach(runner, "rr2", TlcPack.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = Rr2Module.new()
	harness.start_module()
	var module = harness.module
	runner.assert_true(not module.back_exits_game() and not harness.host.sound.is_category_muted(TlcSoundChannel.Category.SPEECH), "the RR2 module starts unmuted and handles back itself")
	runner.assert_true(module.sign_in("Amy") and harness.host.sound.is_category_muted(TlcSoundChannel.Category.SPEECH) and not harness.host.sound.is_category_muted(TlcSoundChannel.Category.EFFECT), "sign-in applies the profile's toggles")
	for activity in PLACEHOLDER_ACTIVITIES:
		var before = module.flow.base_screen()
		module.show_activity(activity)
		var unchanged_before_tick = module.flow.base_screen() == before
		harness.step()
		runner.assert_true(unchanged_before_tick and module.flow.base_screen().activity == activity, activity + " opens its placeholder on the next tick")
		harness.press(KEY_ESCAPE)
		harness.step()
		runner.assert_true(harness.base_script() == MAIN_MENU_SCREEN and harness.exit_count == 0, activity + " placeholder returns to the main menu")
	runner.assert_true(module.words().family_group_count(1) == 16 and module.words().vowel_group_count(2) == 10 and module.words().match_step_count(0) == 5, "the pack tables load through the module")
	module.session.set_level("Amy", "match", 2)
	harness.press(KEY_ESCAPE)
	harness.click(QUIT_YES_POINT)
	harness.step(3)
	runner.assert_true(harness.exit_count == 1 and Rr2Session.load_from(SAVE_DIRECTORY).level("Amy", "match") == 2, "leaving from the main menu saves and asks to exit")
	harness.stop()
