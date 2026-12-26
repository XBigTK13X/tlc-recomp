class_name RrsMirrorExplanations
extends RefCounted

var _shown_for_sentence: int = 0
var _introduced: bool = false

func next(answer_is_left: bool) -> Dictionary:
	var left = answer_is_left == (_shown_for_sentence % 2 == 0)
	var first = not _introduced
	_shown_for_sentence += 1
	_introduced = true
	return {"left": left, "first": first}

func sentence_changed() -> void:
	_shown_for_sentence = 0
