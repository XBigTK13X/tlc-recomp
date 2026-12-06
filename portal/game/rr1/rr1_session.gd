class_name Rr1Session
extends RefCounted

const FILE_NAME = "profiles.json"
const TEMPORARY_SUFFIX = ".tmp"
const CORRUPT_SUFFIX = ".corrupt"
const MAX_PROFILES = 99
const MIN_NAME_LENGTH = 1
const MAX_NAME_LENGTH = 16
const MIN_LEVEL = 1
const ACTIVITY_LEVEL_LIMITS = {"match": 6, "label": 4, "sort": 4, "train": 4}
const SORT_SPEED_COUNT = 4
const SORT_SPEED_OFF = 0
const SORT_RABBIT_PICKS = 0
const SORT_CHILD_PICKS = 1

var save_path = ""
var profiles: Dictionary = {}
var active_profile = ""
var speech_enabled = true
var sound_enabled = true
var sort_speed = SORT_SPEED_OFF
var control_panel_opened_before = false
var recovered_from_corrupt_file = false

static func load_from(directory: String) -> Rr1Session:
	var session = Rr1Session.new()
	session.save_path = directory.path_join(FILE_NAME)
	if not FileAccess.file_exists(session.save_path):
		return session
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(session.save_path))
	if not parsed is Dictionary or not session._apply(parsed):
		session._recover_from_corrupt_file()
	return session

static func is_valid_name(profile_name: String) -> bool:
	return profile_name.length() >= MIN_NAME_LENGTH and profile_name.length() <= MAX_NAME_LENGTH and not profile_name.begins_with(" ")

static func clamp_level(activity: String, level: int) -> int:
	return clampi(level, MIN_LEVEL, int(ACTIVITY_LEVEL_LIMITS.get(activity, MIN_LEVEL)))

static func default_levels() -> Dictionary:
	var levels = {}
	for activity in ACTIVITY_LEVEL_LIMITS:
		levels[activity] = MIN_LEVEL
	return levels

func profile_names() -> Array:
	var names = profiles.keys()
	names.sort()
	return names

func profile_count() -> int:
	return profiles.size()

func is_full() -> bool:
	return profiles.size() >= MAX_PROFILES

func has_profile(profile_name: String) -> bool:
	return profiles.has(profile_name)

func create_profile(profile_name: String) -> bool:
	if not is_valid_name(profile_name) or is_full() or has_profile(profile_name):
		return false
	profiles[profile_name] = {"levels": default_levels(), "created_at": Time.get_datetime_string_from_system(true), "sort_tutorial_pending": true, "sort_who_picks": SORT_RABBIT_PICKS, "train_tutorial_pending": true}
	return true

func delete_profile(profile_name: String) -> bool:
	if not profiles.erase(profile_name):
		return false
	if active_profile == profile_name:
		active_profile = ""
	return true

func set_active_profile(profile_name: String) -> bool:
	if not has_profile(profile_name):
		return false
	active_profile = profile_name
	return true

func level(profile_name: String, activity: String) -> int:
	if not has_profile(profile_name):
		return MIN_LEVEL
	return clamp_level(activity, int(profiles[profile_name].levels.get(activity, MIN_LEVEL)))

func set_level(profile_name: String, activity: String, new_level: int) -> int:
	if not has_profile(profile_name) or not ACTIVITY_LEVEL_LIMITS.has(activity):
		return MIN_LEVEL
	var clamped = clamp_level(activity, new_level)
	profiles[profile_name].levels[activity] = clamped
	return clamped

func is_sort_speed_off() -> bool:
	return sort_speed == SORT_SPEED_OFF

func advance_sort_speed() -> int:
	sort_speed = (sort_speed + 1) % SORT_SPEED_COUNT
	return sort_speed

func sort_tutorial_pending() -> bool:
	if not has_profile(active_profile):
		return false
	return bool(profiles[active_profile].get("sort_tutorial_pending", true))

