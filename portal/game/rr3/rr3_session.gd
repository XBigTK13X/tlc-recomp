class_name Rr3Session
extends TlcProfileStore

const ACTIVITIES = ["whats_the_scoop", "clue_hounds", "sneak_peek", "ed_words"]
const MIN_LEVEL = 0
const MAX_LEVEL = Rr3Assets.ACTIVITY_LEVEL_COUNT - 1
const NAME_LIMIT = 15
const FIRST_PRINTABLE_CODE = 32
const LAST_PRINTABLE_CODE = 126

var _sound_enabled = true
var _voice_enabled = true

static func load_from(directory: String) -> Rr3Session:
	var session = Rr3Session.new()
	session.load_directory(directory)
	return session

static func activity_name(activity: Rr3Assets.Activity) -> String:
	return ACTIVITIES[activity]

static func clamp_level(level_value: int) -> int:
	return clampi(level_value, MIN_LEVEL, MAX_LEVEL)

static func is_valid_player_name(profile_name: String) -> bool:
	if profile_name.length() > NAME_LIMIT or profile_name.ends_with(" "):
		return false
	if not TlcSignInRoster.is_letter(profile_name.left(1)):
		return false
	for ii in profile_name.length():
		var code = profile_name.unicode_at(ii)
		if code < FIRST_PRINTABLE_CODE or code > LAST_PRINTABLE_CODE:
			return false
	return true

func has_name_ignoring_case(profile_name: String) -> bool:
	return profiles.keys().any(func(existing): return existing.nocasecmp_to(profile_name) == 0)

func create_profile(profile_name: String) -> bool:
	if not is_valid_player_name(profile_name) or has_name_ignoring_case(profile_name):
		return false
	return super(profile_name)

func level(profile_name: String, activity: String) -> int:
	return _activity_value("levels", profile_name, activity, MIN_LEVEL)

func set_level(profile_name: String, activity: String, new_level: int) -> int:
	if not _knows(profile_name, activity):
		return MIN_LEVEL
	var clamped = clamp_level(new_level)
	if clamped != profiles[profile_name].levels[activity]:
		profiles[profile_name].levels[activity] = clamped
		profiles[profile_name].rounds[activity] = 0
	return clamped

func round_count(profile_name: String, activity: String) -> int:
	return _activity_value("rounds", profile_name, activity, 0)

func set_round_count(profile_name: String, activity: String, rounds: int) -> void:
	_set_activity_value("rounds", profile_name, activity, maxi(rounds, 0))

func is_finished(profile_name: String, activity: String) -> bool:
	return _activity_value("finished", profile_name, activity, false)

func set_finished(profile_name: String, activity: String, finished: bool) -> void:
	_set_activity_value("finished", profile_name, activity, finished)

func all_finished(profile_name: String) -> bool:
	return ACTIVITIES.all(func(activity): return is_finished(profile_name, activity))

func story(profile_name: String, activity: String) -> Dictionary:
	return _activity_value("stories", profile_name, activity, {}).duplicate(true)

func set_story(profile_name: String, activity: String, saved_story: Dictionary) -> void:
	_set_activity_value("stories", profile_name, activity, saved_story.duplicate(true))

func level_instruction_mask(profile_name: String) -> int:
	return profiles[profile_name].level_instructions if has_profile(profile_name) else 0

func set_level_instruction_mask(profile_name: String, mask: int) -> void:
	if has_profile(profile_name):
		profiles[profile_name].level_instructions = mask

func second_instruction_mask(profile_name: String) -> int:
	return profiles[profile_name].second_instructions if has_profile(profile_name) else 0

func set_second_instruction_mask(profile_name: String, mask: int) -> void:
	if has_profile(profile_name):
		profiles[profile_name].second_instructions = mask

func sound_enabled() -> bool:
	return _sound_enabled

func set_sound_enabled(enabled: bool) -> void:
	_sound_enabled = enabled

func voice_enabled() -> bool:
	return _voice_enabled

func set_voice_enabled(enabled: bool) -> void:
	_voice_enabled = enabled

func _settings() -> Dictionary:
	return {"sound_enabled": _sound_enabled, "voice_enabled": _voice_enabled}

func _apply_settings(stored: Dictionary) -> void:
	_sound_enabled = _stored_bool(stored.get("sound_enabled"), true)
	_voice_enabled = _stored_bool(stored.get("voice_enabled"), true)

func _knows(profile_name: String, activity: String) -> bool:
	return has_profile(profile_name) and ACTIVITIES.has(activity)

func _activity_value(table: String, profile_name: String, activity: String, fallback: Variant) -> Variant:
	return profiles[profile_name][table][activity] if _knows(profile_name, activity) else fallback

func _set_activity_value(table: String, profile_name: String, activity: String, value: Variant) -> void:
	if _knows(profile_name, activity):
		profiles[profile_name][table][activity] = value

func _new_profile_record() -> Dictionary:
	var record = super()
	record.merge(_progress_record({}))
	return record

func _restored_profile_record(record: Dictionary) -> Dictionary:
	var restored = super(record)
	restored.merge(_progress_record(record))
	return restored

func _progress_record(stored: Dictionary) -> Dictionary:
	var stored_levels = _stored_dictionary(stored, "levels")
	var stored_rounds = _stored_dictionary(stored, "rounds")
	var stored_finished = _stored_dictionary(stored, "finished")
	var stored_stories = _stored_dictionary(stored, "stories")
	var record = {
		"levels": {},
		"rounds": {},
		"finished": {},
		"stories": {},
		"level_instructions": _stored_count(stored.get("level_instructions")),
		"second_instructions": _stored_count(stored.get("second_instructions")),
	}
	for activity in ACTIVITIES:
		record.levels[activity] = clamp_level(_stored_count(stored_levels.get(activity)))
		record.rounds[activity] = _stored_count(stored_rounds.get(activity))
		record.finished[activity] = _stored_bool(stored_finished.get(activity), false)
		record.stories[activity] = _with_whole_numbers(_stored_dictionary(stored_stories, activity))
	return record

func _with_whole_numbers(value: Variant) -> Variant:
	if value is float and value == floorf(value):
		return int(value)
	if value is Array:
		return value.map(_with_whole_numbers)
	if value is Dictionary:
		var converted = {}
		for key in value:
			converted[key] = _with_whole_numbers(value[key])
		return converted
	return value

func _stored_dictionary(stored: Dictionary, key: String) -> Dictionary:
	var value = stored.get(key)
	return value if value is Dictionary else {}

func _stored_count(value: Variant) -> int:
	return maxi(int(value), 0) if value is int or value is float else 0

func _stored_bool(value: Variant, fallback: bool) -> bool:
	return value if value is bool else fallback
