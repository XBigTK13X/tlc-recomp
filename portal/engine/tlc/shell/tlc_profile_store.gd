class_name TlcProfileStore
extends RefCounted

const FILE_NAME = "profiles.json"
const TEMPORARY_SUFFIX = ".tmp"
const CORRUPT_SUFFIX = ".corrupt"
const MAX_PROFILES = 99
const MIN_NAME_LENGTH = 1
const MAX_NAME_LENGTH = 16

var save_path = ""
var profiles: Dictionary = {}
var active_profile = ""
var recovered_from_corrupt_file = false

static func is_valid_name(profile_name: String) -> bool:
	return profile_name.length() >= MIN_NAME_LENGTH and profile_name.length() <= MAX_NAME_LENGTH and not profile_name.begins_with(" ")

func load_directory(directory: String) -> void:
	save_path = directory.path_join(FILE_NAME)
	if not FileAccess.file_exists(save_path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not parsed is Dictionary or not _apply(parsed):
		_recover_from_corrupt_file()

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
	profiles[profile_name] = _new_profile_record()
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

func to_dictionary() -> Dictionary:
	var stored = {"profiles": profiles.duplicate(true), "active_profile": active_profile}
	stored.merge(_settings())
	return stored

func save() -> bool:
	if save_path == "":
		return false
	DirAccess.make_dir_recursive_absolute(save_path.get_base_dir())
	var temporary_path = save_path + TEMPORARY_SUFFIX
	var file = FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		push_error(_log_name() + ": cannot write " + temporary_path)
		return false
	file.store_string(JSON.stringify(to_dictionary(), "\t"))
	file.close()
	if DirAccess.rename_absolute(temporary_path, save_path) != OK:
		push_error(_log_name() + ": cannot replace " + save_path)
		return false
	return true

func _new_profile_record() -> Dictionary:
	return {"created_at": Time.get_datetime_string_from_system(true)}

func _restored_profile_record(record: Dictionary) -> Dictionary:
	return {"created_at": str(record.get("created_at", ""))}

func _settings() -> Dictionary:
	return {}

func _apply_settings(_stored: Dictionary) -> void:
	pass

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
		profiles[profile_name] = _restored_profile_record(record)
	active_profile = str(parsed.get("active_profile", ""))
	if not profiles.has(active_profile):
		active_profile = ""
	_apply_settings(parsed)
	return true

func _recover_from_corrupt_file() -> void:
	push_warning(_log_name() + ": " + save_path + " is unreadable, keeping a copy and starting a fresh session")
	DirAccess.copy_absolute(save_path, save_path + CORRUPT_SUFFIX)
	profiles = {}
	active_profile = ""
	_apply_settings({})
	recovered_from_corrupt_file = true
	save()

func _log_name() -> String:
	var script_name = str(get_script().get_global_name())
	return script_name if script_name != "" else "TlcProfileStore"
