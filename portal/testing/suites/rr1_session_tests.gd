extends RefCounted

const SAVE_DIRECTORY = "user://test_rr1_session/"

func run(runner: Node) -> void:
	_clear_directory()
	_test_first_run(runner)
	_test_create_and_delete(runner)
	_test_cap(runner)
	_test_levels(runner)
	_test_round_trip(runner)
	_test_choices_per_profile(runner)
	_test_corrupt_file(runner)
	_clear_directory()

func _test_first_run(runner: Node) -> void:
	_clear_directory()
	var session = Rr1Session.load_from(SAVE_DIRECTORY)
	runner.assert_true(session.profile_count() == 0 and session.active_profile == "" and session.speech_enabled and session.sound_enabled and session.is_sort_speed_off() and not session.control_panel_opened_before, "a first run starts with an empty session and default toggles")
	runner.assert_true(not FileAccess.file_exists(session.save_path), "loading does not create the save file")

func _test_create_and_delete(runner: Node) -> void:
	_clear_directory()
	var session = Rr1Session.load_from(SAVE_DIRECTORY)
	runner.assert_true(session.create_profile("Zed") and session.create_profile("Amy") and session.create_profile("Bob"), "profiles are created")
	runner.assert_true(session.profile_names() == ["Amy", "Bob", "Zed"], "profile names list in sorted order")
	runner.assert_true(not session.create_profile("Amy"), "a duplicate name is refused")
	runner.assert_true(not session.create_profile("") and not session.create_profile("Abcdefghijklmnopq") and not session.create_profile(" Amy"), "empty, 17-character, and leading-space names are refused")
	runner.assert_true(session.create_profile("Abcdefghijklmnop"), "a 16-character name is accepted")
	session.set_active_profile("Bob")
	runner.assert_true(session.delete_profile("Bob") and session.active_profile == "", "deleting the active profile clears it")
	for profile_name in session.profile_names():
		session.delete_profile(profile_name)
	runner.assert_true(session.profile_count() == 0 and not session.delete_profile("Amy"), "profiles delete down to zero")

func _test_cap(runner: Node) -> void:
	_clear_directory()
	var session = Rr1Session.load_from(SAVE_DIRECTORY)
	for ii in Rr1Session.MAX_PROFILES:
		session.create_profile(_numbered_name(ii))
	runner.assert_true(session.profile_count() == Rr1Session.MAX_PROFILES and session.is_full(), "the roster holds 99 profiles")
	runner.assert_true(not session.create_profile("Extra"), "a 100th profile is refused")
	session.delete_profile(_numbered_name(0))
	runner.assert_true(session.create_profile("Extra"), "deleting one makes room again")

func _test_levels(runner: Node) -> void:
	_clear_directory()
	var session = Rr1Session.load_from(SAVE_DIRECTORY)
	session.create_profile("Amy")
	runner.assert_true(session.level("Amy", "match") == 1 and session.level("Amy", "train") == 1, "new profiles start at level 1")
	runner.assert_true(session.set_level("Amy", "match", 6) == 6 and session.set_level("Amy", "match", 7) == 6 and session.set_level("Amy", "match", 0) == 1, "Match levels clamp to 1..6")
	var others_clamped = true
	for activity in ["label", "sort", "train"]:
		others_clamped = others_clamped and session.set_level("Amy", activity, 5) == 4 and session.set_level("Amy", activity, -2) == 1 and session.set_level("Amy", activity, 3) == 3
	runner.assert_true(others_clamped, "Label, Sort, and Train levels clamp to 1..4")

func _test_round_trip(runner: Node) -> void:
	_clear_directory()
	var session = Rr1Session.load_from(SAVE_DIRECTORY)
	session.create_profile("Amy")
	session.set_level("Amy", "label", 4)
	session.set_active_profile("Amy")
	session.speech_enabled = false
	session.sort_speed = 3
	session.control_panel_opened_before = true
	runner.assert_true(session.save(), "the session saves")
	runner.assert_true(not FileAccess.file_exists(session.save_path + Rr1Session.TEMPORARY_SUFFIX), "the temporary file is renamed into place")
	var loaded = Rr1Session.load_from(SAVE_DIRECTORY)
	runner.assert_true(loaded.profile_names() == ["Amy"] and loaded.level("Amy", "label") == 4 and loaded.active_profile == "Amy" and not loaded.speech_enabled and loaded.sound_enabled and loaded.sort_speed == 3 and loaded.control_panel_opened_before, "a saved session loads back unchanged")
	var stored = JSON.parse_string(FileAccess.get_file_as_string(session.save_path))
	runner.assert_true(stored is Dictionary and stored.profiles.Amy.levels.keys().size() == 4 and stored.profiles.Amy.has("created_at"), "the file stores per-activity levels and a creation time")

func _test_choices_per_profile(runner: Node) -> void:
	_clear_directory()
	var session = Rr1Session.load_from(SAVE_DIRECTORY)
	session.create_profile("Amy")
	session.create_profile("Bob")
	session.set_active_profile("Amy")
	var changed = {"speech_enabled": false, "sound_enabled": false, "sort_speed": 2, "control_panel_opened_before": true, "hub_greeted": true, "label_demo_seen": true}
	for choice in changed:
		session.set(choice, changed[choice])
	session.save()
	var loaded = Rr1Session.load_from(SAVE_DIRECTORY)
	var kept = changed.keys().filter(func(choice): return loaded.get(choice) != changed[choice])
	loaded.set_active_profile("Bob")
	var shared = changed.keys().filter(func(choice): return loaded.get(choice) != Rr1Session.DEFAULT_CHOICES[choice])
	runner.assert_true(kept.is_empty() and shared.is_empty(), "a second child keeps the defaults when the first one changes the toggles, lost " + str(kept) + " shared " + str(shared))

func _test_corrupt_file(runner: Node) -> void:
	_clear_directory()
	DirAccess.make_dir_recursive_absolute(SAVE_DIRECTORY)
	var path = SAVE_DIRECTORY.path_join(Rr1Session.FILE_NAME)
	var file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{ not json")
	file.close()
	var session = Rr1Session.load_from(SAVE_DIRECTORY)
	runner.assert_true(session.recovered_from_corrupt_file and session.profile_count() == 0, "a corrupt file gives a fresh session")
	runner.assert_true(FileAccess.get_file_as_string(path + Rr1Session.CORRUPT_SUFFIX) == "{ not json", "the corrupt file is kept as a backup")
	runner.assert_true(JSON.parse_string(FileAccess.get_file_as_string(path)) is Dictionary, "the fresh session is written over the corrupt file")
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"profiles": {"Amy": {"levels": {"match": 9, "sort": 0}}, " Bad": {}, "Abcdefghijklmnopqrs": {}}, "active_profile": "Nobody"}))
	file.close()
	session = Rr1Session.load_from(SAVE_DIRECTORY)
	runner.assert_true(not session.recovered_from_corrupt_file and session.profile_names() == ["Amy"] and session.level("Amy", "match") == 6 and session.level("Amy", "sort") == 1 and session.active_profile == "", "invalid entries are dropped and stored levels are clamped")

static func _numbered_name(index: int) -> String:
	return "Player " + char(65 + index / 26) + char(65 + index % 26)

static func _clear_directory() -> void:
	if not DirAccess.dir_exists_absolute(SAVE_DIRECTORY):
		return
	for file_name in DirAccess.get_files_at(SAVE_DIRECTORY):
		DirAccess.remove_absolute(SAVE_DIRECTORY.path_join(file_name))
