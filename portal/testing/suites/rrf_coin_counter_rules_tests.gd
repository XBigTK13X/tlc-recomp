extends RefCounted

const Verdict = RrfCoinCounterRules.Verdict
const NOTHING = RrfCoinCounterRules.NOTHING

const SEED = 4343
const DEALS = 40
const STANDS = 4
const KINDS = 4
const COLUMNS = 8
const THING_COUNTS: Array[int] = [11, 12, 14, 12]
const VALUES = [1.0, 5.0, 10.0, 25.0]
const PRESENTS = [{"sheet": "1", "rabbit": "5"}, {"sheet": "2", "rabbit": "6"}, {"sheet": "3", "rabbit": "7"}, {"sheet": "4", "rabbit": "8"}]

func run(runner: Node) -> void:
	_test_deal(runner)
	_test_prices(runner)
	_test_next_thing(runner)
	_test_choose(runner)
	_test_lay_out(runner)
	_test_carry(runner)
	_test_pay(runner)
	_test_check(runner)
	_test_return(runner)
	_test_complete(runner)
	_test_present(runner)
	_test_money(runner)
	_test_speeches(runner)

func _table() -> Dictionary:
	var levels: Array = []
	for level_index in 3:
		var prices: Array = []
		var coins: Array = []
		for stand in STANDS:
			prices.append(range(3).map(func(slot): return range(COLUMNS).map(func(column): return float(_price_of(level_index, stand * 3 + slot, column)))))
			coins.append(range(KINDS).map(func(kind): return range(COLUMNS).map(func(column): return float(_coins_of(stand, kind, column)))))
		levels.append({"prices": prices, "coins": coins})
	return {
		"values": VALUES,
		"levels": levels,
		"presents": PRESENTS,
		"greeting": "100",
		"greeting_ends": ["101", "102", "103"],
		"explain_choosing": ["110", "111"],
		"explain_paying": ["112"],
		"idle_choosing": ["120", "121"],
		"idle_nothing_paid": "122",
		"idle_paid": "123",
		"chosen": ["130", "131", "132"],
		"chosen_next": ["133", "134"],
		"first_choice": "135",
		"praise": "140",
		"too_much": {"plain": "150", "before": ["151", "152"], "after": "153"},
		"money": {"ones": 1000.0, "tens": 2000.0, "hundred": "3000", "one_cent": "3001", "cents": "3002"},
		"show": ["160", "161", "162", "163"],
	}

func _price_of(level_index: int, row: int, column: int) -> int:
	return level_index * 100 + column * 12 + row + 2

func _coins_of(stand: int, kind: int, column: int) -> int:
	return 1 + (stand + kind * 2 + column) % 5

func _pick(seed_value: int) -> RrfRandomPick:
	var random_pick = RrfRandomPick.new()
	random_pick.random.seed = seed_value
	return random_pick

func _rules(level: int = 1, seed_value: int = SEED) -> RrfCoinCounterRules:
	var rules = RrfCoinCounterRules.create(_table(), THING_COUNTS, _pick(seed_value))
	rules.deal(level)
	return rules

func _speeches() -> RrfCoinCounterSpeeches:
	return RrfCoinCounterSpeeches.create(_table(), _pick(SEED))

func _column_of(rules: RrfCoinCounterRules) -> int:
	return floori((rules.price(0) % 100 - 2) / 12.0)

func _pay_amount(rules: RrfCoinCounterRules, amount: int) -> void:
	var left = amount
	for kind in range(KINDS - 1, -1, -1):
		while left >= int(VALUES[kind]) and rules.take(kind):
			rules.pay()
			left -= int(VALUES[kind])

