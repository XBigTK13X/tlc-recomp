class_name RrfWordProblemsRules
extends RefCounted

enum Verdict { NEEDS_NUMBER, RIGHT, WRONG }

const SPEAKER_CUB = "cub"
const SPEAKER_PAPA = "papa"
const SPEAKER_RABBIT = "rabbit"
const SITE_PREFIX = "word_problems_"
const TAKE_AWAY_DRAW = 0
const KIND_COUNT = 6
const PICTURE_COUNT = 8
const BOARD_COUNT = 3
const COLOR_COUNT = 4
const GRAY_COLOR = 4
const ANSWER_COLOR_DRAW = 3
const SIZE_COUNT = 4
const SMALL_SIZE_DRAW = 0
const LARGEST_NUMBER = 19
const TEN = 10
const RIGHTS_PER_ROUND = 4

var _table: Dictionary = {}
var _random_pick: RrfRandomPick = null
var _problem: RrfWordProblemsProblem = null
var _board = 0
var _entry = 0
var _clears_on_type = false
var _right_count = 0
var _reward_due = false

static func create(table: Dictionary, random_pick: RrfRandomPick) -> RrfWordProblemsRules:
	var rules = RrfWordProblemsRules.new()
	rules._table = table
	rules._random_pick = random_pick
	return rules

func deal(level: int, rounds: int) -> void:
	var dealt = RrfWordProblemsProblem.new()
	_entry = 0
	_clears_on_type = false
	_reward_due = false
	dealt.kind = _draw("kind", KIND_COUNT)
	dealt.picture = rounds if rounds < PICTURE_COUNT else _draw("picture", PICTURE_COUNT)
	_board = (_board + 1) % BOARD_COUNT
	dealt.board = _board
	dealt.takes_away = _draw("operation", 2) == TAKE_AWAY_DRAW
	if dealt.takes_away:
		_deal_take(dealt, level)
	else:
		_deal_add(dealt, level)
	_deal_colors(dealt)
	_problem = dealt

func problem() -> RrfWordProblemsProblem:
	return _problem

func groups() -> Array[Dictionary]:
	var listed: Array[Dictionary] = []
	if _problem.takes_away:
		listed.append({"count": _problem.amounts[1], "color": _problem.colors[1]})
		listed.append({"count": _problem.answer, "color": _problem.answer_color})
		return listed
	for ii in _problem.amounts.size():
		listed.append({"count": _problem.amounts[ii], "color": _problem.colors[ii]})
	return listed

func ringed(reveal: int) -> Array[int]:
	var indexes: Array[int] = []
	if reveal < 0 or reveal >= _problem.amounts.size():
		return indexes
	if not _problem.takes_away:
		indexes.append(reveal)
	elif reveal == 0:
		indexes.assign([0, 1])
	else:
		indexes.append(0)
	return indexes

func story() -> Array[Dictionary]:
	return _take_story() if _problem.takes_away else _add_story()

func new_story() -> Array[Dictionary]:
	return _speech([_line(SPEAKER_CUB, _any("new_story"))])

func entry() -> int:
	return _entry

func step(amount: int) -> void:
	if amount > 0:
		_entry = 1 if _entry >= LARGEST_NUMBER else _entry + 1
	elif amount < 0:
		_entry = LARGEST_NUMBER if _entry <= 1 else _entry - 1

func type_digit(digit: int) -> void:
	_clear_handed_in()
	if _entry == 0:
		_entry = digit
	elif _entry == 1:
		_entry = TEN + digit

func erase() -> void:
	_clear_handed_in()
	_entry = 0 if _entry < TEN else 1

func confirm() -> Verdict:
	if _entry == 0:
		return Verdict.NEEDS_NUMBER
	_clears_on_type = true
	if _entry != _problem.answer:
		return Verdict.WRONG
	_right_count += 1
	if _right_count == RIGHTS_PER_ROUND:
		_right_count = 0
		_reward_due = true
	return Verdict.RIGHT

func verdict_speech(verdict: Verdict) -> Array[Dictionary]:
	if verdict == Verdict.NEEDS_NUMBER:
		return _speech([_line(SPEAKER_PAPA, _table["help"])])
	if verdict == Verdict.RIGHT:
		return _speech([_number(SPEAKER_PAPA, _problem.answer), _line(SPEAKER_PAPA, _any("praise"))])
	var wrong: Dictionary = _table["wrong"]
	var amounts = _problem.amounts
	if not _problem.takes_away and _entry == amounts[0] - amounts[1]:
		return _speech([_line(SPEAKER_PAPA, wrong["took_away"])])
	if _problem.takes_away and _entry == amounts[0] + amounts[1]:
		return _speech([_line(SPEAKER_PAPA, wrong["added"])])
	var direction = "too_high" if _entry > _problem.answer else "too_low"
	return _speech([_number(SPEAKER_PAPA, _entry), _line(SPEAKER_PAPA, wrong[direction])])

func reward_due() -> bool:
	return _reward_due

func reward_speech(speaker: String) -> Array[Dictionary]:
	return _speech([_line(speaker, _table["rewards"][_problem.picture][speaker])])

func greeting(first_visit: bool) -> Array[Dictionary]:
	if first_visit:
		return _speech(_table["first_visit"].map(func(clip): return _line(SPEAKER_PAPA, clip)))
	return _speech([_line(SPEAKER_PAPA, _any("greetings")), _line(SPEAKER_CUB, _table["greeting_end"])])

