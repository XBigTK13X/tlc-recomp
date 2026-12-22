class_name RrkCanoeMatchDealer
extends RefCounted

const PAIR_COUNT = 5
const SHAPE_COLORS = 8
const SHAPE_KINDS = 6
const LETTER_COUNT = 26
const WORD_COUNT = 25
const LOOKALIKE_PAIR_COUNT = 9
const SHEET_COLORS = 3
const OBJECT_GROUPS = 5
const GROUP_SIZE = 4
const KEPT_OUT_GROUP = 3

var _random: RandomNumberGenerator = null
var _lowercase_set = ""
var _lookalike_pairs = ""
var _pair_case_set = ""
var _reversible_numbers: Array[int] = []
var _excluded_numbers: Array[int] = []

func _init(random: RandomNumberGenerator, tables: Dictionary) -> void:
	_random = random
	_lowercase_set = tables.lowercase_set
	_lookalike_pairs = tables.lookalike_pairs
	_pair_case_set = tables.pair_case_set
	for number in tables.reversible_numbers:
		_reversible_numbers.append(int(number))
	for number in tables.excluded_numbers:
		_excluded_numbers.append(int(number))

static func reversed_number(number: int) -> int:
	return number % 10 * 10 + number / 10

func numbers(level: int) -> Array[Vector2i]:
	var values: Array = []
	match level:
		1:
			values = _draws(range(1, 10), PAIR_COUNT)
		2:
			var pool: Array = range(10, 21)
			for ii in PAIR_COUNT - 1:
				values.append(_draw(pool))
			values.append(_draw(pool) if _coin() else _random.randi_range(1, 9))
		3:
			values = _draws(range(21, 51), 3)
			var candidates = _reversible_numbers.filter(func(number): return not values.has(number) and not values.has(reversed_number(number)))
			var reversible: int = candidates[_random.randi_range(0, candidates.size() - 1)]
			values.append_array([reversible, reversed_number(reversible)])
		_:
			values = _reversed_high_numbers()
	return _singles(values)

func letters(level: int) -> Array[Vector2i]:
	var values: Array = []
	match level:
		1:
			values = _draws(range(LETTER_COUNT), PAIR_COUNT)
		2:
			for letter in _draws(range(_lowercase_set.length()), 3):
				values.append(_lowercase_index(_lowercase_set[letter]))
			var pair_start = _random.randi_range(0, LOOKALIKE_PAIR_COUNT - 1) * 2
			values.append(_lowercase_index(_lookalike_pairs[pair_start]))
			values.append(_lowercase_index(_lookalike_pairs[pair_start + 1]))
		3:
			values = _mixed_case_letters()
		_:
			values = _draws(range(WORD_COUNT), PAIR_COUNT)
	return _singles(values)

func shapes(level: int) -> Array[Vector2i]:
	var colors = _draws(range(SHAPE_COLORS), 7)
	var kinds = _draws(range(SHAPE_KINDS), SHAPE_KINDS)
	var item = func(color_draw: int, kind_draw: int) -> int: return colors[color_draw] * SHAPE_KINDS + kinds[kind_draw]
	var items: Array = []
	for ii in SHAPE_KINDS:
		items.append(item.call(ii, ii))
	match level:
		1:
			return _singles(items.slice(0, PAIR_COUNT))
		2:
			var shared = Vector2i(items[0], items[2]) if _coin() else Vector2i(items[2], items[1])
			return [
				Vector2i(items[0], items[1]),
				shared,
				Vector2i(items[3], items[4]),
				Vector2i(item.call(3, 5), item.call(4, 0)),
				Vector2i(item.call(5, 1), item.call(6, 3)),
			]
		3:
			var swappable = Vector2i(item.call(5, 0), item.call(6, 5))
			return [
				Vector2i(items[0], items[1]),
				Vector2i(items[2], items[3]),
				Vector2i(items[4], items[4]),
				swappable,
				_swapped(swappable),
			]
		_:
			var leading = Vector2i(items[0], items[1])
			var trailing = Vector2i(items[2], items[3])
			return [leading, _swapped(leading), trailing, _swapped(trailing), Vector2i(items[4], items[5])]

func objects(level: int) -> Array[Vector2i]:
	var groups = _draws(range(OBJECT_GROUPS), OBJECT_GROUPS)
	if level == 4 and groups[OBJECT_GROUPS - 1] == KEPT_OUT_GROUP:
		var other = _random.randi_range(0, OBJECT_GROUPS - 2)
		groups[OBJECT_GROUPS - 1] = groups[other]
		groups[other] = KEPT_OUT_GROUP
	var members: Array = []
	for group in groups:
		members.append(range(group * GROUP_SIZE, (group + 1) * GROUP_SIZE))
	var take = func(slot: int) -> int: return _draw(members[slot])
	if level == 1:
		var values: Array = []
		for slot in OBJECT_GROUPS:
			values.append(take.call(slot))
		return _singles(values)
	var leading = Vector2i(take.call(0), take.call(1))
	match level:
		2:
			var shared = Vector2i(leading.x, take.call(2)) if _coin() else Vector2i(take.call(2), leading.y)
			return [
				leading,
				shared,
				Vector2i(take.call(3), take.call(4)),
				Vector2i(take.call(3), take.call(4)),
				Vector2i(take.call(1), take.call(3)),
			]
		3:
			var doubled: int = take.call(2)
			return [
				leading,
				_swapped(leading),
				Vector2i(doubled, doubled),
				Vector2i(take.call(3), take.call(4)),
				Vector2i(take.call(4), take.call(0)),
			]
		_:
			var trailing = Vector2i(take.call(2), take.call(3))
			return [
				leading,
				_swapped(leading),
				trailing,
				Vector2i(take.call(2), take.call(3)),
				Vector2i(take.call(4), take.call(4)),
			]

func sheet_color() -> int:
	return _random.randi_range(0, SHEET_COLORS - 1)

func _reversed_high_numbers() -> Array:
	while true:
		var drawn = _draws(range(51, 100), 3)
		var values: Array = [drawn[0], drawn[1], reversed_number(drawn[1]), drawn[2], reversed_number(drawn[2])]
		if not _excluded_numbers.has(drawn[1]) and not _excluded_numbers.has(drawn[2]) and _all_different(values):
			return values
	return []

func _mixed_case_letters() -> Array:
	while true:
		var drawn = _draws(range(LETTER_COUNT), 3)
		var paired = _pair_case_set.unicode_at(_random.randi_range(0, _pair_case_set.length() - 1)) - "A".unicode_at(0)
		var values: Array = [drawn[0], drawn[1] + LETTER_COUNT, drawn[2], paired, paired + LETTER_COUNT]
		if _all_different(values):
			return values
	return []

func _lowercase_index(letter: String) -> int:
	return letter.unicode_at(0) - "a".unicode_at(0) + LETTER_COUNT

func _draw(pool: Array) -> int:
	return pool.pop_at(_random.randi_range(0, pool.size() - 1))

func _draws(source: Array, count: int) -> Array:
	var pool = source.duplicate()
	var drawn: Array = []
	for ii in count:
		drawn.append(_draw(pool))
	return drawn

func _coin() -> bool:
	return _random.randi_range(0, 1) == 1

func _singles(values: Array) -> Array[Vector2i]:
	var pairs: Array[Vector2i] = []
	for value in values:
		pairs.append(Vector2i(value, 0))
	return pairs

func _swapped(pair: Vector2i) -> Vector2i:
	return Vector2i(pair.y, pair.x)

func _all_different(values: Array) -> bool:
	for ii in values.size():
		if values.find(values[ii]) != ii:
			return false
	return true
