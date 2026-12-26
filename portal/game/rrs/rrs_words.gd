class_name RrsWords
extends RefCounted

var tables: Dictionary = {}

static func from_pack(pack: TlcPack) -> RrsWords:
	return create(pack.tables())

static func create(word_tables: Dictionary) -> RrsWords:
	var words = RrsWords.new()
	words.tables = word_tables
	return words

func ui_string(string_name: String) -> String:
	return str(tables.get(RrsAssets.TABLE_UI_STRINGS, {}).get(string_name, ""))

func table(table_name: String) -> Variant:
	return tables.get(table_name, {})

func play_order() -> Array:
	return tables.get(RrsAssets.TABLE_PLAY_ORDER, [])

func doors() -> Array:
	return tables.get(RrsAssets.TABLE_WORLD, {}).get("doors", [])

func rank_limits() -> Array:
	return tables.get(RrsAssets.TABLE_PROGRESS, {}).get("rank_limits", [])

func movies() -> Dictionary:
	return tables.get(RrsAssets.TABLE_MOVIES, {})
