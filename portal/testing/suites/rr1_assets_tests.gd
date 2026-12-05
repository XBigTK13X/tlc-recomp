extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const ASSETS_SCRIPT = "res://game/rr1/rr1_assets.gd"
const KEY_PATTERN = "^[A-Z0-9_]+:[0-9]+$"
const MISSING_RESOURCE_ID = 1
const LETTERS = "abcdefghijklmnopqrstuvwxyz"

var _key_expression = RegEx.create_from_string(KEY_PATTERN)

func run(runner: Node) -> void:
	var pack = EngineTestSupport.retail_pack()
	if pack == null:
		return
	var constants: Dictionary = load(ASSETS_SCRIPT).get_script_constant_map()
	var problems = missing_keys(pack, constants)
	runner.assert_true(problems.is_empty(), "every Rr1Assets key constant resolves in the pack " + str(problems))
	var renamed = constants.duplicate(true)
	renamed["ENTRANCE_MAT_SWINGS_DOWN"] = Rr1Assets.resource_key(Rr1Assets.SHEET_CONTAINER, MISSING_RESOURCE_ID)
	var renamed_problems = missing_keys(pack, renamed)
	runner.assert_true(renamed_problems.size() == 1 and renamed_problems[0].begins_with("ENTRANCE_MAT_SWINGS_DOWN"), "a renamed constant fails with its name " + str(renamed_problems))
	var helper_problems = missing_helper_keys(pack)
	runner.assert_true(helper_problems.is_empty(), "every Rr1Assets helper key resolves in the pack " + str(helper_problems))
	pack.close()

func missing_keys(pack: TlcPack, constants: Dictionary) -> Array:
	var problems: Array = []
	var names = constants.keys()
	names.sort()
	for constant_name in names:
		for key in _collect_keys(constants[constant_name]):
			var kind = expected_kind(constant_name, key)
			if not pack.keys(kind).has(key):
				problems.append(constant_name + " " + key + " is not a pack " + kind + " entry")
	return problems

func expected_kind(constant_name: String, key: String) -> String:
	if constant_name.contains("FONT") or key.begins_with("FONT:"):
		return TlcPack.KIND_FONTS
	if not key.get_slice(":", 0).ends_with("256"):
		return TlcPack.KIND_SOUNDS
	if constant_name.ends_with("BACKGROUND"):
		return TlcPack.KIND_BACKGROUNDS
	if constant_name.ends_with("PALETTE"):
		return TlcPack.KIND_PALETTES
	return TlcPack.KIND_SHEETS

func missing_helper_keys(pack: TlcPack) -> Array:
	var problems: Array = []
	var sounds = pack.keys(TlcPack.KIND_SOUNDS)
	var sheets = pack.keys(TlcPack.KIND_SHEETS)
	for letter in LETTERS:
		for variant in Rr1Assets.LETTER_SOUND_VARIANTS:
			_expect(problems, sounds, "letter_sound", Rr1Assets.letter_sound(letter, variant))
		if not Rr1Assets.LETTERS_WITHOUT_SOUND.contains(letter):
			_expect(problems, sounds, "letter_name", Rr1Assets.letter_name(letter))
			_expect(problems, sounds, "sort_letter_sound", Rr1Assets.sort_letter_sound(letter))
	for word_index in pack.tables().get("words", []).size():
		_expect(problems, sounds, "spoken_word", Rr1Assets.spoken_word(word_index))
	for group in pack.tables().get("word_picture_groups", []):
		for record in group:
			_expect(problems, sheets, "word_picture_sheet", Rr1Assets.word_picture_sheet(record))
			_expect(problems, sounds, "word_picture_spoken_word", Rr1Assets.word_picture_spoken_word(record))
			for offset in int(record["sound_effect_count"]):
				_expect(problems, sounds, "word_picture_effect", Rr1Assets.word_picture_effect(record, offset))
	for color in Rr1Assets.LABEL_PAINT_COLOR_COUNT:
		_expect(problems, sheets, "label_climbing_brush", Rr1Assets.label_climbing_brush(color))
		_expect(problems, sheets, "label_dipping_brush", Rr1Assets.label_dipping_brush(color))
		_expect(problems, sheets, "label_painting_brush", Rr1Assets.label_painting_brush(color))
		_expect(problems, sheets, "label_painting_brush_alternate", Rr1Assets.label_painting_brush_alternate(color))
		_expect(problems, sheets, "label_celebration", Rr1Assets.label_celebration(color, false))
		_expect(problems, sheets, "label_celebration", Rr1Assets.label_celebration(color, true))
	for key in Rr1Assets.train_demo_lines():
		_expect(problems, sounds, "train_demo_lines", key)
	return problems

func _expect(problems: Array, available: Array, helper_name: String, key: String) -> void:
	if not available.has(key):
		problems.append(helper_name + " " + key)

func _collect_keys(value: Variant) -> Array:
	var keys: Array = []
	if value is String:
		if _key_expression.search(value) != null:
			keys.append(value)
	elif value is Array:
		for item in value:
			keys.append_array(_collect_keys(item))
	elif value is Dictionary:
		for item in value:
			keys.append_array(_collect_keys(item))
			keys.append_array(_collect_keys(value[item]))
	return keys
