extends RefCounted

const RETAIL_PACK_PATH = "res://retail/rr3.tlczip"
const ASSETS_SCRIPT = "res://game/rr3/rr3_assets.gd"
const KEY_PATTERN = "^[A-Z0-9_]+:[A-Z0-9]+$"
const SOUND_NAME_SUFFIXES = ["_SOUND", "_SOUNDS", "_MUSIC"]
const BANK_ENTRY = "data/sound_banks.json"
const TEXT_ENTRY = "data/texts.json"
const KIND_BANKS = "sound bank"
const KIND_TEXTS = "text"
const MISSING_RESOURCE_ID = 1
const SENTENCE_PARTS = ["who_what", "did_what", "where", "when", "how", "why", "does_what", "do_what"]

var _key_expression = RegEx.create_from_string(KEY_PATTERN)
var _data_keys: Dictionary = {}

func run(runner: Node) -> void:
	if not FileAccess.file_exists(RETAIL_PACK_PATH):
		print("SKIP: no retail pack at " + RETAIL_PACK_PATH)
		return
	var pack = TlcPack.open_path(RETAIL_PACK_PATH)
	_data_keys = {KIND_BANKS: _entry_keys(pack, BANK_ENTRY), KIND_TEXTS: _entry_keys(pack, TEXT_ENTRY)}
	var constants: Dictionary = load(ASSETS_SCRIPT).get_script_constant_map()
	var problems = missing_keys(pack, constants)
	runner.assert_true(problems.is_empty(), "every Rr3Assets key constant resolves in the pack " + str(problems))
	var renamed = constants.duplicate(true)
	renamed["MAIN_MENU_ANIMATION"] = "OPENING:" + str(MISSING_RESOURCE_ID)
	var renamed_problems = missing_keys(pack, renamed)
	runner.assert_true(renamed_problems.size() == 1 and renamed_problems[0].begins_with("MAIN_MENU_ANIMATION"), "a renamed RR3 constant fails with its name " + str(renamed_problems))
	var helper_problems = missing_helper_keys(pack)
	runner.assert_true(helper_problems.is_empty(), "every Rr3Assets helper resolves in the pack " + str(helper_problems))
	pack.close()

func missing_keys(pack: TlcPack, constants: Dictionary) -> Array:
	var problems: Array = []
	var names = constants.keys()
	names.sort()
	for constant_name in names:
		var kind = expected_kind(constant_name)
		for key in _collect_keys(constants[constant_name]):
			if not _resolves(pack, kind, key):
				problems.append(constant_name + " " + key + " is not a pack " + kind + " entry")
	return problems

func expected_kind(constant_name: String) -> String:
	if constant_name.contains("FONT"):
		return TlcPack.KIND_FONTS
	if constant_name.ends_with("BACKGROUND"):
		return TlcPack.KIND_BACKGROUNDS
	if constant_name.ends_with("PALETTE") or constant_name.ends_with("PALETTES"):
		return TlcPack.KIND_PALETTES
	if constant_name.ends_with("_BANK"):
		return KIND_BANKS
	if constant_name.ends_with("_TEXT"):
		return KIND_TEXTS
	if constant_name.begins_with("SCOOP_VOICE_"):
		return TlcPack.KIND_SOUNDS
	for suffix in SOUND_NAME_SUFFIXES:
		if constant_name.ends_with(suffix):
			return TlcPack.KIND_SOUNDS
	return TlcPack.KIND_SHEETS

func missing_helper_keys(pack: TlcPack) -> Array:
	var problems: Array = []
	var sounds = pack.keys(TlcPack.KIND_SOUNDS)
	for activity in Rr3Assets.STORY_ACTIVITY_COUNT:
		for level in Rr3Assets.ACTIVITY_LEVEL_COUNT:
			for key in Rr3Assets.level_instruction_sounds(activity, level):
				if not sounds.has(key):
					problems.append("level_instruction_sounds " + key)
	for second in Rr3Assets.SECOND_INSTRUCTION_SOUNDS:
		if not second.is_empty() and not sounds.has(second):
			problems.append("SECOND_INSTRUCTION_SOUNDS " + second)
	var tables = JSON.parse_string(pack.read_entry(TlcPack.TABLES_ENTRY).get_string_from_utf8())
	var strings: Dictionary = tables.get(Rr3Assets.TABLE_UI_STRINGS, {})
	for part in SENTENCE_PARTS:
		var string_name = Rr3Assets.sentence_part_string_name(part)
		if not strings.has(string_name):
			problems.append("sentence_part_string_name " + string_name)
	return problems

func _entry_keys(pack: TlcPack, entry: String) -> Array:
	var data = JSON.parse_string(pack.read_entry(entry).get_string_from_utf8())
	return data.keys() if data is Dictionary else []

func _resolves(pack: TlcPack, kind: String, key: String) -> bool:
	if kind == TlcPack.KIND_PALETTES:
		return pack.has_entry(TlcPack.palette_entry(key))
	if _data_keys.has(kind):
		return _data_keys[kind].has(key)
	return pack.keys(kind).has(key)

func _collect_keys(value: Variant) -> Array:
	var keys: Array = []
	if value is String:
		if _key_expression.search(value) != null:
			keys.append(value)
	elif value is Array:
		for item in value:
			keys.append_array(_collect_keys(item))
	return keys
