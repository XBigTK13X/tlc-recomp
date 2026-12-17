extends RefCounted

const RETAIL_PACK_PATH = "res://retail/rrk.tlczip"
const ASSETS_SCRIPT = "res://game/rrk/rrk_assets.gd"
const KEY_PATTERN = "^[A-Za-z0-9_]+:[0-9]+$"
const SOUND_NAME_SUFFIXES = ["_SOUND", "_SOUNDS", "_MUSIC"]
const TEXT_ENTRY = "data/texts.json"
const KIND_TEXTS = "text"
const MISSING_RESOURCE_ID = 99999
const RENAMED_CONSTANT = "INTRO_LOGO"

var _key_expression = RegEx.create_from_string(KEY_PATTERN)
var _text_keys: Array = []

func run(runner: Node) -> void:
	if not FileAccess.file_exists(RETAIL_PACK_PATH):
		print("SKIP: no retail pack at " + RETAIL_PACK_PATH)
		return
	var pack = TlcPack.open_path(RETAIL_PACK_PATH)
	var texts = JSON.parse_string(pack.read_entry(TEXT_ENTRY).get_string_from_utf8())
	_text_keys = texts.keys() if texts is Dictionary else []
	var constants: Dictionary = load(ASSETS_SCRIPT).get_script_constant_map()
	var problems = missing_keys(pack, constants)
	runner.assert_true(problems.is_empty(), "every RrkAssets key constant resolves in the pack " + str(problems))
	var renamed = constants.duplicate(true)
	renamed[RENAMED_CONSTANT] = "Intro:" + str(MISSING_RESOURCE_ID)
	var renamed_problems = missing_keys(pack, renamed)
	runner.assert_true(renamed_problems.size() == 1 and renamed_problems[0].begins_with(RENAMED_CONSTANT), "a renamed RRK constant fails with its name " + str(renamed_problems))
	var helper_problems = missing_helper_keys(pack)
	runner.assert_true(helper_problems.is_empty(), "every RrkAssets helper resolves in the pack " + str(helper_problems))
	var table_problems = missing_tables(pack)
	runner.assert_true(table_problems.is_empty(), "every RrkAssets table name is in the pack " + str(table_problems))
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
			if kind == TlcPack.KIND_BACKGROUNDS and not pack.has_entry(palette_entry(key)):
				problems.append(constant_name + " " + key + " has no palette")
	return problems

func expected_kind(constant_name: String) -> String:
	if constant_name.ends_with("BACKGROUND") or constant_name.ends_with("BACKGROUNDS"):
		return TlcPack.KIND_BACKGROUNDS
	if constant_name.ends_with("PALETTE") or constant_name.ends_with("PALETTES"):
		return TlcPack.KIND_PALETTES
	if constant_name.ends_with("_TEXT"):
		return KIND_TEXTS
	for suffix in SOUND_NAME_SUFFIXES:
		if constant_name.ends_with(suffix):
			return TlcPack.KIND_SOUNDS
	return TlcPack.KIND_SHEETS

func missing_helper_keys(pack: TlcPack) -> Array:
	var problems: Array = []
	var sounds = pack.keys(TlcPack.KIND_SOUNDS)
	var sheets = pack.keys(TlcPack.KIND_SHEETS)
	var backgrounds = pack.keys(TlcPack.KIND_BACKGROUNDS)
	var checks: Array = []
	for path_number in range(1, RrkAssets.PATH_COUNT + 1):
		checks.append(["trail_background", backgrounds, RrkAssets.trail_background(path_number)])
		checks.append(["gateway_background", backgrounds, RrkAssets.gateway_background(path_number)])
		checks.append(["trail_sheet", sheets, RrkAssets.trail_sheet(path_number)])
		checks.append(["trail_music", sounds, RrkAssets.trail_music(path_number)])
		checks.append(["gateway_music", sounds, RrkAssets.gateway_music(path_number)])
	for index in range(RrkAssets.CAMPSITE_SUPPLY_STAGE_LAST - RrkAssets.CAMPSITE_SUPPLY_STAGE_FIRST + 1):
		checks.append(["campsite_supply_stage", sheets, RrkAssets.campsite_supply_stage(index)])
	for index in RrkAssets.CAMP_COMMON_STORY_SOUND_COUNT:
		checks.append(["lenny_story_sound", sounds, RrkAssets.lenny_story_sound(index)])
	for index in RrkAssets.CAMP_COMMON_TRIVIA_SOUND_COUNT:
		checks.append(["lenny_trivia_sound", sounds, RrkAssets.lenny_trivia_sound(index)])
	for index in RrkAssets.CAMP_COMMON_READER_SOUND_COUNT:
		checks.append(["reader_sound", sounds, RrkAssets.reader_sound(index)])
	for index in RrkAssets.INTRO_SOUND_COUNT:
		checks.append(["intro_sound", sounds, RrkAssets.intro_sound(index)])
	for index in RrkAssets.CAMPSITE_SIGN_NARRATION_COUNT:
		checks.append(["campsite_sign_narration", sounds, RrkAssets.campsite_sign_narration(index)])
	for index in RrkAssets.POP_BUTTON_SOUND_COUNT:
		checks.append(["pop_button_sound", sounds, RrkAssets.pop_button_sound(index)])
	for index in RrkAssets.JUKEBOX_SONG_COUNT:
		checks.append(["jukebox_song", sounds, RrkAssets.jukebox_song(index)])
	for index in RrkAssets.JUKEBOX_EFFECT_COUNT:
		checks.append(["jukebox_effect", sounds, RrkAssets.jukebox_effect(index)])
	for index in RrkAssets.CLOSING_SOUND_COUNT:
		checks.append(["closing_sound", sounds, RrkAssets.closing_sound(index)])
	for index in RrkAssets.POP_PROGRESS_TEXT_COUNT:
		checks.append(["progress_text", _text_keys, RrkAssets.progress_text(index)])
	for index in RrkAssets.CAMP_COMMON_CURSOR_COUNT:
		var entry = RrkAssets.common_cursor(index).replace(":", "/")
		if not pack.has_entry("cursors/" + entry + ".png"):
			problems.append("common_cursor " + entry)
	for check in checks:
		if not check[1].has(check[2]):
			problems.append(check[0] + " " + check[2])
	return problems

func missing_tables(pack: TlcPack) -> Array:
	var problems: Array = []
	var tables = JSON.parse_string(pack.read_entry(TlcPack.TABLES_ENTRY).get_string_from_utf8())
	for table_name in [RrkAssets.TABLE_UI_STRINGS, RrkAssets.TABLE_CAMP_SUPPLIES, RrkAssets.TABLE_EDUCATION_PAGES, RrkAssets.TABLE_LOUDSPEAKER, RrkAssets.TABLE_PROGRESS_REPORT]:
		if not tables.has(table_name):
			problems.append(table_name)
	if not tables.get(RrkAssets.TABLE_UI_STRINGS, {}).has(RrkAssets.UI_PROGRESS_PRINT_TITLE):
		problems.append(RrkAssets.UI_PROGRESS_PRINT_TITLE)
	return problems

func palette_entry(key: String) -> String:
	return TlcPack.resource_entry(TlcPack.KIND_PALETTES, key, ".pal")

func _resolves(pack: TlcPack, kind: String, key: String) -> bool:
	if kind == TlcPack.KIND_PALETTES:
		return pack.has_entry(palette_entry(key))
	if kind == KIND_TEXTS:
		return _text_keys.has(key)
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
