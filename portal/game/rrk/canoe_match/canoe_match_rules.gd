class_name RrkCanoeMatchRules
extends RefCounted

const Outcome = RrkCanoeMatchPick.Outcome

enum Category { SHAPES, LETTERS, NUMBERS, OBJECTS }
enum Kind { PRACTICE, NONE, BONUS, SUPPLY }

const CATEGORY_COUNT = 4
const CARD_COUNT = 10
const HINT_LIMIT = 2
const HINT_LEVEL = 3
const BONUS_COUNTER = 6
const FULL_COUNTER = 12

var _random: RandomNumberGenerator = null
var _dealer: RrkCanoeMatchDealer = null
var _category_bag: Array = []
var _previous_category = -1
var _round: RrkCanoeMatchRound = null
var _open_cells: Array[int] = []
var _first_cell = -1
var _matched_count = 0
var _hint_count = 0

func _init(random: RandomNumberGenerator, tables: Dictionary) -> void:
	_random = random
	_dealer = RrkCanoeMatchDealer.new(random, tables)

func deal(level: int) -> RrkCanoeMatchRound:
	_round = RrkCanoeMatchRound.new()
	_round.category = _next_category()
	_round.level = level
	var pairs: Array[Vector2i] = []
	match _round.category:
		Category.SHAPES:
			pairs = _dealer.shapes(level)
		Category.LETTERS:
			_round.color = _dealer.sheet_color()
			pairs = _dealer.letters(level)
		Category.NUMBERS:
			_round.color = _dealer.sheet_color()
			pairs = _dealer.numbers(level)
		_:
			pairs = _dealer.objects(level)
	_place(pairs)
	_open_cells.clear()
	_first_cell = -1
	_matched_count = 0
	_hint_count = 0
	return _round

func pick(cell: int) -> RrkCanoeMatchPick:
	if _round == null or cell < 0 or cell >= CARD_COUNT or _open_cells.has(cell):
		return RrkCanoeMatchPick.new()
	_open_cells.append(cell)
	if _first_cell < 0:
		_first_cell = cell
		return RrkCanoeMatchPick.new(Outcome.FIRST, [cell])
	var cells: Array[int] = [_first_cell, cell]
	var first_card = _round.cards[_first_cell]
	var second_card = _round.cards[cell]
	_first_cell = -1
	if first_card.matches(second_card):
		_matched_count += 1
		var last = _matched_count == RrkCanoeMatchDealer.PAIR_COUNT
		return RrkCanoeMatchPick.new(Outcome.LAST_MATCH if last else Outcome.MATCH, cells)
	_open_cells.erase(cells[0])
	_open_cells.erase(cells[1])
	if _hint_due(first_card, second_card):
		_hint_count += 1
		return RrkCanoeMatchPick.new(Outcome.SWAPPED_HINT, cells)
	return RrkCanoeMatchPick.new(Outcome.MISMATCH, cells)

func reward_step(counter: int, bonus_owned: bool, practice: bool) -> Kind:
	if practice:
		return Kind.PRACTICE
	if counter == FULL_COUNTER:
		return Kind.NONE
	if counter == BONUS_COUNTER and not bonus_owned:
		return Kind.BONUS
	return Kind.SUPPLY

func _next_category() -> int:
	var drawn = _previous_category
	while drawn == _previous_category:
		if _category_bag.is_empty():
			_category_bag = range(CATEGORY_COUNT)
		drawn = _category_bag.pop_at(_random.randi_range(0, _category_bag.size() - 1))
	_previous_category = drawn
	return drawn

func _place(pairs: Array[Vector2i]) -> void:
	var free_cells: Array = range(CARD_COUNT)
	_round.cards.resize(CARD_COUNT)
	for ii in CARD_COUNT:
		var cell: int = free_cells.pop_at(_random.randi_range(0, free_cells.size() - 1))
		var pair = pairs[ii / 2]
		_round.cards[cell] = RrkCanoeMatchCard.new(pair.x, pair.y)

func _hint_due(first_card: RrkCanoeMatchCard, second_card: RrkCanoeMatchCard) -> bool:
	var paired_category = _round.category == Category.SHAPES or _round.category == Category.OBJECTS
	return paired_category and _round.level >= HINT_LEVEL and _hint_count < HINT_LIMIT and second_card.mirrors(first_card)
