class_name Rr2MatchRules
extends RefCounted

const CARD_COUNT = 12
const PAIR_COUNT = 6
const COLUMNS = 4
const ROWS = 3
const ITEMS_PER_BOARD = 2
const ITEMS_PER_GEM = 10
const GEMS_PER_LEVEL = 3
const SHOWINGS_BEFORE_RESOLVE = 4
const MAX_LEVEL = 3
const CARDS_PER_PAIR = 2
const BOARDS_PER_STEP_DIVISOR = 6
const ADJACENT_STRIDE = 2
const SHEET_ROWS = 2

enum Outcome { NONE, PAIR, MISS }

var level: int = 0
var correct_count: int = 0
var try_count: int = 0
var item_count: int = 0
var gem_count: int = 0
var level_complete: bool = false
var cards: Array[Rr2MatchCard] = []
var first_card: int = -1
var second_card: int = -1
var cursor: int = 0

var _words: Rr2Words
var _rng: RandomNumberGenerator

static func create(start_level: int, words: Rr2Words, rng: RandomNumberGenerator) -> Rr2MatchRules:
	var rules = Rr2MatchRules.new()
	rules.level = clampi(start_level, 0, MAX_LEVEL)
	rules._words = words
	rules._rng = rng
	return rules

func load_progress(correct: int, tries: int, items: int, gems: int, complete: bool) -> void:
	correct_count = correct
	try_count = tries
	item_count = items
	gem_count = gems
	level_complete = complete

func prepare_board() -> bool:
	if item_count >= ITEMS_PER_GEM:
		item_count = 0
	if gem_count < GEMS_PER_LEVEL:
		return false
	var previous_level = level
	level_complete = true
	level = mini(level + 1, MAX_LEVEL)
	item_count = 0
	gem_count = 0
	return level != previous_level

func step_index() -> int:
	return (gem_count * ITEMS_PER_GEM + item_count) / BOARDS_PER_STEP_DIVISOR

func deal(shuffled: bool = true) -> void:
	cards.clear()
	first_card = -1
	second_card = -1
	cursor = 0
	var starts: Array = _words.match_window_starts(level, mini(step_index(), _words.match_step_count(level) - 1))
	_shuffle(starts)
	var dealt: Array[Rr2MatchCard] = []
	for start in starts:
		var indices = _pair_indices(start)
		if indices.is_empty():
			continue
		var pair_number = dealt.size() / CARDS_PER_PAIR
		for word_index in indices:
			var card = Rr2MatchCard.create(_words.match_word(word_index), _words.match_sound_id(level, word_index), pair_number)
			card.sheet_row = _rng.randi_range(0, SHEET_ROWS - 1)
			dealt.append(card)
		if dealt.size() == CARD_COUNT:
			break
	if dealt.size() < CARD_COUNT:
		return
	if shuffled:
		_shuffle(dealt)
	cards.assign(dealt)

func touch() -> void:
	if not level_complete:
		return
	correct_count = 0
	try_count = 0
	level_complete = false

func can_pick(index: int) -> bool:
	return _has_card(index) and not cards[index].claimed and not has_two_up()

func pick(index: int) -> bool:
	if not can_pick(index):
		return false
	cards[index].claimed = true
	if first_card < 0:
		first_card = index
	else:
		second_card = index
	return true

func has_two_up() -> bool:
	return first_card >= 0 and second_card >= 0

func is_pair() -> bool:
	return has_two_up() and cards[first_card].pair == cards[second_card].pair

func resolve() -> Outcome:
	if not has_two_up():
		return Outcome.NONE
	var outcome = Outcome.PAIR if is_pair() else Outcome.MISS
	if outcome == Outcome.MISS:
		cards[first_card].claimed = false
		cards[second_card].claimed = false
	first_card = -1
	second_card = -1
	return outcome

func all_claimed() -> bool:
	return not cards.is_empty() and cards.all(func(card): return card.claimed)

func is_cleared() -> bool:
	return all_claimed() and first_card < 0

func move_cursor(column_step: int, row_step: int) -> bool:
	var column = cursor % COLUMNS + column_step
	var row = cursor / COLUMNS + row_step
	if column < 0 or column >= COLUMNS or row < 0 or row >= ROWS:
		return false
	var target = row * COLUMNS + column
	if target == cursor:
		return false
	cursor = target
	return true

func set_cursor(index: int) -> void:
	cursor = clampi(index, 0, CARD_COUNT - 1)

func hint_card() -> int:
	if first_card >= 0:
		return first_card
	for ii in cards.size():
		if not cards[ii].claimed:
			return ii
	return -1

func partner_card(index: int) -> int:
	if not _has_card(index):
		return -1
	for ii in cards.size():
		if ii != index and cards[ii].pair == cards[index].pair and not cards[ii].claimed:
			return ii
	return -1

func clear_board() -> bool:
	correct_count += 1
	item_count += ITEMS_PER_BOARD
	if item_count != ITEMS_PER_GEM:
		return false
	gem_count += 1
	return true

func _has_card(index: int) -> bool:
	return index >= 0 and index < cards.size()

func _pair_indices(start: int) -> Array:
	var stride = _words.match_stride(level)
	var filled: Array = range(start, start + stride).filter(func(word_index): return not _words.match_word(word_index).is_empty())
	if filled.size() < CARDS_PER_PAIR:
		return []
	if stride > ADJACENT_STRIDE:
		_shuffle(filled)
	return filled.slice(0, CARDS_PER_PAIR)

func _shuffle(values: Array) -> void:
	for ii in range(values.size() - 1, 0, -1):
		var jj = _rng.randi_range(0, ii)
		var held = values[ii]
		values[ii] = values[jj]
		values[jj] = held
