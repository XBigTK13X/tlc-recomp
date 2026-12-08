class_name Rr2WordMineRound
extends RefCounted

var level: int = 0
var target_index: int = 0
var shown: String = ""
var blank_first: bool = false
var tiles: Array[Rr2WordMineTile] = []
var max_letters: int = 0

static func create(round_level: int, target: int, shown_text: String) -> Rr2WordMineRound:
	var word_round = Rr2WordMineRound.new()
	word_round.level = round_level
	word_round.target_index = target
	word_round.shown = shown_text
	return word_round
