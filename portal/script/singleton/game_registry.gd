extends Node

const REGISTRY_PATH = "res://retail/registry.json"
const SUPPORTED_REGISTRY_FORMAT_VERSION = 1
const COVER_EXTENSION = ".cover"
const USER_PACK_DIRECTORY = "user://retail/"
const REQUIRED_TEXT_FIELDS = ["game_id", "title", "pack", "module"]

var _registry_path = REGISTRY_PATH
var _built_at = ""
var _entries: Array = []
var _checked_entries: Array = []
var _was_checked = false

func _ready() -> void:
	load_registry()

func registry_path() -> String:
	return _registry_path

func load_registry(path: String = REGISTRY_PATH) -> void:
	_registry_path = path
	_built_at = ""
	_entries = []
	_checked_entries = []
	_was_checked = false
	if not FileAccess.file_exists(path):
		Portal.Log.info("No game registry at " + path + ", zero games installed")
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		Portal.Log.warn("Game registry " + path + " is not a JSON object, zero games installed")
		return
	if int(parsed.get("format_version", -1)) != SUPPORTED_REGISTRY_FORMAT_VERSION:
		Portal.Log.warn("Game registry " + path + " has unsupported format_version " + str(parsed.get("format_version")) + ", zero games installed")
		return
	_built_at = str(parsed.get("built_at", ""))
	var games = parsed.get("games", [])
	if not games is Array:
		Portal.Log.warn("Game registry " + path + " has no games list")
		return
	var seen_game_ids = {}
	for raw_entry in games:
		var entry = _validated_entry(raw_entry)
		if entry.is_empty():
			continue
		if seen_game_ids.has(entry.game_id):
			Portal.Log.warn("Duplicate registry entry for " + entry.game_id + " ignored")
			continue
		seen_game_ids[entry.game_id] = true
		_entries.append(entry)

func listed_game_ids() -> Array:
	return _entries.map(func(entry): return entry.game_id)

func available_games() -> Array:
	if not _was_checked:
		_was_checked = true
		_checked_entries = _entries.filter(_is_playable)
	return _checked_entries.duplicate(true)

func game_entry(game_id: String) -> Dictionary:
	for entry in available_games():
		if entry.game_id == game_id:
			return entry
	return {}

func open_game(game_id: String) -> TlcPack:
	var entry = game_entry(game_id)
	if entry.is_empty():
		Portal.Log.error("Game " + game_id + " is not available")
		return null
	return _open_entry_pack(entry)

func cover_art(game_id: String) -> Texture2D:
	var entry = game_entry(game_id)
	if entry.is_empty():
		return null
	var cover_path = entry.pack.get_basename() + COVER_EXTENSION
	if not FileAccess.file_exists(cover_path):
		return null
	var image = Image.new()
	if image.load_jpg_from_buffer(FileAccess.get_file_as_bytes(cover_path)) != OK:
		Portal.Log.warn("Launcher cover " + cover_path + " did not load")
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func module_script(game_id: String) -> GDScript:
	var entry = game_entry(game_id)
	if entry.is_empty():
		return null
	return load(entry.module)

func _validated_entry(raw_entry: Variant) -> Dictionary:
	if not raw_entry is Dictionary:
		Portal.Log.warn("Registry entry is not an object, skipped")
		return {}
	for field_name in REQUIRED_TEXT_FIELDS:
		if not raw_entry.get(field_name) is String or str(raw_entry.get(field_name)).strip_edges() == "":
			Portal.Log.warn("Registry entry missing " + field_name + ", skipped: " + JSON.stringify(raw_entry))
			return {}
	return {
		"game_id": str(raw_entry.game_id),
		"title": str(raw_entry.title),
		"pack": str(raw_entry.pack),
		"module": str(raw_entry.module),
		"retail_version_text": str(raw_entry.get("retail_version_text", "")),
	}

func _is_playable(entry: Dictionary) -> bool:
	if not ResourceLoader.exists(entry.module):
		Portal.Log.warn("Game " + entry.game_id + " hidden: module " + entry.module + " missing")
		return false
	var pack = _open_entry_pack(entry)
	if pack == null:
		Portal.Log.warn("Game " + entry.game_id + " hidden: pack " + entry.pack + " did not open")
		return false
	var format_version = pack.format_version()
	var pack_game_id = pack.game_id()
	pack.close()
	if not TlcPack.SUPPORTED_FORMAT_VERSIONS.has(format_version):
		Portal.Log.warn("Game " + entry.game_id + " hidden: pack format_version " + str(format_version) + " is not one of " + str(TlcPack.SUPPORTED_FORMAT_VERSIONS))
		return false
	if pack_game_id != entry.game_id:
		Portal.Log.warn("Game " + entry.game_id + " hidden: pack reports game_id " + pack_game_id)
		return false
	return true

func _open_entry_pack(entry: Dictionary) -> TlcPack:
	var pack_path = entry.pack
	if OS.has_feature("android") and pack_path.begins_with("res://"):
		pack_path = _user_pack_copy(entry)
		if pack_path == "":
			return null
	return TlcPack.open_path(pack_path)

func _user_pack_copy(entry: Dictionary) -> String:
	var copy_path = USER_PACK_DIRECTORY + entry.game_id + ".tlczip"
	var stamp_path = USER_PACK_DIRECTORY + entry.game_id + ".built_at"
	var current_stamp = _built_at + " " + entry.pack
	if FileAccess.file_exists(copy_path) and FileAccess.file_exists(stamp_path) and FileAccess.get_file_as_string(stamp_path) == current_stamp:
		return copy_path
	var started_msec = Time.get_ticks_msec()
	var pack_bytes = FileAccess.get_file_as_bytes(entry.pack)
	if pack_bytes.is_empty():
		Portal.Log.error("Could not read bundled pack " + entry.pack + " (" + error_string(FileAccess.get_open_error()) + ")")
		return ""
	DirAccess.make_dir_recursive_absolute(USER_PACK_DIRECTORY)
	DirAccess.remove_absolute(stamp_path)
	var copy_file = FileAccess.open(copy_path, FileAccess.WRITE)
	if copy_file == null:
		Portal.Log.error("Could not write pack copy " + copy_path + " (" + error_string(FileAccess.get_open_error()) + ")")
		return ""
	copy_file.store_buffer(pack_bytes)
	copy_file.close()
	var stamp_file = FileAccess.open(stamp_path, FileAccess.WRITE)
	stamp_file.store_string(current_stamp)
	stamp_file.close()
	Portal.Log.info("Copied " + entry.pack + " to " + copy_path + " (" + str(pack_bytes.size()) + " bytes) in " + str(Time.get_ticks_msec() - started_msec) + " ms")
	return copy_path
