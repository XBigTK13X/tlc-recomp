class_name RrkDinerLineupRules
extends RefCounted

const Target = RrkDinerLineupDrop.Target

enum Kind { HEIGHT, LENGTH, SIZE, VOLUME, COUNT }
enum Reward { REWARD, NONE }
enum Verdict { RIGHT, BOTH_HINTS, RIGHT_HINT, LEFT_HINT, TWO_WRONG }

const KIND_NAMES = ["height", "length", "size", "volume", "count"]
const EARLY_KINDS = [Kind.HEIGHT, Kind.LENGTH, Kind.SIZE]
const LATE_KINDS = [Kind.HEIGHT, Kind.VOLUME, Kind.COUNT]
const LATE_LEVEL = 3
const LEVEL_COUNT = 4
const SUPPLIES_PER_LEVEL = 3
const FULL_COUNTER = 12
const VOICE_COUNT = 3
const EXIT_COUNT = 3
const FRUIT_COUNT = 4
const SHELF_BOTTOM = 122
const COUNTER_BOTTOM = 266
const BOTTOM_REACH = 30
const SLOT_MARGIN = 2
const HINT_NUMBERS = { Kind.HEIGHT: 2, Kind.LENGTH: 1, Kind.SIZE: 3 }
const VOLUME_HINTS = { 3: 5, 4: 7 }
const COUNT_HINT = 4
const FRUIT_HINTS = [0, 6, 9, 8]

var _random: RandomNumberGenerator = null
var _tables: Dictionary = {}
var _round: RrkDinerLineupRound = null
var _previous_kind = -1
var _previous_exit = -1
var _previous_voice = -1
var _previous_fruit = -1
var _previous_offset = -1
var _reward_next = false

func _init(random: RandomNumberGenerator, tables: Dictionary) -> void:
	_random = random
	_tables = tables

static func level_for(counter: int) -> int:
	@warning_ignore("integer_division")
	return mini(counter / SUPPLIES_PER_LEVEL + 1, LEVEL_COUNT)

func deal(level: int) -> RrkDinerLineupRound:
	var level_table: Dictionary = _tables["levels"][level - 1]
	_round = RrkDinerLineupRound.new()
	_round.level = level
	_round.kind = _next_kind(level)
	_previous_exit = _draw_other(EXIT_COUNT, _previous_exit)
	_round.gopher_exit = _previous_exit
	_previous_voice = _draw_other(VOICE_COUNT, _previous_voice)
	_round.voice = _previous_voice
	_previous_fruit = _draw_other(FRUIT_COUNT, _previous_fruit)
	_round.fruit_list = _previous_fruit
	var flipped = _random.randi_range(0, 1) == 1
	var kind_name: String = KIND_NAMES[_round.kind]
	_round.sheet_index = int(level_table["sheets"][kind_name])
	_round.answer = _count_row(level_table) if _round.kind == Kind.COUNT else _table_row(level_table, kind_name)
	if flipped:
		_round.answer.reverse()
	var pair: Array = _tables["sign_pairs"][kind_name]
	_round.left_sign = int(pair[1 if flipped else 0])
	_round.right_sign = int(pair[0 if flipped else 1])
	_round.counter_order = _shuffled(_round.answer)
	return _round

func drop(position: Vector2i, size: Vector2i, slots_full: Dictionary) -> RrkDinerLineupDrop:
	if _round == null:
		return RrkDinerLineupDrop.new()
	var slot_x: Array = _tables["levels"][_round.level - 1]["slot_x"]
	@warning_ignore("integer_division")
	var reach = (int(slot_x[1]) - int(slot_x[0])) / 2 - SLOT_MARGIN
	@warning_ignore("integer_division")
	var center = position.x + size.x / 2
	var bottom = position.y + size.y
	for row in [[Target.SHELF, SHELF_BOTTOM], [Target.COUNTER, COUNTER_BOTTOM]]:
		for ii in slot_x.size():
			if absi(center - int(slot_x[ii])) < reach and absi(bottom - row[1]) < BOTTOM_REACH:
				if slots_full[row[0]][ii]:
					return RrkDinerLineupDrop.new()
				return RrkDinerLineupDrop.new(row[0], ii)
	return RrkDinerLineupDrop.new()

