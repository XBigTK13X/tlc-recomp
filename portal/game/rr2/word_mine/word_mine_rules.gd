class_name Rr2WordMineRules
extends RefCounted

const TILE_COUNT = 6
const ANSWERS_PER_REWARD = 3
const ITEMS_PER_GEM = 10
const GEMS_PER_LEVEL = 3
const COMPOUND_LEVEL = 0
const PREFIX_LEVEL = 1
const SUFFIX_LEVEL = 2
const TYPING_LEVEL = 3
const CART_COUNT = 3
const CORRECT_PARTS = 3
const LETTERS_FOR_SELECTION = 3
const LONG_PATTERN_COUNT = 15
const LONG_PATTERN_LETTERS = 5
const SHORT_PATTERN_LETTERS = 3
const MAX_ATTEMPTS = 1000
const UNUSED_PAIR = 21
const REJECTED_STRINGS = [42, 43, 53]
const DEMO_TARGETS = [24, 0, 1, 16]
const DEMO_COMPOUND_TILE = 3
const DEMO_PART_RECORDS = {PREFIX_LEVEL: {2: 3, 3: 25, 5: 1}, SUFFIX_LEVEL: {2: 3, 3: 5, 5: 1}}

enum Direction { LEFT, RIGHT, UP, DOWN }
enum Outcome { IGNORED, WRONG, CORRECT, SKIPPED }

const MOVES = [
	[[], [1, 4, 2, 5], [], [3, 4, 5]],
	[[0, 3], [2, 5], [], [4, 3, 5]],
	[[1, 4, 0, 3], [], [], [5, 4, 3]],
	[[], [4, 1, 5, 2], [0, 1, 2], []],
	[[3, 0], [5, 2], [1, 0, 2], []],
	[[4, 1, 3, 0], [], [2, 1, 0], []],
]

var level: int = COMPOUND_LEVEL
var current: Rr2WordMineRound = null
var typed: String = ""
var selected_tile: int = -1
var answered_tiles: Array[int] = []
var correct_count: int = 0
var try_count: int = 0
var item_count: int = 0
var gem_count: int = 0
var level_complete: bool = false

var _words: Rr2Words
var _rng: RandomNumberGenerator
var _target_pool: Array[int] = []

static func create(start_level: int, words: Rr2Words, rng: RandomNumberGenerator) -> Rr2WordMineRules:
	var rules = Rr2WordMineRules.new()
	rules.level = clampi(start_level, COMPOUND_LEVEL, TYPING_LEVEL)
	rules._words = words
	rules._rng = rng
	return rules

func load_progress(correct: int, tries: int, items: int, gems: int, complete: bool) -> void:
	correct_count = correct
	try_count = tries
	item_count = items
	gem_count = gems
	level_complete = complete

func new_round() -> Rr2WordMineRound:
	_reset_round_state()
	var target = _take_target()
	if target < 0:
		current = null
	elif level == COMPOUND_LEVEL:
		current = _compound_round(target)
	elif level == TYPING_LEVEL:
		current = _typing_round(target)
	else:
		current = _family_round(target)
	return current

func demo_round() -> Rr2WordMineRound:
	_reset_round_state()
	var target: int = DEMO_TARGETS[level]
	if target >= _target_count():
		current = null
	elif level == COMPOUND_LEVEL:
		current = _compound_demo_round(target)
	elif level == TYPING_LEVEL:
		current = _typing_round(target)
	else:
		current = _family_demo_round(target)
	return current

func pick(tile_index: int) -> Outcome:
	if level == TYPING_LEVEL or current == null or not _is_present(tile_index):
		return Outcome.IGNORED
	_clear_completed_scores()
	var tile = current.tiles[tile_index]
	tile.present = false
	selected_tile = -1
	try_count += 1
	if not tile.correct:
		return Outcome.WRONG
	correct_count += 1
	answered_tiles.append(tile_index)
	return Outcome.CORRECT

func type_letter(letter: String) -> bool:
	if level != TYPING_LEVEL or current == null or letter.length() != 1:
		return false
	var folded = letter.to_lower()
	if folded < "a" or folded > "z" or typed.length() >= current.max_letters:
		return false
	typed += folded
	_select_for_typing()
	return true

func erase_letter() -> bool:
	if level != TYPING_LEVEL or typed.is_empty():
		return false
	typed = typed.left(-1)
	_select_for_typing()
	return true

