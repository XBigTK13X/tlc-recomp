class_name RrfCoinCounterRules
extends RefCounted

enum Verdict { SHORT, RIGHT, TOO_MUCH }

const NOTHING = -1
const THINGS_PER_STAND = 3
const SWAP_COUNT = 1024
const OFFSET_COUNT = 5
const OFFSET_MIDDLE = 2
const FIELD_VALUES = "values"
const FIELD_LEVELS = "levels"
const FIELD_PRICES = "prices"
const FIELD_COINS = "coins"
const FIELD_PRESENTS = "presents"
const THING_SITE = "coin_counter_thing"
const COLUMN_SITE = "coin_counter_column"
const FIRST_STAND_SITE = "coin_counter_first_stand"
const SECOND_STAND_SITE = "coin_counter_second_stand"
const FIRST_THING_SITE = "coin_counter_first_thing"
const SECOND_THING_SITE = "coin_counter_second_thing"
const OFFSET_SITE = "coin_counter_offset"

var _table: Dictionary = {}
var _thing_counts: Array[int] = []
var _random_pick: RrfRandomPick = null
var _things: Array[Array] = []
var _prices: Array[Array] = []
var _stand_coins: Array[Array] = []
var _shown: Array[int] = []
var _sold: Array[bool] = []
var _hand: Array[int] = []
var _chosen: int = NOTHING
var _carried: int = NOTHING
var _paid: int = 0
var _paid_coins: int = 0
var _change: int = 0
var _previous_offset: Variant = null

static func create(table: Dictionary, thing_counts: Array[int], random_pick: RrfRandomPick) -> RrfCoinCounterRules:
	var rules = RrfCoinCounterRules.new()
	rules._table = table
	rules._thing_counts = thing_counts
	rules._random_pick = random_pick
	return rules

func deal(level: int) -> void:
	var level_table: Dictionary = _table[FIELD_LEVELS][level - 1]
	_chosen = NOTHING
	_carried = NOTHING
	_paid = 0
	_paid_coins = 0
	_change = 0
	_deal_things()
	_shown.clear()
	_shown.resize(_thing_counts.size())
	_sold.clear()
	_sold.resize(_thing_counts.size())
	_hand.clear()
	_hand.resize(_table[FIELD_VALUES].size())
	var column = _random_pick.pick(COLUMN_SITE, level_table[FIELD_PRICES][0][0].size())
	_prices.clear()
	_stand_coins.clear()
	for stand in _thing_counts.size():
		_prices.append(level_table[FIELD_PRICES][stand].map(func(row): return int(row[column])))
		_stand_coins.append(level_table[FIELD_COINS][stand].map(func(row): return int(row[column])))
	_swap_prices()

func thing(stand: int) -> int:
	return _things[stand][_shown[stand]]

func next_thing(stand: int) -> bool:
	if _sold[stand] or _chosen != NOTHING:
		return false
	_shown[stand] = (_shown[stand] + 1) % THINGS_PER_STAND
	return true

func price(stand: int) -> int:
	return _prices[stand][_shown[stand]]

func is_sold(stand: int) -> bool:
	return _sold[stand]

func is_complete() -> bool:
	return not _sold.has(false)

func choose(stand: int) -> bool:
	if _sold[stand] or _chosen != NOTHING:
		return false
	_chosen = stand
	_refill()
	return true

func chosen() -> int:
	return _chosen

func coins(kind: int) -> int:
	return _hand[kind]

func lay_out() -> Array[Array]:
	if _chosen != NOTHING:
		_refill()
	var stacks: Array[Array] = []
	for kind in _hand.size():
		var offsets: Array[int] = []
		if _chosen != NOTHING:
			for ii in _hand[kind]:
				offsets.append(_draw_offset())
		stacks.append(offsets)
	return stacks

func take(kind: int) -> bool:
	if _carried != NOTHING or _hand[kind] <= 0:
		return false
	_hand[kind] -= 1
	_carried = kind
	return true

func carried() -> int:
	return _carried

func put_back() -> bool:
	if _carried == NOTHING:
		return false
	_hand[_carried] += 1
	_carried = NOTHING
	return true

func pay() -> int:
	var kind = _carried
	if kind != NOTHING:
		_paid += int(_table[FIELD_VALUES][kind])
		_paid_coins += 1
		_carried = NOTHING
	return kind

func paid() -> int:
	return _paid

func paid_coins() -> int:
	return _paid_coins

func check() -> Verdict:
	if _chosen == NOTHING or _paid < price(_chosen):
		return Verdict.SHORT
	var excess = _paid - price(_chosen)
	_paid = 0
	if excess == 0:
		_sold[_chosen] = true
		_chosen = NOTHING
		return Verdict.RIGHT
	_change = excess
	return Verdict.TOO_MUCH

func return_coins() -> int:
	_paid = 0
	return _paid_coins

func change() -> int:
	return _change

func present(rounds: int) -> Dictionary:
	var presents: Array = _table[FIELD_PRESENTS]
	return presents[rounds] if rounds < presents.size() else presents[0]

func _deal_things() -> void:
	_things.clear()
	for stand in _thing_counts.size():
		var frames: Array[int] = []
		while frames.size() < THINGS_PER_STAND:
			var frame = _random_pick.pick(THING_SITE, _thing_counts[stand])
			if not frames.has(frame):
				frames.append(frame)
		_things.append(frames)

func _swap_prices() -> void:
	for ii in SWAP_COUNT:
		var first_stand = _random_pick.pick(FIRST_STAND_SITE, _prices.size())
		var second_stand = _random_pick.pick(SECOND_STAND_SITE, _prices.size())
		var first_thing = _random_pick.pick(FIRST_THING_SITE, THINGS_PER_STAND)
		var second_thing = _random_pick.pick(SECOND_THING_SITE, THINGS_PER_STAND)
		var held: int = _prices[first_stand][first_thing]
		_prices[first_stand][first_thing] = _prices[second_stand][second_thing]
		_prices[second_stand][second_thing] = held

func _refill() -> void:
	for kind in _hand.size():
		_hand[kind] = _stand_coins[_chosen][kind]
	_carried = NOTHING
	_paid = 0
	_paid_coins = 0

func _draw_offset() -> int:
	var offset = _random_pick.pick(OFFSET_SITE, OFFSET_COUNT) - OFFSET_MIDDLE
	while offset == _previous_offset:
		offset = _random_pick.pick(OFFSET_SITE, OFFSET_COUNT) - OFFSET_MIDDLE
	_previous_offset = offset
	return offset