func _rich_rules(price: int = 0) -> RrfCoinCounterRules:
	var table = _table()
	for stand in STANDS:
		for slot in 3 if price > 0 else 0:
			table["levels"][0]["prices"][stand][slot] = range(COLUMNS).map(func(_column): return float(price))
		for kind in KINDS:
			table["levels"][0]["coins"][stand][kind] = range(COLUMNS).map(func(_column): return 16.0)
	var rules = RrfCoinCounterRules.create(table, THING_COUNTS, _pick(SEED))
	rules.deal(1)
	return rules

func _sell(rules: RrfCoinCounterRules, stand: int) -> Verdict:
	rules.choose(stand)
	_pay_amount(rules, rules.price(stand))
	return rules.check()

func _test_deal(runner: Node) -> void:
	var rules = _rules()
	var different = true
	var below_count = true
	var first_shown = true
	var clean = true
	for ii in DEALS:
		rules.deal(1)
		for stand in STANDS:
			var frames: Array = []
			var first = rules.thing(stand)
			for slot in 3:
				frames.append(rules.thing(stand))
				rules.next_thing(stand)
			first_shown = first_shown and rules.thing(stand) == first and frames[0] == first
			different = different and frames[0] != frames[1] and frames[1] != frames[2] and frames[0] != frames[2]
			below_count = below_count and frames.all(func(frame): return frame >= 0 and frame < THING_COUNTS[stand])
			clean = clean and not rules.is_sold(stand)
		clean = clean and rules.chosen() == NOTHING and rules.carried() == NOTHING and rules.paid() == 0
	runner.assert_true(different and below_count, "three different things per stand below its count")
	runner.assert_true(first_shown and clean, "the first thing shows on a clean board")
	rules = _rich_rules()
	runner.assert_true(_sell(rules, 0) == Verdict.RIGHT, "a stand is sold before the next deal")
	rules.choose(1)
	rules.take(0)
	rules.deal(1)
	runner.assert_true(not rules.is_sold(0) and rules.chosen() == NOTHING and rules.carried() == NOTHING and rules.paid() == 0, "a new deal forgets the sale and the choice")

func _board_prices(rules: RrfCoinCounterRules) -> Array:
	var prices: Array = []
	for stand in STANDS:
		for slot in 3:
			prices.append(rules.price(stand))
			rules.next_thing(stand)
	prices.sort()
	return prices

func _test_prices(runner: Node) -> void:
	for level in [1, 2, 3]:
		var rules = _rules(level)
		var one_column = true
		var changes = true
		var previous = -1
		for ii in DEALS:
			rules.deal(level)
			var column = _column_of(rules)
			one_column = one_column and _board_prices(rules) == range(12).map(func(row): return _price_of(level - 1, row, column))
			changes = changes and column != previous
			previous = column
		runner.assert_true(one_column, "the twelve prices are one column of level " + str(level))
		runner.assert_true(changes, "the next deal uses another column on level " + str(level))

func _test_next_thing(runner: Node) -> void:
	var rules = _rich_rules()
	var frames: Array = [rules.thing(2)]
	var prices: Array = [rules.price(2)]
	for ii in 3:
		runner.assert_true(rules.next_thing(2), "the arrow moves on")
		frames.append(rules.thing(2))
		prices.append(rules.price(2))
	runner.assert_true(frames[3] == frames[0] and prices[3] == prices[0], "the things wrap after three")
	runner.assert_true(prices[0] != prices[1] and prices[1] != prices[2], "each thing has its price")
	rules.choose(0)
	runner.assert_true(not rules.next_thing(2) and rules.thing(2) == frames[0], "no arrow while something is chosen")
	_pay_amount(rules, rules.price(0))
	rules.check()
	runner.assert_true(not rules.next_thing(0) and rules.next_thing(2), "no arrow on a sold stand")