func submit() -> Outcome:
	if level != TYPING_LEVEL or current == null:
		return Outcome.IGNORED
	var cart_index = first_correct_tile()
	if not typed.is_empty() and cart_index < 0:
		return Outcome.IGNORED
	_clear_completed_scores()
	if typed.is_empty():
		answered_tiles.clear()
		new_round()
		return Outcome.SKIPPED
	var ending = typed
	typed = ""
	selected_tile = -1
	try_count += 1
	if not _words.is_legal_word(current.target_index, ending) or _is_answered_ending(ending):
		return Outcome.WRONG
	var cart = current.tiles[cart_index]
	cart.text = ending
	cart.present = false
	correct_count += 1
	answered_tiles.append(cart_index)
	return Outcome.CORRECT

func move_selection(direction: Direction) -> int:
	if level == TYPING_LEVEL or current == null:
		return selected_tile
	if selected_tile < 0:
		selected_tile = _first_present_tile()
		return selected_tile
	for candidate in MOVES[selected_tile][direction]:
		if _is_present(candidate):
			selected_tile = candidate
			break
	return selected_tile

func restore_selection(tile_index: int) -> int:
	selected_tile = -1
	if tile_index < 0 or current == null:
		return selected_tile
	for offset in current.tiles.size():
		var candidate = (tile_index + offset) % current.tiles.size()
		if current.tiles[candidate].present:
			selected_tile = candidate
			break
	return selected_tile

func has_correct_tile_left() -> bool:
	return first_correct_tile() >= 0

func first_correct_tile() -> int:
	if current == null:
		return -1
	for ii in current.tiles.size():
		if current.tiles[ii].present and current.tiles[ii].correct:
			return ii
	return -1

func reward_due() -> bool:
	return answered_tiles.size() >= ANSWERS_PER_REWARD

func add_item() -> bool:
	item_count += 1
	return item_count == ITEMS_PER_GEM

func convert_items_to_gem() -> bool:
	item_count = 0
	gem_count += 1
	if gem_count < GEMS_PER_LEVEL:
		return false
	gem_count = 0
	level_complete = true
	return true

func next_level() -> int:
	return mini(level + 1, TYPING_LEVEL)

func _reset_round_state() -> void:
	typed = ""
	selected_tile = -1
	if reward_due():
		answered_tiles.clear()

func _clear_completed_scores() -> void:
	if not level_complete:
		return
	level_complete = false
	correct_count = 0
	try_count = 0

func _is_present(tile_index: int) -> bool:
	return tile_index >= 0 and tile_index < current.tiles.size() and current.tiles[tile_index].present

func _first_present_tile() -> int:
	for ii in current.tiles.size():
		if current.tiles[ii].present:
			return ii
	return -1

func _select_for_typing() -> void:
	selected_tile = _first_present_tile() if typed.length() >= LETTERS_FOR_SELECTION else -1

func _is_answered_ending(ending: String) -> bool:
	return current.tiles.any(func(cart): return not cart.present and cart.text == ending)

func _target_count() -> int:
	if level == COMPOUND_LEVEL:
		return _words.compound_pairs().size()
	if level == TYPING_LEVEL:
		return _words.patterns().size()
	return _words.family_group_count(level)

func _take_target() -> int:
	if _target_pool.is_empty():
		for ii in _target_count():
			if level != COMPOUND_LEVEL or ii != UNUSED_PAIR:
				_target_pool.append(ii)
	if _target_pool.is_empty():
		return -1
	return _target_pool.pop_at(_rng.randi_range(0, _target_pool.size() - 1))

func _shuffle(items: Array) -> void:
	for ii in range(items.size() - 1, 0, -1):
		var jj = _rng.randi_range(0, ii)
		var held = items[ii]
		items[ii] = items[jj]
		items[jj] = held

func _compound_string(string_index: int) -> String:
	return _words.compound_pairs()[string_index / 2][string_index % 2]

func _compound_round(pair_index: int) -> Rr2WordMineRound:
	var given_half = _rng.randi_range(0, 1)
	var word_round = Rr2WordMineRound.create(level, pair_index, _compound_string(pair_index * 2 + given_half))
	word_round.blank_first = given_half == 1
	var answer = _compound_tile(pair_index * 2 + 1 - given_half, true)
	var tiles: Array[Rr2WordMineTile] = [answer]
	if not _add_wrong_words(tiles, word_round.shown):
		return null
	_shuffle(tiles)
	word_round.tiles = tiles
	return word_round

