class_name MatchRules
extends RefCounted

const LEVEL_COUNT = 6
const SLOT_COUNT = 10
const PAIR_COUNT = 5
const NO_SLOT = -1
const FIRST_LETTER = 0
const MIDDLE_LETTER = 1
const LAST_LETTER = 2
const WORD_LEVEL = 3
const LEVEL_FACES = [
	[MatchCard.FaceKind.PICTURE, MatchCard.FaceKind.PICTURE],
	[MatchCard.FaceKind.PICTURE, MatchCard.FaceKind.WORD],
	[MatchCard.FaceKind.WORD, MatchCard.FaceKind.WORD],
	[MatchCard.FaceKind.PICTURE, MatchCard.FaceKind.LETTER],
	[MatchCard.FaceKind.PICTURE, MatchCard.FaceKind.LETTER],
	[MatchCard.FaceKind.PICTURE, MatchCard.FaceKind.LETTER],
]
const LEVEL_LETTER_POSITIONS = [MatchCard.NO_LETTER, MatchCard.NO_LETTER, MatchCard.NO_LETTER, FIRST_LETTER, LAST_LETTER, MIDDLE_LETTER]

var level = 1
var cards: Array[MatchCard] = []
var opened: Array[int] = []
var removed: Array[int] = []
var matches = 0

static func clamp_level(value: int) -> int:
	return clampi(value, 1, LEVEL_COUNT)

static func deal(deal_level: int, group_records: Array, rng: RandomNumberGenerator) -> Array[MatchCard]:
	var level_index = clamp_level(deal_level) - 1
	var records = Rr1Words.pick_records(group_records, PAIR_COUNT, rng)
	var slots = Rr1Words.shuffled_indices(SLOT_COUNT, rng)
	var dealt: Array[MatchCard] = []
	dealt.resize(SLOT_COUNT)
	for pair_index in records.size():
		for side in [MatchCard.Side.A, MatchCard.Side.B]:
			var slot = slots[pair_index * 2 + side]
			dealt[slot] = _card(slot, pair_index, side, records[pair_index], level_index)
	return dealt

static func demo_round(round_level: int, record: Dictionary, first_slot: int, second_slot: int) -> MatchRules:
	var rules = MatchRules.new()
	rules.level = clamp_level(round_level)
	rules.cards.resize(SLOT_COUNT)
	rules.cards[first_slot] = _card(first_slot, 0, MatchCard.Side.A, record, rules.level - 1)
	rules.cards[second_slot] = _card(second_slot, 0, MatchCard.Side.B, record, rules.level - 1)
	return rules

static func _card(slot: int, pair_index: int, side: int, record: Dictionary, level_index: int) -> MatchCard:
	var face_kind: int = LEVEL_FACES[level_index][side]
	var letter_position = LEVEL_LETTER_POSITIONS[level_index] if face_kind == MatchCard.FaceKind.LETTER else MatchCard.NO_LETTER
	return MatchCard.create(slot, pair_index, side, record, face_kind, letter_position)

static func is_pair(card_a: MatchCard, card_b: MatchCard, pair_level: int) -> bool:
	if card_a == null or card_b == null or card_a == card_b:
		return false
	var level_index = clamp_level(pair_level) - 1
	var letter_position: int = LEVEL_LETTER_POSITIONS[level_index]
	if letter_position == MatchCard.NO_LETTER:
		return card_a.word() == card_b.word()
	if card_a.face_kind == card_b.face_kind:
		return false
	return card_a.word().substr(letter_position, 1) == card_b.word().substr(letter_position, 1)

static func card_sound(card: MatchCard, _sound_level: int) -> String:
	if card.face_kind == MatchCard.FaceKind.LETTER:
		return Rr1Assets.letter_name(card.letter())
	return Rr1Words.spoken_word(card.record)

static func start_round(round_level: int, group_records: Array, rng: RandomNumberGenerator) -> MatchRules:
	var rules = MatchRules.new()
	rules.level = clamp_level(round_level)
	rules.cards = deal(rules.level, group_records, rng)
	return rules

func card_at(slot: int) -> MatchCard:
	if slot < 0 or slot >= cards.size():
		return null
	return cards[slot]

func is_closed(slot: int) -> bool:
	return card_at(slot) != null and not opened.has(slot) and not removed.has(slot)

func can_open(slot: int) -> bool:
	return opened.size() < 2 and is_closed(slot)

func open(slot: int) -> bool:
	if not can_open(slot):
		return false
	opened.append(slot)
	return true

func first_opened() -> MatchCard:
	return card_at(opened[0]) if opened.size() > 0 else null

func second_opened() -> MatchCard:
	return card_at(opened[1]) if opened.size() > 1 else null

func opened_pair_matches() -> bool:
	return opened.size() == 2 and is_pair(first_opened(), second_opened(), level)

func resolve() -> bool:
	if opened.size() < 2:
		return false
	var matched = opened_pair_matches()
	if matched:
		removed.append_array(opened)
		matches += 1
	opened.clear()
	return matched

func is_round_complete() -> bool:
	return matches >= PAIR_COUNT

func hint_first_slot() -> int:
	for slot in SLOT_COUNT:
		if is_closed(slot) and (level == WORD_LEVEL or cards[slot].has_picture()):
			return slot
	return NO_SLOT

func hint_partner_slot() -> int:
	var open_card = first_opened()
	if open_card == null:
		return NO_SLOT
	for slot in SLOT_COUNT:
		if is_closed(slot) and is_pair(open_card, cards[slot], level):
			return slot
	return NO_SLOT