func judge(placed: Array, answer: Array, level: int) -> int:
	var wrong = wrong_slots(placed, answer)
	if wrong.is_empty():
		return Verdict.RIGHT
	var first_wrong = wrong.has(0)
	var last_wrong = wrong.has(answer.size() - 1)
	if last_wrong and not first_wrong:
		return Verdict.RIGHT_HINT
	if first_wrong and not last_wrong:
		return Verdict.LEFT_HINT
	if wrong.size() == 2 and level > 1:
		return Verdict.TWO_WRONG
	return Verdict.BOTH_HINTS

func wrong_slots(placed: Array, answer: Array) -> Array[int]:
	var wrong: Array[int] = []
	for ii in answer.size():
		if placed[ii] != answer[ii]:
			wrong.append(ii)
	return wrong

func hint_number(dealt: RrkDinerLineupRound) -> int:
	match dealt.kind:
		Kind.VOLUME:
			return VOLUME_HINTS[dealt.level]
		Kind.COUNT:
			return COUNT_HINT if dealt.level == LATE_LEVEL else FRUIT_HINTS[dealt.fruit_list]
		_:
			return HINT_NUMBERS[dealt.kind]

func reward_step(counter: int, practice: bool) -> Reward:
	if not _reward_next or practice or counter >= FULL_COUNTER:
		_reward_next = true
		return Reward.NONE
	_reward_next = false
	return Reward.REWARD

func _draw_other(count: int, previous: int) -> int:
	var drawn = _random.randi_range(0, count - 1)
	while drawn == previous and count > 1:
		drawn = _random.randi_range(0, count - 1)
	return drawn

func _next_kind(level: int) -> int:
	var kinds: Array = LATE_KINDS if level >= LATE_LEVEL else EARLY_KINDS
	var drawn = _draw_other(kinds.size(), _previous_kind)
	_previous_kind = kinds[drawn]
	return _previous_kind

func _table_row(level_table: Dictionary, kind_name: String) -> Array[int]:
	var sets: Array = level_table["sets"][kind_name]
	var width: int = level_table["slot_x"].size()
	var chosen = _random.randi_range(0, sets.size() - 1)
	while chosen * width == _previous_offset and sets.size() > 1:
		chosen = _random.randi_range(0, sets.size() - 1)
	_previous_offset = chosen * width
	var row: Array[int] = []
	for frame in sets[chosen]:
		row.append(int(frame))
	return row

func _count_row(level_table: Dictionary) -> Array[int]:
	var fruits: Array = level_table["fruit_lists"]
	var lists: Array = fruits[_round.fruit_list] if fruits.size() > 1 else fruits[0]
	var row: Array[int] = []
	for frames in lists:
		row.append(int(frames[_random.randi_range(0, frames.size() - 1)]))
	return row

func _shuffled(answer: Array[int]) -> Array[int]:
	var order = answer.duplicate()
	var first = _random.randi_range(0, order.size() - 1)
	_swap(order, first, _draw_other(order.size(), first))
	if _round.kind == Kind.HEIGHT:
		_separate_edges(order)
	return order

func _separate_edges(order: Array[int]) -> void:
	var last = order.size() - 1
	for edge_frame in _tables["height_edge_frames"]:
		if order[0] == int(edge_frame):
			_swap(order, 0, 1)
		if order[last] == int(edge_frame):
			_swap(order, last, last - 1)

func _swap(order: Array[int], first: int, second: int) -> void:
	var held = order[first]
	order[first] = order[second]
	order[second] = held