func _compound_demo_round(pair_index: int) -> Rr2WordMineRound:
	var word_round = Rr2WordMineRound.create(level, pair_index, _compound_string(pair_index * 2))
	var answer = _compound_tile(pair_index * 2 + 1, true)
	var tiles: Array[Rr2WordMineTile] = [answer]
	if not _add_wrong_words(tiles, word_round.shown):
		return null
	tiles.pop_front()
	tiles.insert(DEMO_COMPOUND_TILE, answer)
	word_round.tiles = tiles
	return word_round

func _compound_tile(string_index: int, is_correct: bool) -> Rr2WordMineTile:
	return Rr2WordMineTile.create(_compound_string(string_index), is_correct, -1, string_index)

func _add_wrong_words(tiles: Array[Rr2WordMineTile], shown: String) -> bool:
	var string_count = _words.compound_pairs().size() * 2
	var blocked = _words.blocked_words()
	var used: Array = tiles.map(func(tile): return tile.text)
	for attempt in MAX_ATTEMPTS:
		if tiles.size() == TILE_COUNT:
			break
		var string_index = _rng.randi_range(0, string_count - 1)
		var word = _compound_string(string_index)
		var partner = _compound_string(string_index ^ 1)
		if word == shown or partner == shown or REJECTED_STRINGS.has(string_index) or blocked.has(word) or used.has(word):
			continue
		used.append(word)
		tiles.append(_compound_tile(string_index, false))
	return tiles.size() == TILE_COUNT

func _family_round(group_index: int) -> Rr2WordMineRound:
	var records = _words.family_words(level, group_index)
	var positions: Array = range(1, records.size(), 2)
	_shuffle(positions)
	var tiles: Array[Rr2WordMineTile] = []
	var used: Array = []
	for position in positions:
		if tiles.size() == CORRECT_PARTS:
			break
		if used.has(records[position].word):
			continue
		used.append(records[position].word)
		tiles.append(Rr2WordMineTile.create(records[position].word, true, group_index, position))
	if tiles.size() < CORRECT_PARTS or not _add_wrong_parts(tiles, group_index):
		return null
	_shuffle(tiles)
	return _family_value(group_index, records, tiles)

func _family_demo_round(group_index: int) -> Rr2WordMineRound:
	var records = _words.family_words(level, group_index)
	var placed: Dictionary = DEMO_PART_RECORDS[level]
	var tiles: Array[Rr2WordMineTile] = []
	for tile_index in placed:
		var position: int = placed[tile_index]
		if position >= records.size():
			return null
		tiles.append(Rr2WordMineTile.create(records[position].word, true, group_index, position))
	if not _add_wrong_parts(tiles, group_index):
		return null
	var wrong = tiles.slice(placed.size())
	var arranged: Array[Rr2WordMineTile] = []
	for ii in TILE_COUNT:
		arranged.append(tiles[placed.keys().find(ii)] if placed.has(ii) else wrong.pop_front())
	return _family_value(group_index, records, arranged)

func _family_value(group_index: int, records: Array, tiles: Array[Rr2WordMineTile]) -> Rr2WordMineRound:
	var word_round = Rr2WordMineRound.create(level, group_index, records[0].word)
	word_round.blank_first = level == SUFFIX_LEVEL
	word_round.tiles = tiles
	return word_round

func _add_wrong_parts(tiles: Array[Rr2WordMineTile], group_index: int) -> bool:
	var group_count = _words.family_group_count(level)
	if group_count < 2:
		return false
	var used: Array = tiles.map(func(tile): return tile.text)
	var excluded: Array = _words.family_words(level, group_index).map(func(record): return record.word)
	excluded.append_array(_words.family_fragments(level, group_index))
	for attempt in MAX_ATTEMPTS:
		if tiles.size() == TILE_COUNT:
			break
		var other_group = (group_index + _rng.randi_range(1, group_count - 1)) % group_count
		var records = _words.family_words(level, other_group)
		var part_count = records.size() / 2
		if part_count == 0:
			continue
		var position = _rng.randi_range(0, part_count - 1) * 2 + 1
		var part: String = records[position].word
		if used.has(part) or excluded.has(part):
			continue
		used.append(part)
		tiles.append(Rr2WordMineTile.create(part, false, other_group, position))
	return tiles.size() == TILE_COUNT

func _typing_round(pattern_index: int) -> Rr2WordMineRound:
	var word_round = Rr2WordMineRound.create(level, pattern_index, _words.patterns()[pattern_index].word)
	word_round.max_letters = LONG_PATTERN_LETTERS if pattern_index < LONG_PATTERN_COUNT else SHORT_PATTERN_LETTERS
	for ii in CART_COUNT:
		word_round.tiles.append(Rr2WordMineTile.create("", true))
	return word_round
