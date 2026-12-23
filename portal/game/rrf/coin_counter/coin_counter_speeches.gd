class_name RrfCoinCounterSpeeches
extends RefCounted

const FIRST_TENS_AMOUNT = 20
const LARGEST_AMOUNT = 100
const GREETING_END_SITE = "coin_counter_greeting_end"
const IDLE_SITE = "coin_counter_idle"
const CHOSEN_SITE = "coin_counter_chosen"
const TOO_MUCH_SITE = "coin_counter_too_much"
const SHOW_SITE = "coin_counter_show"

var _table: Dictionary = {}
var _random_pick: RrfRandomPick = null

static func create(table: Dictionary, random_pick: RrfRandomPick) -> RrfCoinCounterSpeeches:
	var speeches = RrfCoinCounterSpeeches.new()
	speeches._table = table
	speeches._random_pick = random_pick
	return speeches

func greeting() -> Array[int]:
	return _clips([_table["greeting"], _drawn(GREETING_END_SITE, "greeting_ends")])

func explanation(paying: bool) -> Array[int]:
	return _clips(_table["explain_paying" if paying else "explain_choosing"])

func idle(paying: bool, paid: int, price: int) -> Array[int]:
	if not paying:
		return _clips([_drawn(IDLE_SITE, "idle_choosing")])
	if paid == 0:
		return _clips([_table["idle_nothing_paid"]])
	return _clips([_table["idle_paid"]]) + money(price)

func chosen(price: int, is_first_choice: bool) -> Array[int]:
	var clips = _clips([_drawn(CHOSEN_SITE, "chosen")] + _table["chosen_next"]) + money(price)
	if is_first_choice:
		clips.append(int(_table["first_choice"]))
	return clips

func too_much(change: int) -> Array[int]:
	var lines: Dictionary = _table["too_much"]
	if _random_pick.pick(TOO_MUCH_SITE, 2) == 0:
		return _clips([lines["plain"]])
	return _clips(lines["before"]) + money(change) + _clips([lines["after"]])

func praise() -> Array[int]:
	return _clips([_table["praise"]])

func show() -> Array[int]:
	return _clips([_drawn(SHOW_SITE, "show")])

func money(amount: int) -> Array[int]:
	var lines: Dictionary = _table["money"]
	if amount == LARGEST_AMOUNT:
		return _clips([lines["hundred"]])
	var clips: Array[int] = []
	var ones = amount
	if amount >= FIRST_TENS_AMOUNT:
		clips.append(int(lines["tens"]) + floori(amount / 10.0))
		ones = amount % 10
	if ones > 0:
		clips.append(int(lines["ones"]) + ones)
	clips.append(int(lines["one_cent" if amount == 1 else "cents"]))
	return clips

func _drawn(site: String, field: String) -> Variant:
	var choices: Array = _table[field]
	return choices[_random_pick.pick(site, choices.size())]

func _clips(keys: Array) -> Array[int]:
	var clips: Array[int] = []
	for key in keys:
		clips.append(int(key))
	return clips
