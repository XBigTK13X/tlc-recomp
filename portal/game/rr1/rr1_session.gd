class_name Rr1Session
extends TlcProfileStore

const MIN_LEVEL = 1
const ACTIVITY_LEVEL_LIMITS = {"match": 6, "label": 4, "sort": 4, "train": 4}
const SORT_SPEED_COUNT = 4
const SORT_SPEED_OFF = 0
const SORT_RABBIT_PICKS = 0
const SORT_CHILD_PICKS = 1

const DEFAULT_CHOICES = {
	"speech_enabled": true,
	"sound_enabled": true,
	"sort_speed": SORT_SPEED_OFF,
	"control_panel_opened_before": false,
	"hub_greeted": false,
	"label_demo_seen": false,
}

var speech_enabled: bool:
	get:
		return _choices().speech_enabled
	set(value):
		_choices().speech_enabled = value
var sound_enabled: bool:
	get:
		return _choices().sound_enabled
	set(value):
		_choices().sound_enabled = value
var sort_speed: int:
	get:
		return _choices().sort_speed
	set(value):
		_choices().sort_speed = value
var control_panel_opened_before: bool:
	get:
		return _choices().control_panel_opened_before
	set(value):
		_choices().control_panel_opened_before = value
var hub_greeted: bool:
	get:
		return _choices().hub_greeted
	set(value):
		_choices().hub_greeted = value
var label_demo_seen: bool:
	get:
		return _choices().label_demo_seen
	set(value):
		_choices().label_demo_seen = value
var _choices_without_profile: Dictionary = DEFAULT_CHOICES.duplicate()

static func load_from(directory: String) -> Rr1Session:
	var session = Rr1Session.new()
	session.load_directory(directory)
	return session

static func clamp_level(activity: String, level: int) -> int:
	return clampi(level, MIN_LEVEL, int(ACTIVITY_LEVEL_LIMITS.get(activity, MIN_LEVEL)))

static func default_levels() -> Dictionary:
	var levels = {}
	for activity in ACTIVITY_LEVEL_LIMITS:
		levels[activity] = MIN_LEVEL
	return levels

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

func _choices() -> Dictionary:
	return profiles[active_profile] if has_profile(active_profile) else _choices_without_profile

func _new_profile_record() -> Dictionary:
	var record = super()
	record.merge(DEFAULT_CHOICES)
	record.merge({"levels": default_levels(), "sort_tutorial_pending": true, "sort_who_picks": SORT_RABBIT_PICKS, "train_tutorial_pending": true})
	return record

func _restored_profile_record(record: Dictionary) -> Dictionary:
	var stored_levels = record.get("levels", {})
	var levels = default_levels()
	if stored_levels is Dictionary:
		for activity in levels:
			levels[activity] = clamp_level(activity, int(stored_levels.get(activity, MIN_LEVEL)))
	var who_picks = clampi(int(record.get("sort_who_picks", SORT_RABBIT_PICKS)), SORT_RABBIT_PICKS, SORT_CHILD_PICKS)
	var restored = super(record)
	restored.merge({"levels": levels, "sort_tutorial_pending": bool(record.get("sort_tutorial_pending", true)), "sort_who_picks": who_picks, "train_tutorial_pending": bool(record.get("train_tutorial_pending", true))})
	for choice in DEFAULT_CHOICES:
		restored[choice] = type_convert(record.get(choice, DEFAULT_CHOICES[choice]), typeof(DEFAULT_CHOICES[choice]))
	restored.sort_speed = clampi(restored.sort_speed, SORT_SPEED_OFF, SORT_SPEED_COUNT - 1)
	return restored
