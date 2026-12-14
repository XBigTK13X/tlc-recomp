extends RefCounted

const LEVEL_COUNT = 4
const STORY_COUNT = 9
const SENTENCE_COUNT = 5
const PARTS = [0, 2, 3]
const FILLER = "The wobbly zork zibbed a quib beside the long blorp until morning came round again. "

static func install(words: Rr3Words) -> void:
	var tables = words.tables.duplicate(true)
	var strings: Dictionary = tables.get("ui_strings", {})
	strings["ed_words_type_own"] = "Type a %s zib."
	for string_name in Rr3Assets.ED_WORDS_FEEDBACK_STRINGS:
		if string_name != "":
			strings[string_name] = string_name + " %s"
	for ii in Rr3Assets.ED_WORDS_PART_KEYS.size():
		strings[Rr3Assets.ED_WORDS_BOX_LABEL_PREFIX + str(ii)] = "box" + str(ii)
	tables["ui_strings"] = strings
	tables["ed_words_stories"] = _levels()
	words.tables = tables

static func _levels() -> Array:
	var levels: Array = []
	for level in LEVEL_COUNT:
		var stories: Array = []
		for story in STORY_COUNT:
			var template = ""
			var sentences: Array = []
			for sentence in SENTENCE_COUNT:
				template += FILLER + FILLER + "Then %s. "
				sentences.append({"parts": PARTS, "phrases": ["a quib" + str(sentence), "a zork" + str(sentence)]})
			stories.append({"text_id": 100 * level + story, "template": template, "sentences": sentences})
		levels.append(stories)
	return levels