func _test_choose(runner: Node) -> void:
	var rules = _rules()
	runner.assert_true(rules.choose(2) and rules.chosen() == 2, "a stand is chosen")
	runner.assert_true(not rules.choose(1) and not rules.choose(2) and rules.chosen() == 2, "no second choice")
	var column = _column_of(rules)
	var held = range(KINDS).map(func(kind): return rules.coins(kind))
	runner.assert_true(held == range(KINDS).map(func(kind): return _coins_of(2, kind, column)), "the coins are the stand's own " + str(held))
	rules = _rich_rules()
	_sell(rules, 2)
	runner.assert_true(rules.is_sold(2) and not rules.choose(2) and rules.chosen() == NOTHING, "a sold stand cannot be chosen")

func _test_lay_out(runner: Node) -> void:
	var rules = _rules()
	rules.choose(1)
	var one_each = true
	var in_range = true
	var never_twice = true
	var previous = null
	var seen = {}
	for ii in DEALS:
		var stacks = rules.lay_out()
		for kind in KINDS:
			one_each = one_each and stacks[kind].size() == rules.coins(kind)
			for offset in stacks[kind]:
				in_range = in_range and offset >= -2 and offset <= 2
				never_twice = never_twice and offset != previous
				previous = offset
				seen[offset] = true
	runner.assert_true(one_each and in_range and seen.size() == 5, "one offset per coin within two")
	runner.assert_true(never_twice, "no offset twice in a row, also across stacks")

func _test_carry(runner: Node) -> void:
	var rules = _rules()
	rules.choose(0)
	var count = rules.coins(1)
	runner.assert_true(rules.take(1) and rules.carried() == 1 and rules.coins(1) == count - 1, "a coin leaves its stack")
	runner.assert_true(not rules.take(2) and not rules.take(1) and rules.carried() == 1, "one coin at a time")
	runner.assert_true(rules.put_back() and rules.carried() == NOTHING and rules.coins(1) == count, "it goes back")
	runner.assert_true(not rules.put_back(), "nothing to put back")
	for ii in count:
		rules.take(1)
		rules.pay()
	runner.assert_true(rules.coins(1) == 0 and not rules.take(1) and rules.carried() == NOTHING, "an empty stack gives nothing")

func _test_pay(runner: Node) -> void:
	var rules = _rich_rules(90)
	rules.choose(0)
	runner.assert_true(rules.pay() == NOTHING and rules.paid() == 0 and rules.paid_coins() == 0, "no coin, no payment")
	var total = 0
	for kind in KINDS:
		rules.take(kind)
		total += int(VALUES[kind])
		runner.assert_true(rules.pay() == kind and rules.paid() == total and rules.paid_coins() == kind + 1 and rules.carried() == NOTHING, "coin " + str(kind) + " is paid")

func _test_check(runner: Node) -> void:
	var rules = _rich_rules(30)
	runner.assert_true(rules.check() == Verdict.SHORT, "nothing chosen is short")
	rules.choose(1)
	_pay_amount(rules, 25)
	runner.assert_true(rules.check() == Verdict.SHORT and rules.paid() == 25 and rules.chosen() == 1 and not rules.is_sold(1), "below the price nothing changes")
	_pay_amount(rules, 5)
	runner.assert_true(rules.check() == Verdict.RIGHT and rules.is_sold(1) and rules.paid() == 0 and rules.chosen() == NOTHING, "the exact price sells")
	runner.assert_true(rules.check() == Verdict.SHORT, "a second check is short")
	rules.choose(2)
	_pay_amount(rules, 25)
	rules.take(2)
	rules.pay()
	runner.assert_true(rules.check() == Verdict.TOO_MUCH and rules.change() == 5 and rules.paid() == 0 and rules.chosen() == 2 and not rules.is_sold(2), "too much keeps the choice")
	runner.assert_true(rules.paid_coins() == 2, "both coins are to come back")
	var stacks = rules.lay_out()
	runner.assert_true(stacks.all(func(stack): return stack.size() == 16) and rules.paid_coins() == 0, "every coin is back in the hand")

