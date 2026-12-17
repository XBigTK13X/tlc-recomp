class_name RrkWords
extends RefCounted

var tables: Dictionary = {}

static func from_pack(pack: TlcPack) -> RrkWords:
	return create(pack.tables())

static func create(word_tables: Dictionary) -> RrkWords:
	var words = RrkWords.new()
	words.tables = word_tables
	return words

func ui_string(string_name: String) -> String:
	return str(tables.get(RrkAssets.TABLE_UI_STRINGS, {}).get(string_name, ""))

func table(table_name: String) -> Variant:
	return tables.get(table_name, {})

func camp_supplies() -> Dictionary:
	return tables.get(RrkAssets.TABLE_CAMP_SUPPLIES, {})

func loudspeaker() -> Dictionary:
	return tables.get(RrkAssets.TABLE_LOUDSPEAKER, {})

func progress_report() -> Variant:
	return tables.get(RrkAssets.TABLE_PROGRESS_REPORT, {})

func education_pages() -> Variant:
	return tables.get(RrkAssets.TABLE_EDUCATION_PAGES, {})
