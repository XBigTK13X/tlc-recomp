class_name Rr2DanceRules
extends RefCounted

const DANCER_COUNT = 4
const ITEMS_PER_GEM = 10
const GEMS_PER_LEVEL = 3
const MAX_LEVEL = 3
const DANCE_COUNT = 8
const HINT_MISTAKES = 2
const ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const SKIPPED_SHARED_LETTERS = "QX"
const USES_PER_START = 2
const KINDS_BY_SUFFIX = [[0, 1, 3, 3], [0, 1, 2, 2], [0, 1]]

enum Action { NONE, SAY, SELECT, LIFT, SHIFT, LOWER, PLACE }
enum Placement { NONE, NEXT, SWAP, RIGHT, WRONG }

var level: int = 0
var correct_count: int = 0
var try_count: int = 0
var item_count: int = 0
var gem_count: int = 0
var level_complete: bool = false
var dancers: Array[Rr2Dancer] = []
var selected: int = -1
var mistakes: int = 0
var dance: int = 0
var scored: bool = true
var last_placement: Placement = Placement.NONE

var _words: Rr2Words
var _rng: RandomNumberGenerator
var _start_uses: Dictionary = {}
var _dance_bag: Array = []
var _lifted_from: int = 0

static func create(start_level: int, words: Rr2Words, rng: RandomNumberGenerator) -> Rr2DanceRules:
	var rules = Rr2DanceRules.new()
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

func clear_marks() -> void:
	_start_uses.clear()
	_dance_bag.clear()

func prepare_round() -> bool:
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

func deal() -> void:
	var records = _deal_records()
	_shuffle(records)
	dancers.clear()
	for ii in records.size():
		var kinds: Array = KINDS_BY_SUFFIX[records[ii].suffix]
		var dancer = Rr2Dancer.new()
		dancer.name = records[ii].name
		dancer.sound_key_index = records[ii].index
		dancer.kind = kinds[_rng.randi_range(0, kinds.size() - 1)]
		dancer.column = ii
		dancers.append(dancer)
	_assign_ranks()
	selected = 0
	mistakes = 0
	last_placement = Placement.NONE
	dance = _draw_dance()

func touch() -> void:
	if not level_complete:
		return
	correct_count = 0
	try_count = 0
	level_complete = false

func dancer_on_bale(column: int) -> int:
	return _dancer_at(column, Rr2Dancer.Place.BALE)

func dancer_on_floor(column: int) -> int:
	return _dancer_at(column, Rr2Dancer.Place.FLOOR)

func dancer_with_rank(rank: int) -> int:
	for ii in dancers.size():
		if dancers[ii].rank == rank:
			return ii
	return -1

func press_bale(column: int) -> Action:
	if not _has_selection() or not _is_column(column):
		return Action.NONE
	if _is_held():
		return lower()
	var index = dancer_on_bale(column)
	if index < 0:
		return Action.NONE
	if index == selected:
		return Action.SAY
	selected = index
	return Action.SELECT

func press_floor(column: int) -> Action:
	if not _has_selection() or not _is_column(column):
		return Action.NONE
	var dancer = dancers[selected]
	if _is_held():
		if column != dancer.column:
			return _shift(signi(column - dancer.column))
	else:
		_lifted_from = dancer.column
		dancer.column = column
	_settle()
	return Action.PLACE

func step(direction: int) -> Action:
	if not _has_selection():
		return Action.NONE
	if _is_held():
		return _shift(signi(direction))
	var column = dancers[selected].column + signi(direction)
	while direction != 0 and _is_column(column):
		var index = dancer_on_bale(column)
		if index >= 0:
			selected = index
			return Action.SELECT
		column += signi(direction)
	return Action.NONE

func select(index: int) -> void:
	if index >= 0 and index < dancers.size() and dancers[index].place == Rr2Dancer.Place.BALE:
		selected = index

func lift() -> Action:
	if not _has_selection() or _is_held():
		return Action.NONE
	_lifted_from = dancers[selected].column
	dancers[selected].place = Rr2Dancer.Place.HELD
	return Action.LIFT

func lower() -> Action:
	if not _has_selection() or not _is_held():
		return Action.NONE
	dancers[selected].column = _lifted_from
	dancers[selected].place = Rr2Dancer.Place.BALE
	return Action.LOWER

func confirm() -> Action:
	if not _has_selection():
		return Action.NONE
	if not _is_held():
		return lift()
	_settle()
	return Action.PLACE

func place() -> Placement:
	if not _has_selection():
		return Placement.NONE
	if not _is_held():
		_lifted_from = dancers[selected].column
	_settle()
	return last_placement

func highlighted_letters() -> Array[int]:
	var letters: Array[int] = []
	if level < 2:
		letters.append(0)
	elif level == 2:
		letters.append(1)
	elif mistakes >= HINT_MISTAKES:
		letters.append(0)
		letters.append(1)
	return letters

