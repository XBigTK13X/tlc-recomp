class_name Rr3SneakPeekStory
extends RefCounted

var text_id: int = 0
var story_text: String = ""
var set: int = 0
var cartoon: int = 0
var sentences: Array = []
var wrong: Array = []

static func create(record: Dictionary) -> Rr3SneakPeekStory:
	var story = Rr3SneakPeekStory.new()
	story.text_id = int(record.text_id)
	story.story_text = str(record.story_text)
	story.set = int(record.set)
	story.cartoon = int(record.cartoon)
	story.sentences = record.sentences.map(_sentence)
	story.wrong = record.wrong.map(func(versions): return versions.map(_sentence))
	return story

static func _sentence(record: Dictionary) -> Dictionary:
	return {"text": str(record.text), "parts": record.parts.map(func(part): return int(part))}
