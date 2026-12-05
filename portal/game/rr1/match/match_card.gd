class_name MatchCard
extends RefCounted

enum FaceKind { PICTURE, WORD, LETTER }
enum Side { A, B }

const NO_LETTER = -1
const BLANK_LETTER = "-"

var slot = 0
var pair_index = 0
var side = Side.A
var record: Dictionary = {}
var face_kind = FaceKind.PICTURE
var letter_position = NO_LETTER

static func create(card_slot: int, card_pair_index: int, card_side: int, card_record: Dictionary, card_face_kind: int, card_letter_position: int) -> MatchCard:
	var card = MatchCard.new()
	card.slot = card_slot
	card.pair_index = card_pair_index
	card.side = card_side
	card.record = card_record
	card.face_kind = card_face_kind
	card.letter_position = card_letter_position
	return card

func word() -> String:
	return Rr1Words.word_of(record)

func letter() -> String:
	if letter_position == NO_LETTER:
		return ""
	return word().substr(letter_position, 1)

func has_picture() -> bool:
	return face_kind == FaceKind.PICTURE

func face_text() -> String:
	match face_kind:
		FaceKind.WORD:
			return word()
		FaceKind.LETTER:
			var text = BLANK_LETTER.repeat(Rr1Words.WORD_LENGTH)
			return text.substr(0, letter_position) + letter() + text.substr(letter_position + 1)
	return ""
