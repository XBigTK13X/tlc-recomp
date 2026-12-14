class_name Rr3EdWordsStory
extends RefCounted

var text_id: int = 0
var template: String = ""
var sentences: Array = []

static func create(record: Dictionary) -> Rr3EdWordsStory:
	var story = Rr3EdWordsStory.new()
	story.text_id = int(record.text_id)
	story.template = str(record.template)
	story.sentences = record.sentences.map(_sentence)
	return story

static func _sentence(record: Dictionary) -> Dictionary:
	return {
		"parts": record.parts.map(func(part): return int(part)),
		"phrases": record.phrases.map(func(phrase): return str(phrase)),
	}
