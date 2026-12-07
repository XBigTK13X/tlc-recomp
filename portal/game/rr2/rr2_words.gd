class_name Rr2Words
extends RefCounted

const FIRST_UPPER_DANCE_LEVEL = 2

var tables: Dictionary = {}

static func from_pack(pack: TlcPack) -> Rr2Words:
	return create(pack.tables())

static func create(word_tables: Dictionary) -> Rr2Words:
	var words = Rr2Words.new()
	words.tables = word_tables
	return words

func compound_pairs() -> Array:
	return tables.get("word_mine_compound_pairs", [])

func blocked_words() -> Array:
	return tables.get("word_mine_blocked_words", [])

func family_group_count(level: int) -> int:
	return _level_groups("word_mine_family_words", level).size()

func family_words(level: int, group_index: int) -> Array:
	return _records(_entry(_level_groups("word_mine_family_words", level), group_index))

func family_fragments(level: int, group_index: int) -> Array:
	return _entry(_level_groups("word_mine_family_fragments", level), group_index)

func patterns() -> Array:
	return _records(tables.get("word_mine_patterns", []))

func legal_words(pattern_index: int) -> Array:
	return _entry(tables.get("word_mine_legal_words", []), pattern_index)

func is_legal_word(pattern_index: int, word: String) -> bool:
	return legal_words(pattern_index).has(word)

func vowel_group_count(level: int) -> int:
	return _level_groups("vowel_pond_word_groups", level).size()

func vowel_words(level: int, group_index: int) -> Array:
	return _records(_entry(_level_groups("vowel_pond_word_groups", level), group_index))

func vowel_demo_words() -> Array:
	return _records(tables.get("vowel_pond_demo_words", []))

func match_word(word_index: int) -> String:
	var words: Array = tables.get("match_words", [])
	return words[word_index] if word_index >= 0 and word_index < words.size() else ""

func match_stride(level: int) -> int:
	return int(_match_level(level).get("stride", 0))

func match_step_count(level: int) -> int:
	return _match_level(level).get("steps", []).size()

func match_window_starts(level: int, step_index: int) -> Array[int]:
	var starts: Array[int] = []
	var steps: Array = _match_level(level).get("steps", [])
	if step_index < 0 or step_index >= steps.size():
		return starts
	var step: Dictionary = steps[step_index]
	for ii in int(step.count):
		starts.append(int(step.start) + ii * match_stride(level))
	return starts

func match_sound_id(level: int, word_index: int) -> int:
	var record = _match_level(level)
	if record.is_empty():
		return 0
	return int(record.sound_base) + word_index - int(record.steps[0].start)

func dance_names(level: int) -> Array:
	var list_name = "levels_2_3" if level >= FIRST_UPPER_DANCE_LEVEL else "levels_0_1"
	var names: Array = []
	for record in tables.get("dance_names", {}).get(list_name, []):
		names.append({"name": str(record.name), "suffix": int(record.suffix)})
	return names

func dance_names_starting_with(level: int, letter: String) -> Array:
	return dance_names(level).filter(func(record): return record.name.begins_with(letter.to_upper()))

func _level_groups(table: String, level: int) -> Array:
	return tables.get(table, {}).get("level_" + str(level), [])

func _match_level(level: int) -> Dictionary:
	var levels: Array = tables.get("match_levels", [])
	return levels[level] if level >= 0 and level < levels.size() else {}

func _entry(groups: Array, index: int) -> Array:
	return groups[index] if index >= 0 and index < groups.size() else []

func _records(stored: Array) -> Array:
	var records: Array = []
	for record in stored:
		records.append({"sound_id": int(record.sound_id), "word": str(record.word)})
	return records