func between() -> Array[Dictionary]:
	return _speech([_line(SPEAKER_PAPA, _any("between"))])

func _deal_add(dealt: RrfWordProblemsProblem, level: int) -> void:
	var suffix = "_%d_add" % level
	if level == 1:
		dealt.answer = _draw("answer" + suffix, 8) + 2
	elif level == 2:
		dealt.answer = _draw("answer" + suffix, 10) + TEN
	elif _draw("size" + suffix, SIZE_COUNT) == SMALL_SIZE_DRAW:
		dealt.answer = _draw("answer" + suffix + "_small", 7) + 3
	else:
		dealt.answer = _draw("answer" + suffix, 10) + TEN
	if level < 3:
		var addend = _draw("first" + suffix, dealt.answer - 1) + 1
		dealt.amounts.assign([addend, dealt.answer - addend])
		return
	var first = _draw("first" + suffix, dealt.answer - 2) + 1
	var second = _draw("second" + suffix, dealt.answer - first - 1) + 1
	dealt.amounts.assign([first, second, dealt.answer - first - second])

func _deal_take(dealt: RrfWordProblemsProblem, level: int) -> void:
	var suffix = "_%d_take" % level
	var start = 0
	var taken = 0
	if level == 1:
		start = _draw("start" + suffix, 7) + 3
		taken = _draw("taken" + suffix, start - 2) + 2
	elif level == 2:
		start = _draw("start" + suffix, 8) + 12
		taken = _draw("taken" + suffix, start - 11) + 2
	else:
		start = _draw("start" + suffix, 9) + 11
		taken = _draw("taken" + suffix, start - 2) + 2
	dealt.amounts.assign([start, taken])
	dealt.answer = start - taken

func _deal_colors(dealt: RrfWordProblemsProblem) -> void:
	var drawn: Array[int] = []
	while drawn.size() < COLOR_COUNT:
		var color = _draw("color", COLOR_COUNT)
		if not drawn.has(color):
			drawn.append(color)
	dealt.colors.assign(drawn.slice(0, dealt.amounts.size()))
	dealt.answer_color = drawn[ANSWER_COLOR_DRAW]
	if dealt.takes_away:
		dealt.colors[0] = GRAY_COLOR
	else:
		dealt.answer_color = GRAY_COLOR

func _add_story() -> Array[Dictionary]:
	var add: Dictionary = _table["add"]
	var names: Dictionary = _table["kinds"][_problem.kind]
	var lines: Array = []
	for ii in _problem.amounts.size():
		var amount = _problem.amounts[ii]
		lines.append(_line(SPEAKER_CUB, add["openers"][mini(ii, 1)]))
		lines.append({"reveal": ii})
		lines.append(_number(SPEAKER_CUB, amount))
		lines.append(_color(_problem.colors[ii]))
		lines.append(_line(SPEAKER_CUB, names["singular" if amount == 1 else "plural"]))
	lines.append({"reveal": _problem.amounts.size()})
	lines.append(_gesture("open"))
	lines.append(_line(SPEAKER_CUB, add["questions"][_draw("question_add", add["questions"].size())]))
	lines.append(_gesture("close"))
	lines.append(_line(SPEAKER_PAPA, add["close"]))
	return _speech(lines)

func _take_story() -> Array[Dictionary]:
	var take: Dictionary = _table["take"]
	var plural = _line(SPEAKER_CUB, _table["kinds"][_problem.kind]["plural"])
	var lines: Array = [
		_line(SPEAKER_CUB, take["opener"]),
		{"reveal": 0},
		_number(SPEAKER_CUB, _problem.amounts[0]),
		plural,
		_line(SPEAKER_CUB, take["after_start"][0]),
		_line(SPEAKER_CUB, take["after_start"][1]),
		{"reveal": 1},
		_number(SPEAKER_CUB, _problem.amounts[1]),
		_line(SPEAKER_CUB, take["after_taken"]),
		plural.duplicate(),
		_line(SPEAKER_CUB, take["before_color"]),
		_color(_problem.colors[1]),
		{"reveal": 2},
	]
	var question: Array = take["questions"][_draw("question_take", take["questions"].size())]
	lines.append_array([
		_gesture("open"),
		_line(SPEAKER_CUB, question[0]),
		_gesture("close"),
		_color(_problem.answer_color),
		plural.duplicate(),
		_gesture("open"),
		_line(SPEAKER_CUB, question[1]),
		_line(SPEAKER_PAPA, take["close"]),
		_gesture("close"),
	])
	return _speech(lines)

func _clear_handed_in() -> void:
	if _clears_on_type:
		_entry = 0
		_clears_on_type = false

func _draw(site: String, count: int) -> int:
	return _random_pick.pick(SITE_PREFIX + site, count)

func _any(field: String) -> String:
	var clips: Array = _table[field]
	return clips[_draw(field, clips.size())]

func _line(speaker: String, clip: String) -> Dictionary:
	return {"speaker": speaker, "clip": clip}

func _number(speaker: String, number: int) -> Dictionary:
	return _line(speaker, str(int(_table[speaker + "_numbers"]) + number))

func _color(color: int) -> Dictionary:
	return _line(SPEAKER_CUB, _table["colors"][color])

func _gesture(gesture_name: String) -> Dictionary:
	return {"gesture": _table["gestures"][gesture_name]}

func _speech(lines: Array) -> Array[Dictionary]:
	var speech: Array[Dictionary] = []
	speech.assign(lines)
	return speech
