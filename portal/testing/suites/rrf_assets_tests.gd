extends RefCounted

const RETAIL_PACK_PATH = "res://retail/rrf.tlczip"
const ASSETS_SCRIPT = "res://game/rrf/rrf_assets.gd"
const TEXT_ENTRY = "data/texts.json"
const TRACK_ENTRY = "data/tracks.json"
const KIND_TEXTS = "text"
const KIND_TRACKS = "track"
const KIND_MOVIES = "movie"
const KIND_TABLES = "table"
const KIND_UI_STRINGS = "ui string"
const KIND_FIELDS = "table field"
const FIELD_MARKER = "_FIELD_"
const SUFFIX_KINDS = {
	"BACKGROUND": TlcPack.KIND_BACKGROUNDS,
	"BACKGROUNDS": TlcPack.KIND_BACKGROUNDS,
	"PALETTE": TlcPack.KIND_PALETTES,
	"PALETTES": TlcPack.KIND_PALETTES,
	"_FONT": TlcPack.KIND_FONTS,
	"_TEXT": KIND_TEXTS,
	"_TRACK": KIND_TRACKS,
	"_MOVIE": KIND_MOVIES,
	"_MOVIES": KIND_MOVIES,
	"_SOUND": TlcPack.KIND_SOUNDS,
	"_SOUNDS": TlcPack.KIND_SOUNDS,
	"_MUSIC": TlcPack.KIND_SOUNDS,
	"_SHEET": TlcPack.KIND_SHEETS,
	"_SHEETS": TlcPack.KIND_SHEETS,
}
const UNKEYED_CONSTANTS = ["MOVIE_EXTENSION", "CURSOR_DIRECTORY", "AMBIENT_POINTER_NONE", "AMBIENT_POINTER_FIRST_CEL", "TREEHOUSE_ACTIVITIES", "STORE_ACTIVITIES", "WORKSHOP_ACTIVITIES", "STUDIO_ACTIVITIES"]
const MISSING_RESOURCE_ID = "99999"
const RENAMED_CONSTANT = "HUB_MOUSE_SHEET"

var _texts: Dictionary = {}
var _tracks: Dictionary = {}

func run(runner: Node) -> void:
	if not FileAccess.file_exists(RETAIL_PACK_PATH):
		print("SKIP: no retail pack at " + RETAIL_PACK_PATH)
		return
	var pack = TlcPack.open_path(RETAIL_PACK_PATH)
	_texts = _read_dictionary(pack, TEXT_ENTRY)
	_tracks = _read_dictionary(pack, TRACK_ENTRY)
	var constants: Dictionary = load(ASSETS_SCRIPT).get_script_constant_map()
	var problems = missing_keys(pack, constants)
	runner.assert_true(problems.is_empty(), "every RrfAssets key constant resolves in the pack " + str(problems))
	var renamed = constants.duplicate(true)
	renamed[RENAMED_CONSTANT] = MISSING_RESOURCE_ID
	var renamed_problems = missing_keys(pack, renamed)
	runner.assert_true(renamed_problems.size() == 1 and renamed_problems[0].begins_with(RENAMED_CONSTANT), "a renamed RRF constant fails with its name " + str(renamed_problems))
	var cursor_problems = missing_cursors(pack)
	runner.assert_true(cursor_problems.is_empty(), "every RrfAssets cursor number is in the pack " + str(cursor_problems))
	pack.close()

func missing_keys(pack: TlcPack, constants: Dictionary) -> Array:
	var problems: Array = []
	var names = constants.keys()
	names.sort()
	for constant_name in names:
		if UNKEYED_CONSTANTS.has(constant_name):
			continue
		var kind = expected_kind(constant_name)
		for key in _collect_strings(constants[constant_name]):
			if kind.is_empty():
				problems.append(constant_name + " has no recognized name suffix")
			elif kind == KIND_FIELDS:
				var table_name = constant_name.get_slice(FIELD_MARKER, 0).to_lower()
				if not pack.tables().get(table_name, {}).has(key):
					problems.append(constant_name + " " + key + " is not a " + table_name + " table field")
			elif not _resolves(pack, kind, key):
				problems.append(constant_name + " " + key + " is not a pack " + kind + " entry")
	return problems

func expected_kind(constant_name: String) -> String:
	if constant_name.begins_with("TABLE_"):
		return KIND_TABLES
	if constant_name.contains(FIELD_MARKER):
		return KIND_FIELDS
	if constant_name.begins_with("UI_"):
		return KIND_UI_STRINGS
	for suffix in SUFFIX_KINDS:
		if constant_name.ends_with(suffix):
			return SUFFIX_KINDS[suffix]
	return ""

func missing_cursors(pack: TlcPack) -> Array:
	var problems: Array = []
	for cursor_number in range(RrfAssets.CURSOR_NUMBER_FIRST, RrfAssets.CURSOR_NUMBER_LAST + 1):
		var entry = "cursors/" + RrfAssets.cursor_key(cursor_number) + ".png"
		if not pack.has_entry(entry):
			problems.append(entry)
	return problems

func _resolves(pack: TlcPack, kind: String, key: String) -> bool:
	if kind == KIND_TABLES:
		return pack.tables().has(key)
	if kind == KIND_UI_STRINGS:
		return pack.tables().get(RrfAssets.TABLE_UI_STRINGS, {}).has(key)
	if kind == KIND_TEXTS:
		return _texts.has(key)
	if kind == KIND_TRACKS:
		return _tracks.has(key)
	if kind == KIND_MOVIES:
		return pack.has_entry(RrfAssets.movie_entry(key))
	return pack.keys(kind).has(key)

func _read_dictionary(pack: TlcPack, entry: String) -> Dictionary:
	var parsed = JSON.parse_string(pack.read_entry(entry).get_string_from_utf8())
	return parsed if parsed is Dictionary else {}

func _collect_strings(value: Variant) -> Array:
	var strings: Array = []
	if value is String:
		strings.append(value)
	elif value is Array:
		for item in value:
			strings.append_array(_collect_strings(item))
	return strings