func _test_return(runner: Node) -> void:
	for count in [0, 1, 3]:
		var rules = _rich_rules(90)
		rules.choose(0)
		for ii in count:
			rules.take(0)
			rules.pay()
		runner.assert_true(rules.return_coins() == count and rules.paid() == 0 and rules.chosen() == 0, "the cup returns " + str(count) + " coins")

func _test_complete(runner: Node) -> void:
	var rules = _rich_rules(30)
	var complete: Array = [rules.is_complete()]
	for stand in STANDS:
		_sell(rules, stand)
		complete.append(rules.is_complete())
	runner.assert_true(complete == [false, false, false, false, true], "complete after the fourth sale only " + str(complete))

func _test_present(runner: Node) -> void:
	var rules = _rules()
	var rows = [0, 1, 2, 3, 4, 17].map(func(rounds): return rules.present(rounds))
	runner.assert_true(rows == [PRESENTS[0], PRESENTS[1], PRESENTS[2], PRESENTS[3], PRESENTS[0], PRESENTS[0]], "the present goes by the rounds")

func _test_money(runner: Node) -> void:
	var speeches = _speeches()
	var expected = {
		1: [1001, 3001],
		2: [1002, 3002],
		19: [1019, 3002],
		20: [2002, 3002],
		21: [2002, 1001, 3002],
		90: [2009, 3002],
		99: [2009, 1009, 3002],
		100: [3000],
	}
	for amount in expected:
		var clips = speeches.money(amount)
		runner.assert_true(clips == Array(expected[amount], TYPE_INT, "", null), "money for " + str(amount) + " " + str(clips))

func _cycles(lines: Array, count: int) -> bool:
	var distinct = {}
	for line in lines.slice(0, count):
		distinct[line] = true
	return distinct.size() == count and range(count, lines.size()).all(func(index): return lines[index] == lines[index - count])

func _test_speeches(runner: Node) -> void:
	var speeches = _speeches()
	var greetings = range(9).map(func(_index): return speeches.greeting())
	runner.assert_true(greetings.all(func(clips): return clips.size() == 2 and clips[0] == 100) and _cycles(greetings.map(func(clips): return clips[1]), 3), "the greeting cycles three ends")
	runner.assert_true(speeches.explanation(false) == Array([110, 111], TYPE_INT, "", null) and speeches.explanation(true) == Array([112], TYPE_INT, "", null), "two explanations")
	var openers = range(9).map(func(_index): return speeches.chosen(2, false))
	runner.assert_true(openers.all(func(clips): return clips.slice(1) == Array([133, 134, 1002, 3002], TYPE_INT, "", null)) and _cycles(openers.map(func(clips): return clips[0]), 3), "the choice cycles three openers")
	runner.assert_true(speeches.chosen(2, true).back() == 135, "the first choice ends with the hint")
	var refusals = range(6).map(func(_index): return speeches.too_much(2))
	var both = [Array([150], TYPE_INT, "", null), Array([151, 152, 1002, 3002, 153], TYPE_INT, "", null)]
	runner.assert_true(refusals.all(func(clips): return both.has(clips)) and _cycles(refusals, 2), "too much alternates " + str(refusals))
	var idle = range(6).map(func(_index): return speeches.idle(false, 0, 2)[0])
	runner.assert_true(_cycles(idle, 2) and [120, 121].has(idle[0]), "idle while choosing alternates")
	runner.assert_true(speeches.idle(true, 0, 2) == Array([122], TYPE_INT, "", null), "idle with nothing paid")
	runner.assert_true(speeches.idle(true, 1, 2) == Array([123, 1002, 3002], TYPE_INT, "", null), "idle with something paid says the price")
	runner.assert_true(speeches.praise() == Array([140], TYPE_INT, "", null), "praise")
	var shows = range(12).map(func(_index): return speeches.show()[0])
	runner.assert_true(_cycles(shows, 4) and shows.all(func(clip): return clip >= 160 and clip <= 163), "the show cycles four lines")
