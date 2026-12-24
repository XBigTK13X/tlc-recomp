class_name RrfFeelingsRules
extends RefCounted

const FIGURE_COUNT = 3
const FORM_COUNT = 2
const HAND_STEP_COUNT = 10
const REMOVED = -1
const FIELD_CLASSES = "classes"
const FIELD_CLASS_TWO_SOLVED = "solved_for_class_two"
const FIELD_OPENINGS = "question_openings"
const FIELD_REQUESTS = "question_requests"
const FIELD_ASK_AGAIN = "ask_again"
const FIELD_NAMES = "names"
const FIELD_DESCRIPTIONS = "descriptions"
const FIELD_WRONG_OPENINGS = "wrong_openings"
const FIELD_WRONG_DESCRIBES = "wrong_describes"
const FIELD_WRONG_NAMES = "wrong_names"
const FIELD_RIGHT = "right"
const FIELD_BEFORE = "before"
const FIELD_AFTER = "after"
const POSITION_SITE = "feelings_position"
const FORM_SITE = "feelings_form"
const OPENING_SITE = "feelings_opening"
const REQUEST_SITE = "feelings_request"
const RIGHT_SITE = "feelings_right"
const WRONG_SITE = "feelings_wrong"
const WRONG_END_SITE = "feelings_wrong_end"

var _table: Dictionary = {}
var _random_pick: RrfRandomPick = null
var _random: RandomNumberGenerator = null
var _feelings: Array[int] = []
var _wanted = 0
var _form = 0

static func create(table: Dictionary, random_pick: RrfRandomPick, random: RandomNumberGenerator) -> RrfFeelingsRules:
	var rules = RrfFeelingsRules.new()
	rules._table = table
	rules._random_pick = random_pick
	rules._random = random
	return rules

static func feeling_class(solved: int, threshold: int) -> int:
	return 0 if solved < threshold else 1

static func hand_step(start: Vector2i, goal: Vector2i) -> Vector2i:
	return (goal - start) / HAND_STEP_COUNT

func deal(solved: int) -> void:
	var class_index = feeling_class(solved, int(_table[FIELD_CLASS_TWO_SOLVED]))
	var remaining: Array = _table[FIELD_CLASSES][class_index].duplicate()
	_feelings.clear()
	for ii in FIGURE_COUNT:
		_feelings.append(int(remaining.pop_at(_random.randi_range(0, remaining.size() - 1))))
	_wanted = _random_pick.pick(POSITION_SITE, FIGURE_COUNT)
	_form = _random_pick.pick(FORM_SITE, FORM_COUNT)

func feeling_at(figure: int) -> int:
	return _feelings[figure]

func wanted_figure() -> int:
	return _wanted

func is_right(figure: int) -> bool:
	return figure == _wanted

func remove(figure: int) -> void:
	_feelings[figure] = REMOVED

func question_clips() -> Array[String]:
	var clips: Array[String] = []
	var opening = _drawn(FIELD_OPENINGS, OPENING_SITE)
	if opening != "":
		clips.append(opening)
	clips.append(_drawn(FIELD_REQUESTS, REQUEST_SITE))
	clips.append(_description())
	return clips

func ask_again_clips() -> Array[String]:
	return [str(_table[FIELD_ASK_AGAIN]), _description()]

func answer_clips(figure: int) -> Array[String]:
	if is_right(figure):
		var variants: Array = _table[FIELD_RIGHT]
		var variant: Dictionary = variants[_random_pick.pick(RIGHT_SITE, variants.size())]
		var right_clips: Array[String] = [str(variant[FIELD_BEFORE]), _name(figure)]
		if str(variant[FIELD_AFTER]) != "":
			right_clips.append(str(variant[FIELD_AFTER]))
		return right_clips
	var clips: Array[String] = [_drawn(FIELD_WRONG_OPENINGS, WRONG_SITE), _name(figure)]
	if _random_pick.pick(WRONG_END_SITE, FORM_COUNT) == 0:
		clips.append(str(_table[FIELD_WRONG_DESCRIBES]))
		clips.append(_description())
	else:
		clips.append(str(_table[FIELD_WRONG_NAMES]))
		clips.append(_name(_wanted))
	return clips

func _drawn(field: String, site: String) -> String:
	var choices: Array = _table[field]
	return str(choices[_random_pick.pick(site, choices.size())])

func _name(figure: int) -> String:
	return str(_table[FIELD_NAMES][_feelings[figure]])

func _description() -> String:
	return str(_table[FIELD_DESCRIPTIONS][_form][_feelings[_wanted]])
