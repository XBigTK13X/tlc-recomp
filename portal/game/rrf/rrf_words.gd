class_name RrfWords
extends RefCounted

var tables: Dictionary = {}

static func from_pack(pack: TlcPack) -> RrfWords:
	return create(pack.tables())

static func create(word_tables: Dictionary) -> RrfWords:
	var words = RrfWords.new()
	words.tables = word_tables
	return words

func ui_string(string_name: String) -> String:
	return str(tables.get(RrfAssets.TABLE_UI_STRINGS, {}).get(string_name, ""))

func table(table_name: String) -> Dictionary:
	return tables.get(table_name, {})

func progress_clock() -> Dictionary:
	return table(RrfAssets.TABLE_PROGRESS_CLOCK)