func board_letters() -> Array[String]:
	var letters: Array[String] = []
	if level >= MAX_LEVEL:
		return letters
	var position = 1 if level == 2 else 0
	for dancer in dancers:
		letters.append(dancer.name.substr(position, 1))
	return letters

func uses_small_letters() -> bool:
	return level >= 2

func _has_selection() -> bool:
	return selected >= 0 and selected < dancers.size()

func _is_held() -> bool:
	return dancers[selected].place == Rr2Dancer.Place.HELD

func _is_column(column: int) -> bool:
	return column >= 0 and column < DANCER_COUNT

func _dancer_at(column: int, place_kind: Rr2Dancer.Place) -> int:
	for ii in dancers.size():
		if dancers[ii].column == column and dancers[ii].place == place_kind:
			return ii
	return -1

func _shift(direction: int) -> Action:
	var column = dancers[selected].column + direction
	if direction == 0 or not _is_column(column):
		return Action.NONE
	dancers[selected].column = column
	return Action.SHIFT

func _settle() -> void:
	var dancer = dancers[selected]
	var displaced = dancer_on_floor(dancer.column)
	dancer.place = Rr2Dancer.Place.FLOOR
	if displaced >= 0:
		dancers[displaced].place = Rr2Dancer.Place.BALE
		dancers[displaced].column = _lifted_from
		selected = displaced
		last_placement = Placement.SWAP
		return
	var waiting = _leftmost_waiting()
	if waiting >= 0:
		selected = waiting
		last_placement = Placement.NEXT
		return
	_check_order()

func _leftmost_waiting() -> int:
	for column in DANCER_COUNT:
		var index = dancer_on_bale(column)
		if index >= 0:
			return index
	return -1

func _check_order() -> void:
	if scored:
		try_count += 1
	var misplaced = dancers.filter(func(dancer): return dancer.rank != dancer.column)
	if misplaced.is_empty():
		_score_item()
		selected = -1
		last_placement = Placement.RIGHT
		return
	for dancer in misplaced:
		dancer.place = Rr2Dancer.Place.BALE
	selected = _leftmost_waiting()
	mistakes = mini(mistakes + 1, HINT_MISTAKES)
	last_placement = Placement.WRONG

func _score_item() -> void:
	if not scored:
		return
	correct_count += 1
	item_count += 1
	if item_count == ITEMS_PER_GEM:
		gem_count += 1

func _deal_records() -> Array:
	var names: Array = _words.dance_names(level)
	var chosen: Array = []
	var taken: Dictionary = {}
	for letter in _deal_letters():
		var candidates: Array = []
		for ii in names.size():
			if names[ii].name.begins_with(letter) and not taken.has(names[ii].name):
				candidates.append(ii)
		var index: int = candidates[_rng.randi_range(0, candidates.size() - 1)]
		taken[names[index].name] = true
		chosen.append({"name": names[index].name, "suffix": names[index].suffix, "index": index})
	return chosen

func _deal_letters() -> Array[String]:
	var letters: Array[String] = []
	if level == 0:
		var start = _draw_start()
		for ii in DANCER_COUNT:
			letters.append(ALPHABET[start + ii])
	elif level == 1:
		var pool: Array = range(ALPHABET.length())
		_shuffle(pool)
		for ii in DANCER_COUNT:
			letters.append(ALPHABET[pool[ii]])
	elif level == 2:
		var shared = _draw_shared_letter()
		for ii in DANCER_COUNT:
			letters.append(shared)
	else:
		var shared = _draw_shared_letter()
		letters.append(shared)
		letters.append(shared)
		letters.append(_draw_shared_letter())
		letters.append(_draw_shared_letter())
	return letters

func _draw_start() -> int:
	var starts: Array = range(ALPHABET.length() - DANCER_COUNT + 1)
	var open = starts.filter(func(start): return _start_uses.get(start, 0) < USES_PER_START)
	if open.is_empty():
		_start_uses.clear()
		open = starts
	var chosen: int = open[_rng.randi_range(0, open.size() - 1)]
	_start_uses[chosen] = _start_uses.get(chosen, 0) + 1
	return chosen

func _draw_shared_letter() -> String:
	var pool: Array = []
	for letter in ALPHABET:
		if not SKIPPED_SHARED_LETTERS.contains(letter):
			pool.append(letter)
	return pool[_rng.randi_range(0, pool.size() - 1)]

func _assign_ranks() -> void:
	var order: Array = dancers.duplicate()
	order.sort_custom(func(first, second): return first.name.left(2).to_lower() < second.name.left(2).to_lower())
	for ii in order.size():
		order[ii].rank = ii

func _draw_dance() -> int:
	if _dance_bag.is_empty():
		_dance_bag = range(DANCE_COUNT)
		_shuffle(_dance_bag)
	return _dance_bag.pop_back()

func _shuffle(values: Array) -> void:
	for ii in range(values.size() - 1, 0, -1):
		var jj = _rng.randi_range(0, ii)
		var held = values[ii]
		values[ii] = values[jj]
		values[jj] = held
