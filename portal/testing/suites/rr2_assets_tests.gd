extends RefCounted

const RETAIL_PACK_PATH = "res://retail/rr2.tlczip"
const ASSETS_SCRIPT = "res://game/rr2/rr2_assets.gd"
const KEY_PATTERN = "^[A-Z0-9_]+:[0-9]+$"
const SOUND_NAME_SUFFIXES = ["_SOUND", "_SOUNDS", "_SPEECH", "_MUSIC", "_EFFECT", "_EFFECTS"]
const MISSING_RESOURCE_ID = 1
const LETTERS = "abcdefghijklmnopqrstuvwxyz"

var _key_expression = RegEx.create_from_string(KEY_PATTERN)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(RETAIL_PACK_PATH):
		print("SKIP: no retail pack at " + RETAIL_PACK_PATH)
		return
	var pack = TlcPack.open_path(RETAIL_PACK_PATH)
	var constants: Dictionary = load(ASSETS_SCRIPT).get_script_constant_map()
	var problems = missing_keys(pack, constants)
	runner.assert_true(problems.is_empty(), "every Rr2Assets key constant resolves in the pack " + str(problems))
	var renamed = constants.duplicate(true)
	renamed["MAIN_MENU_RABBIT"] = Rr2Assets.resource_key(Rr2Assets.SHELL_SOUND_CONTAINER, MISSING_RESOURCE_ID)
	var renamed_problems = missing_keys(pack, renamed)
	runner.assert_true(renamed_problems.size() == 1 and renamed_problems[0].begins_with("MAIN_MENU_RABBIT"), "a renamed RR2 constant fails with its name " + str(renamed_problems))
	var helper_problems = missing_helper_keys(pack)
	runner.assert_true(helper_problems.is_empty(), "every Rr2Assets helper key resolves in the pack " + str(helper_problems))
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
	if constant_name.ends_with("BACKGROUND") or constant_name.ends_with("BACKGROUNDS"):
		return TlcPack.KIND_BACKGROUNDS
	if constant_name.ends_with("PALETTE") or constant_name.ends_with("PALETTES"):
		return TlcPack.KIND_PALETTES
	for suffix in SOUND_NAME_SUFFIXES:
		if constant_name.ends_with(suffix):
			return TlcPack.KIND_SOUNDS
	return TlcPack.KIND_SHEETS

func _resolves(pack: TlcPack, kind: String, key: String) -> bool:
	if kind == TlcPack.KIND_PALETTES:
		return pack.has_entry(TlcPack.palette_entry(key))
	return pack.keys(kind).has(key)

func missing_helper_keys(pack: TlcPack) -> Array:
	var problems: Array = []
	var sounds = pack.keys(TlcPack.KIND_SOUNDS)
	for letter in LETTERS:
		for variant in Rr2Assets.LETTER_SOUND_VARIANTS:
			var key = Rr2Assets.letter_sound(letter, variant)
			if not sounds.has(key):
				problems.append("letter_sound " + key)
	return problems

func _collect_keys(value: Variant) -> Array:
	var keys: Array = []
	if value is String:
		if _key_expression.search(value) != null:
			keys.append(value)
	elif value is Array:
		for item in value:
			keys.append_array(_collect_keys(item))
	return keys
