class_name LabelRules
extends RefCounted

enum PlacementResult { CORRECT, WRONG, SLOT_FILLED }

const LEVEL_COUNT = 4
const WORD_COUNT = 3
const LETTER_COUNT = 3
const PAINT_COLOR_COUNT = 4
const DISTRACTOR_COUNT = 2
const SMALL_CAN_COUNT = 5
const LARGE_CAN_COUNT = 11
const ALL_BLANKS_LEVEL = 4
const NONE = -1
const BLANK_TEXT = "_"
const EMPTY_CAN = ""
const LEVEL_BLANK_LETTERS = [[0], [2], [1], [0, 1, 2]]
const CONSONANT_DISTRACTORS = "bcdfghjlmnprstvw"
const VOWEL_DISTRACTORS = "aeiou"
const ANY_DISTRACTORS = "abcdefghijlmnoprstuvw"
const LEVEL_DISTRACTOR_POOLS = [CONSONANT_DISTRACTORS, CONSONANT_DISTRACTORS, VOWEL_DISTRACTORS, ANY_DISTRACTORS]

var level = 1
var paint_color = 0
var records: Array = []
var blank_slots: Array = []
var painted: Array = []
var can_letters: Array[String] = []
var distractors: Array[String] = []

static func clamp_level(value: int) -> int:
	return clampi(value, 1, LEVEL_COUNT)

static func can_count_for(deal_level: int) -> int:
	return LARGE_CAN_COUNT if clamp_level(deal_level) == ALL_BLANKS_LEVEL else SMALL_CAN_COUNT

static func blank_letters_for(deal_level: int) -> Array:
	return LEVEL_BLANK_LETTERS[clamp_level(deal_level) - 1]

static func distractor_pool_for(deal_level: int) -> String:
	return LEVEL_DISTRACTOR_POOLS[clamp_level(deal_level) - 1]

static func deal(deal_level: int, group_records: Array, rng: RandomNumberGenerator) -> LabelRules:
	var rules = LabelRules.new()
	rules.level = clamp_level(deal_level)
	rules.paint_color = rng.randi_range(0, PAINT_COLOR_COUNT - 1)
	rules.records = Rr1Words.pick_records(group_records, WORD_COUNT, rng)
	rules._mark_blanks()
	var can_order = Rr1Words.shuffled_indices(can_count_for(rules.level), rng)
	rules.can_letters.resize(can_order.size())
	rules.can_letters.fill(EMPTY_CAN)
	var next_can = 0
	for slot in rules.open_slots():
		rules.can_letters[can_order[next_can]] = rules.answer(slot.x, slot.y)
		next_can += 1
	rules.distractors = pick_distractors(rules.level, rules.words(), rng)
	for distractor in rules.distractors:
		if next_can < can_order.size():
			rules.can_letters[can_order[next_can]] = distractor
			next_can += 1
	return rules

static func fixed(deal_level: int, round_records: Array, round_paint_color: int, round_can_letters: Array) -> LabelRules:
	var rules = LabelRules.new()
	rules.level = clamp_level(deal_level)
	rules.paint_color = round_paint_color
	rules.records = round_records
	rules._mark_blanks()
	for letter in round_can_letters:
		rules.can_letters.append(str(letter))
	return rules

static func pick_distractors(deal_level: int, round_words: Array, rng: RandomNumberGenerator) -> Array[String]:
	var used = "".join(round_words)
	var candidates: Array[String] = []
	for letter in distractor_pool_for(deal_level):
		if not used.contains(letter):
			candidates.append(letter)
	var picked: Array[String] = []
	var order = Rr1Words.shuffled_indices(candidates.size(), rng)
	for ii in mini(DISTRACTOR_COUNT, order.size()):
		picked.append(candidates[order[ii]])
	return picked

func _mark_blanks() -> void:
	blank_slots.clear()
	painted.clear()
	var blank_letters = blank_letters_for(level)
	for word_index in records.size():
		var word_blanks: Array[bool] = []
		var word_painted: Array[bool] = []
		for letter_index in LETTER_COUNT:
			word_blanks.append(blank_letters.has(letter_index))
			word_painted.append(false)
		blank_slots.append(word_blanks)
		painted.append(word_painted)

func words() -> Array:
	return records.map(func(record): return Rr1Words.word_of(record))

func word(word_index: int) -> String:
	return Rr1Words.word_of(records[word_index]) if word_index >= 0 and word_index < records.size() else ""

func answer(word_index: int, letter_index: int) -> String:
	return word(word_index).substr(letter_index, 1)

func can_count() -> int:
	return can_letters.size()

func can_letter(can_index: int) -> String:
	return can_letters[can_index] if can_index >= 0 and can_index < can_letters.size() else EMPTY_CAN

func is_blank(word_index: int, letter_index: int) -> bool:
	if word_index < 0 or word_index >= blank_slots.size() or letter_index < 0 or letter_index >= LETTER_COUNT:
		return false
	return blank_slots[word_index][letter_index]

func is_open_slot(word_index: int, letter_index: int) -> bool:
	return is_blank(word_index, letter_index) and not painted[word_index][letter_index]

func slot_text(word_index: int, letter_index: int) -> String:
	return BLANK_TEXT if is_open_slot(word_index, letter_index) else answer(word_index, letter_index)

func open_slots() -> Array[Vector2i]:
	var slots: Array[Vector2i] = []
	for word_index in records.size():
		for letter_index in LETTER_COUNT:
			if is_open_slot(word_index, letter_index):
				slots.append(Vector2i(word_index, letter_index))
	return slots

func place(can_index: int, word_index: int, letter_index: int) -> PlacementResult:
	if not is_open_slot(word_index, letter_index):
		return PlacementResult.SLOT_FILLED
	var letter = can_letter(can_index)
	if letter == EMPTY_CAN or letter != answer(word_index, letter_index):
		return PlacementResult.WRONG
	painted[word_index][letter_index] = true
	can_letters[can_index] = EMPTY_CAN
	return PlacementResult.CORRECT

func is_word_complete(word_index: int) -> bool:
	for letter_index in LETTER_COUNT:
		if is_open_slot(word_index, letter_index):
			return false
	return true

func is_round_complete() -> bool:
	return open_slots().is_empty()

func hint_can_for_slot(word_index: int, letter_index: int) -> int:
	var needed = answer(word_index, letter_index)
	var found = NONE
	for can_index in can_letters.size():
		if can_letters[can_index] != EMPTY_CAN and can_letters[can_index] == needed:
			found = can_index
	return found

func first_open_slot() -> Vector2i:
	var slots = open_slots()
	return slots[0] if not slots.is_empty() else Vector2i(NONE, NONE)

func first_open_slot_for(letter: String) -> Vector2i:
	for slot in open_slots():
		if answer(slot.x, slot.y) == letter:
			return slot
	return Vector2i(NONE, NONE)
