class_name Rr3ClueHoundsSentence
extends RefCounted

const DROPPED_ENDING = ","

var words: Array = []
var group_parts: Array[int] = []
var word_groups: Array[int] = []

static func create(sentence_words: Array) -> Rr3ClueHoundsSentence:
	var sentence = Rr3ClueHoundsSentence.new()
	sentence.words = sentence_words
	for word in sentence_words:
		var part = int(word.part)
		if sentence.group_parts.is_empty() or sentence.group_parts.back() != part:
			sentence.group_parts.append(part)
		sentence.word_groups.append(sentence.group_parts.size() - 1)
	return sentence

func group_count() -> int:
	return group_parts.size()

func group_words(group: int) -> Array[int]:
	var indices: Array[int] = []
	for ii in word_groups.size():
		if word_groups[ii] == group:
			indices.append(ii)
	return indices

func phrase_text(group: int) -> String:
	var pieces = PackedStringArray()
	for ii in group_words(group):
		pieces.append(str(words[ii].text) + str(words[ii].tail))
	return " ".join(pieces).trim_suffix(DROPPED_ENDING)
