extends RefCounted

const RETAIL_PACK_PATH = "res://retail/rrs.tlczip"
const ASSETS_SCRIPT = "res://game/rrs/rrs_assets.gd"
const KEY_PATTERN = "^[A-Z0-9]+:[0-9]+$"
const TABLE_PREFIX = "TABLE_"
const SOUND_NAME_SUFFIXES = ["_SOUND", "_SOUNDS"]
const COMPOSITION_ENTRY = "data/compositions.json"
const TEXT_ENTRY = "data/texts.json"
const KIND_COMPOSITIONS = "composition"
const KIND_TEXTS = "text"
const KIND_CURSORS = "cursor"
const KIND_MOVIES = "movie"
const MISSING_RESOURCE_ID = 99999
const RENAMED_CONSTANT = "SIGN_IN_TALL_PART_SHEET"

var _key_expression = RegEx.create_from_string(KEY_PATTERN)
var _composition_keys: Array = []
var _text_keys: Array = []

func run(runner: Node) -> void:
	if not FileAccess.file_exists(RETAIL_PACK_PATH):
		print("SKIP: no retail pack at " + RETAIL_PACK_PATH)
		return
	var pack = TlcPack.open_path(RETAIL_PACK_PATH)
	_composition_keys = JSON.parse_string(pack.read_entry(COMPOSITION_ENTRY).get_string_from_utf8()).keys()
	_text_keys = JSON.parse_string(pack.read_entry(TEXT_ENTRY).get_string_from_utf8()).keys()
	var constants: Dictionary = load(ASSETS_SCRIPT).get_script_constant_map()
	var problems = missing_keys(pack, constants)
	runner.assert_true(problems.is_empty(), "every RrsAssets key constant resolves in the pack " + str(problems))
	var renamed = constants.duplicate(true)
	renamed[RENAMED_CONSTANT] = "SIGNIN:" + str(MISSING_RESOURCE_ID)
	var renamed_problems = missing_keys(pack, renamed)
	runner.assert_true(renamed_problems.size() == 1 and renamed_problems[0].begins_with(RENAMED_CONSTANT), "a renamed RRS constant fails with its name " + str(renamed_problems))
	var table_problems = missing_tables(pack, constants)
	runner.assert_true(table_problems.is_empty(), "every RrsAssets table and UI string name is in the pack " + str(table_problems))
	pack.close()

func missing_keys(pack: TlcPack, constants: Dictionary) -> Array:
	var problems: Array = []
	var names = constants.keys()
	names.sort()
	for constant_name in names:
		var kind = expected_kind(constant_name)
		for key in _collect_keys(kind, constants[constant_name]):
			if not _resolves(pack, kind, key):
				problems.append(constant_name + " " + key + " is not a pack " + kind + " entry")
	return problems

func expected_kind(constant_name: String) -> String:
	if constant_name.ends_with("_BACKGROUND") or constant_name.ends_with("_BACKGROUNDS"):
		return TlcPack.KIND_BACKGROUNDS
	if constant_name.ends_with("_PALETTE") or constant_name.ends_with("_PALETTES"):
		return TlcPack.KIND_PALETTES
	if constant_name.ends_with("_COMPOSITION") or constant_name.ends_with("_COMPOSITIONS"):
		return KIND_COMPOSITIONS
	if constant_name.ends_with("_TEXT"):
		return KIND_TEXTS
	if constant_name.ends_with("_FONT"):
		return TlcPack.KIND_FONTS
	if constant_name.ends_with("_CURSOR"):
		return KIND_CURSORS
	if constant_name.ends_with("_MOVIE"):
		return KIND_MOVIES
	for suffix in SOUND_NAME_SUFFIXES:
		if constant_name.ends_with(suffix):
			return TlcPack.KIND_SOUNDS
	return TlcPack.KIND_SHEETS

func missing_tables(pack: TlcPack, constants: Dictionary) -> Array:
	var problems: Array = []
	var tables = JSON.parse_string(pack.read_entry(TlcPack.TABLES_ENTRY).get_string_from_utf8())
	for constant_name in constants:
		if constant_name.begins_with(TABLE_PREFIX) and not tables.has(constants[constant_name]):
			problems.append(constant_name)
	var strings: Dictionary = tables.get(RrsAssets.TABLE_UI_STRINGS, {})
	var expected: Array = []
	for constant_name in constants:
		if constant_name.begins_with("UI_") and constants[constant_name] is String and constants[constant_name] != RrsAssets.UI_RANK_PREFIX:
			expected.append(constants[constant_name])
	for rank_index in RrsAssets.UI_RANK_COUNT:
		expected.append(RrsAssets.ui_rank(rank_index))
	for string_name in expected:
		if not strings.has(string_name):
			problems.append(string_name)
	return problems

func _resolves(pack: TlcPack, kind: String, key: String) -> bool:
	var entry_name = key.replace(":", "/")
	match kind:
		TlcPack.KIND_PALETTES:
			return pack.has_entry(TlcPack.resource_entry(kind, key, ".pal"))
		KIND_COMPOSITIONS:
			return _composition_keys.has(key)
		KIND_TEXTS:
			return _text_keys.has(key)
		KIND_CURSORS:
			return pack.has_entry("cursors/" + entry_name + ".png")
		KIND_MOVIES:
			return pack.has_entry("movies/" + key + ".ogv")
	return pack.keys(kind).has(key)

func _collect_keys(kind: String, value: Variant) -> Array:
	var keys: Array = []
	if value is String:
		if kind == KIND_MOVIES or _key_expression.search(value) != null:
			keys.append(value)
	elif value is Array:
		for item in value:
			keys.append_array(_collect_keys(kind, item))
	return keys
