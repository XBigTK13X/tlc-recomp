extends RefCounted

const LEVEL_COUNT = 4
const STORY_COUNT = 9
const SENTENCE_COUNT = 5
const PARTS = [0, 1, 2]
const SHUFFLED_PARTS = [[1, 0, 2], [2, 1, 0]]

static func install(words: Rr3Words) -> void:
	var tables = words.tables.duplicate(true)
	var strings: Dictionary = tables.get("ui_strings", {})
	strings["peek_find_order"] = "ÿ" + char(5) + "ÿFind %s."
	strings["peek_finish_story"] = "Finish the zib."
	strings["peek_chosen_order"] = "chosen %s"
	strings["peek_correct_order"] = "correct %s"
	for string_name in ["peek_wrong_order", "peek_no_who", "peek_no_verb", "peek_correct_sentence"]:
		strings[string_name] = string_name + " note"
	strings["peek_order_separator"] = " - "
	for ii in Rr3Assets.SNEAK_PEEK_PROMPT_PART_VOICES.size():
		strings["peek_part_label_" + str(ii)] = "ÿ" + char(3) + char(182) + "ÿpart" + str(ii) + "ÿ" + char(3) + char(1) + "ÿ"
	tables["ui_strings"] = strings
	tables["peek_stories"] = _levels()
	words.tables = tables

static func _levels() -> Array:
	var levels: Array = []
	for level in LEVEL_COUNT:
		var stories: Array = []
		for story in STORY_COUNT:
			var sentences: Array = []
			var wrong: Array = []
			for sentence in SENTENCE_COUNT:
				sentences.append(_sentence("right", PARTS))
				wrong.append([_sentence("first", SHUFFLED_PARTS[0]), _sentence("second", SHUFFLED_PARTS[1])])
			stories.append({"text_id": 100 * level + story, "story_text": "Blorp.", "set": 0, "cartoon": 1, "sentences": sentences, "wrong": wrong})
		levels.append(stories)
	return levels

static func _sentence(kind: String, parts: Array) -> Dictionary:
	return {"text": "The " + kind + " blorp zibbed a quib beside the long wobbly zork until the morning came round again.", "parts": parts}
