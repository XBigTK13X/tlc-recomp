class_name Rr3Words
extends RefCounted

var tables: Dictionary = {}

static func from_pack(pack: TlcPack) -> Rr3Words:
	return create(pack.tables())

static func create(word_tables: Dictionary) -> Rr3Words:
	var words = Rr3Words.new()
	words.tables = word_tables
	return words

func ui_string(string_name: String) -> String:
	return str(tables.get(Rr3Assets.TABLE_UI_STRINGS, {}).get(string_name, ""))

func sentence_part_label(part: String) -> String:
	return ui_string(Rr3Assets.sentence_part_string_name(part))

func scoop_parts(level: int) -> Array:
	return _scoop_part_records(level).map(func(record): return str(record.part))

func scoop_phrases(level: int, part_index: int) -> Array:
	var records = _scoop_part_records(level)
	if part_index < 0 or part_index >= records.size():
		return []
	return records[part_index].phrases.map(func(phrase): return {"text": str(phrase.text), "sound_id": int(phrase.sound_id)})

func scoop_sound_container(level: int) -> String:
	return str(_scoop_level(level).get("sound_container", ""))

func scoop_stories(level: int) -> Array:
	var levels: Array = tables.get("scoop_stories", [])
	if level < 0 or level >= levels.size():
		return []
	return levels[level].map(func(record): return {"text_id": int(record.text_id), "text": str(record.text)})

func scoop_feedback_sound_id(kind: String, part_index: int) -> int:
	var sound_ids: Array = tables.get("scoop_feedback_voices", {}).get(kind, [])
	return int(sound_ids[part_index]) if part_index >= 0 and part_index < sound_ids.size() else 0

func clue_part_label(part: int) -> String:
	if part >= Rr3Assets.CLUE_HOUNDS_FIRST_OWN_LABEL_PART:
		return ui_string(Rr3Assets.CLUE_HOUNDS_PART_LABEL_PREFIX + str(part))
	return sentence_part_label(Rr3Assets.CLUE_HOUNDS_PART_KEYS[part])

func clue_part_meaning(part: int) -> String:
	return ui_string(Rr3Assets.CLUE_HOUNDS_PART_MEANING_PREFIX + str(part))

func clue_mystery_caption(picture: int) -> String:
	var captions: Array = tables.get("clue_mysteries", [])
	return str(captions[picture]) if picture >= 0 and picture < captions.size() else ""

func clue_stories(level: int) -> Array:
	var levels: Array = tables.get("clue_stories", [])
	if level < 0 or level >= levels.size():
		return []
	return levels[level].map(_clue_story)

func peek_stories(level: int) -> Array:
	var levels: Array = tables.get("peek_stories", [])
	return levels[level] if level >= 0 and level < levels.size() else []

func ed_words_stories(level: int) -> Array:
	var levels: Array = tables.get("ed_words_stories", [])
	return levels[level] if level >= 0 and level < levels.size() else []

func ed_words_box_label(part: int) -> String:
	return ui_string(Rr3Assets.ED_WORDS_BOX_LABEL_PREFIX + str(part))

func peek_part_label(part: int) -> String:
	return ui_string(Rr3Assets.SNEAK_PEEK_PART_LABEL_PREFIX + str(part))

func peek_order_text(parts: Array) -> String:
	var labels = parts.map(func(part): return peek_part_label(part))
	return ui_string(Rr3Assets.SNEAK_PEEK_SEPARATOR_STRING).join(PackedStringArray(labels))

func _clue_story(record: Dictionary) -> Dictionary:
	return {
		"text_id": int(record.text_id),
		"sentences": record.sentences.map(func(sentence): return sentence.map(func(word): return {"text": str(word.text), "tail": str(word.tail), "part": int(word.part)})),
		"question": str(record.question),
		"answer_name": str(record.answer_name),
		"pictures": record.pictures.map(func(picture): return int(picture)),
	}

func _scoop_level(level: int) -> Dictionary:
	var levels: Array = tables.get("scoop_levels", [])
	return levels[level] if level >= 0 and level < levels.size() else {}

func _scoop_part_records(level: int) -> Array:
	return _scoop_level(level).get("parts", [])
