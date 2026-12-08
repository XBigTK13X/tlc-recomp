class_name Rr2MatchCard
extends RefCounted

var word: String = ""
var sound_id: int = 0
var pair: int = 0
var claimed: bool = false
var sheet_row: int = 0

static func create(card_word: String, card_sound_id: int, pair_number: int) -> Rr2MatchCard:
	var card = Rr2MatchCard.new()
	card.word = card_word
	card.sound_id = card_sound_id
	card.pair = pair_number
	return card
