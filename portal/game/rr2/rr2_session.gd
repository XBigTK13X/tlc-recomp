class_name Rr2Session
extends TlcProfileStore

const ACTIVITIES = ["word_mine", "vowel_pond", "match", "dance"]
const MIN_LEVEL = 0
const MAX_LEVEL = Rr2Assets.ACTIVITY_LEVEL_COUNT - 1
const SIGN_IN_CLEARED_FLAG = 1

static func load_from(directory: String) -> Rr2Session:
	var session = Rr2Session.new()
	session.load_directory(directory)
	return session

static func activity_name(activity: Rr2Assets.Activity) -> String:
	return ACTIVITIES[activity]

static func clamp_level(level_value: int) -> int:
	return clampi(level_value, MIN_LEVEL, MAX_LEVEL)

func sign_in(profile_name: String) -> bool:
	if not set_active_profile(profile_name):
		return false
	for activity in ACTIVITIES:
		for level_index in Rr2Assets.ACTIVITY_LEVEL_COUNT:
			profiles[profile_name].flags[activity][level_index] &= ~SIGN_IN_CLEARED_FLAG
	return true

func level(profile_name: String, activity: String) -> int:
	if not _knows(profile_name, activity):
		return MIN_LEVEL
	return profiles[profile_name].levels[activity]

func set_level(profile_name: String, activity: String, new_level: int) -> int:
	if not _knows(profile_name, activity):
		return MIN_LEVEL
	profiles[profile_name].levels[activity] = clamp_level(new_level)
	return profiles[profile_name].levels[activity]

func correct_count(profile_name: String, activity: String, level_index: int) -> int:
	return _table_value("correct", profile_name, activity, level_index)

func try_count(profile_name: String, activity: String, level_index: int) -> int:
	return _table_value("tries", profile_name, activity, level_index)

func set_score(profile_name: String, activity: String, level_index: int, correct: int, tries: int) -> void:
	_set_table_value("correct", profile_name, activity, level_index, maxi(correct, 0))
	_set_table_value("tries", profile_name, activity, level_index, maxi(tries, 0))

func activity_flags(profile_name: String, activity: String, level_index: int) -> int:
	return _table_value("flags", profile_name, activity, level_index)

func set_activity_flags(profile_name: String, activity: String, level_index: int, flags: int) -> void:
	_set_table_value("flags", profile_name, activity, level_index, flags)

func item_count(profile_name: String, activity: String, level_index: int) -> int:
	return _table_value("items", profile_name, activity, level_index)

func set_item_count(profile_name: String, activity: String, level_index: int, items: int) -> void:
	_set_table_value("items", profile_name, activity, level_index, maxi(items, 0))

func gem_count(profile_name: String, activity: String, level_index: int) -> int:
	return _table_value("gems", profile_name, activity, level_index)

func set_gem_count(profile_name: String, activity: String, level_index: int, gems: int) -> void:
	_set_table_value("gems", profile_name, activity, level_index, maxi(gems, 0))

func speech_enabled(profile_name: String) -> bool:
	return _profile_toggle(profile_name, "speech", true)

func set_speech_enabled(profile_name: String, enabled: bool) -> void:
	_set_profile_toggle(profile_name, "speech", enabled)

func sound_enabled(profile_name: String) -> bool:
	return _profile_toggle(profile_name, "sound", true)

func set_sound_enabled(profile_name: String, enabled: bool) -> void:
	_set_profile_toggle(profile_name, "sound", enabled)

func control_panel_opened_before(profile_name: String) -> bool:
	return _profile_toggle(profile_name, "control_panel_opened_before", false)

func mark_control_panel_opened(profile_name: String) -> void:
	_set_profile_toggle(profile_name, "control_panel_opened_before", true)

func _knows(profile_name: String, activity: String) -> bool:
	return has_profile(profile_name) and ACTIVITIES.has(activity)

func _knows_level(profile_name: String, activity: String, level_index: int) -> bool:
	return _knows(profile_name, activity) and level_index >= MIN_LEVEL and level_index <= MAX_LEVEL

func _table_value(table: String, profile_name: String, activity: String, level_index: int) -> int:
	if not _knows_level(profile_name, activity, level_index):
		return 0
	return profiles[profile_name][table][activity][level_index]

func _set_table_value(table: String, profile_name: String, activity: String, level_index: int, value: int) -> void:
	if _knows_level(profile_name, activity, level_index):
		profiles[profile_name][table][activity][level_index] = value

func _profile_toggle(profile_name: String, key: String, fallback: bool) -> bool:
	if not has_profile(profile_name):
		return fallback
	return profiles[profile_name][key]

func _set_profile_toggle(profile_name: String, key: String, value: bool) -> void:
	if has_profile(profile_name):
		profiles[profile_name][key] = value

func _new_profile_record() -> Dictionary:
	var record = super()
	record.merge(_activity_record({}))
	return record

func _restored_profile_record(record: Dictionary) -> Dictionary:
	var restored = super(record)
	restored.merge(_activity_record(record))
	return restored

func _activity_record(stored: Dictionary) -> Dictionary:
	var stored_levels = _stored_dictionary(stored, "levels")
	var levels = {}
	for activity in ACTIVITIES:
		levels[activity] = clamp_level(_stored_int(stored_levels.get(activity), MIN_LEVEL))
	return {
		"speech": _stored_bool(stored.get("speech"), true),
		"sound": _stored_bool(stored.get("sound"), true),
		"control_panel_opened_before": _stored_bool(stored.get("control_panel_opened_before"), false),
		"levels": levels,
		"correct": _level_table(_stored_dictionary(stored, "correct")),
		"tries": _level_table(_stored_dictionary(stored, "tries")),
		"flags": _level_table(_stored_dictionary(stored, "flags")),
		"items": _level_table(_stored_dictionary(stored, "items")),
		"gems": _level_table(_stored_dictionary(stored, "gems")),
	}

func _level_table(stored: Dictionary) -> Dictionary:
	var table = {}
	for activity in ACTIVITIES:
		var stored_values = stored.get(activity)
		var values: Array = []
		for level_index in Rr2Assets.ACTIVITY_LEVEL_COUNT:
			var present = stored_values is Array and level_index < stored_values.size()
			values.append(maxi(_stored_int(stored_values[level_index] if present else null, 0), 0))
		table[activity] = values
	return table

func _stored_dictionary(stored: Dictionary, key: String) -> Dictionary:
	var value = stored.get(key)
	return value if value is Dictionary else {}

func _stored_int(value: Variant, fallback: int) -> int:
	return int(value) if value is int or value is float else fallback

func _stored_bool(value: Variant, fallback: bool) -> bool:
	return value if value is bool else fallback
