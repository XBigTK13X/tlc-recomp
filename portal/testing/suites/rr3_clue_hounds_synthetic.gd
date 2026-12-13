extends RefCounted

const LEVEL_COUNT = 4
const MYSTERY_COUNT = 20
const STORY_COUNT = 9
const SENTENCE_COUNT = 5
const WORD_COUNT = 14
const PARTS = [0, 1, 6]
const PART_STARTS = [0, 4, 9]

static func install(words: Rr3Words) -> void:
	var tables = words.tables.duplicate(true)
	var strings: Dictionary = tables.get("ui_strings", {})
	strings["clue_find_part"] = "Find the %s part."
	for string_name in Rr3Assets.CLUE_HOUNDS_FEEDBACK_STRINGS.slice(1):
		strings[string_name] = string_name + " note"
	strings["clue_wrong_first"] = "clue_wrong_first %s"
	strings["clue_wrong_second"] = "clue_wrong_second %s %s"
	for string_name in ["clue_reveal_phrase", "clue_reveal_words"]:
		strings[string_name] = string_name + " %s ÿ" + char(3) + char(182) + "ÿ%sÿ" + char(3) + char(1) + "ÿ"
	strings["clue_need_many"] = "clue_need_many %d"
	strings["clue_try_again"] = "clue_try_again note"
	strings["clue_no_picture"] = "clue_no_picture note"
	strings["clue_answer"] = "clue_answer %s"
	strings["clue_part_label_6"] = "zork"
	strings["clue_part_label_7"] = "quib"
	for ii in Rr3Assets.CLUE_HOUNDS_PART_KEYS.size():
		strings["clue_part_meaning_" + str(ii)] = "meaning " + str(ii)
	tables["ui_strings"] = strings
	tables["clue_stories"] = _levels()
	tables["clue_mysteries"] = range(MYSTERY_COUNT).map(func(picture): return "caption " + str(picture))
	words.tables = tables

static func _levels() -> Array:
	var levels: Array = []
	for level in LEVEL_COUNT:
		var stories: Array = []
		for story in STORY_COUNT:
			var sentences: Array = []
			for sentence in SENTENCE_COUNT:
				sentences.append(_sentence())
			stories.append({"text_id": 100 * level + story, "sentences": sentences, "question": "Zib?", "answer_name": "Zob", "pictures": [0, 1, 2, 3]})
		levels.append(stories)
	return levels

static func _sentence() -> Array:
	var words: Array = []
	for ii in WORD_COUNT:
		var group = PART_STARTS.filter(func(start): return start <= ii).size() - 1
		words.append({"text": "blorp" + char(97 + ii), "tail": "." if ii == WORD_COUNT - 1 else "", "part": PARTS[group]})
	return words