func set_sort_tutorial_pending(pending: bool) -> void:
	if has_profile(active_profile):
		profiles[active_profile]["sort_tutorial_pending"] = pending

func train_tutorial_pending() -> bool:
	if not has_profile(active_profile):
		return false
	return bool(profiles[active_profile].get("train_tutorial_pending", true))

func set_train_tutorial_pending(pending: bool) -> void:
	if has_profile(active_profile):
		profiles[active_profile]["train_tutorial_pending"] = pending

func sort_who_picks() -> int:
	if not has_profile(active_profile):
		return SORT_RABBIT_PICKS
	return clampi(int(profiles[active_profile].get("sort_who_picks", SORT_RABBIT_PICKS)), SORT_RABBIT_PICKS, SORT_CHILD_PICKS)

func set_sort_who_picks(value: int) -> void:
	if has_profile(active_profile):
		profiles[active_profile]["sort_who_picks"] = clampi(value, SORT_RABBIT_PICKS, SORT_CHILD_PICKS)

func to_dictionary() -> Dictionary:
	return {
		"profiles": profiles.duplicate(true),
		"active_profile": active_profile,
		"speech_enabled": speech_enabled,
		"sound_enabled": sound_enabled,
		"sort_speed": sort_speed,
		"control_panel_opened_before": control_panel_opened_before,
	}

func save() -> bool:
	if save_path == "":
		return false
	DirAccess.make_dir_recursive_absolute(save_path.get_base_dir())
	var temporary_path = save_path + TEMPORARY_SUFFIX
	var file = FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		push_error("Rr1Session: cannot write " + temporary_path)
		return false
	file.store_string(JSON.stringify(to_dictionary(), "\t"))
	file.close()
	if DirAccess.rename_absolute(temporary_path, save_path) != OK:
		push_error("Rr1Session: cannot replace " + save_path)
		return false
	return true

func _apply(parsed: Dictionary) -> bool:
	var stored_profiles = parsed.get("profiles", {})
	if not stored_profiles is Dictionary:
		return false
	for profile_name in stored_profiles:
		if profiles.size() >= MAX_PROFILES:
			break
		var record = stored_profiles[profile_name]
		if not profile_name is String or not is_valid_name(profile_name) or not record is Dictionary:
			continue
		var stored_levels = record.get("levels", {})
		var levels = default_levels()
		if stored_levels is Dictionary:
			for activity in levels:
				levels[activity] = clamp_level(activity, int(stored_levels.get(activity, MIN_LEVEL)))
		var who_picks = clampi(int(record.get("sort_who_picks", SORT_RABBIT_PICKS)), SORT_RABBIT_PICKS, SORT_CHILD_PICKS)
		profiles[profile_name] = {"levels": levels, "created_at": str(record.get("created_at", "")), "sort_tutorial_pending": bool(record.get("sort_tutorial_pending", true)), "sort_who_picks": who_picks, "train_tutorial_pending": bool(record.get("train_tutorial_pending", true))}
	active_profile = str(parsed.get("active_profile", ""))
	if not profiles.has(active_profile):
		active_profile = ""
	speech_enabled = bool(parsed.get("speech_enabled", true))
	sound_enabled = bool(parsed.get("sound_enabled", true))
	sort_speed = clampi(int(parsed.get("sort_speed", SORT_SPEED_OFF)), SORT_SPEED_OFF, SORT_SPEED_COUNT - 1)
	control_panel_opened_before = bool(parsed.get("control_panel_opened_before", false))
	return true

func _recover_from_corrupt_file() -> void:
	push_warning("Rr1Session: " + save_path + " is unreadable, keeping a copy and starting a fresh session")
	DirAccess.copy_absolute(save_path, save_path + CORRUPT_SUFFIX)
	profiles = {}
	active_profile = ""
	speech_enabled = true
	sound_enabled = true
	sort_speed = SORT_SPEED_OFF
	control_panel_opened_before = false
	recovered_from_corrupt_file = true
	save()
