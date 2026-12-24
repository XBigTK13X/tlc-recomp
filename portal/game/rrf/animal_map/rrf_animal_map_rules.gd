class_name RrfAnimalMapRules
extends RefCounted

const FIELD_HABITAT_COUNT = "habitat_count"
const FIELD_SINGLE_SET_HABITAT = "single_set_habitat"
const FIELD_SOLVED_FOR_CLASS_TWO = "solved_for_class_two"
const FIELD_WRONG_SOUND = "wrong_sound"
const FIELD_RIGHT_SOUND = "right_sound"
const FIELD_WRONG = "wrong"
const FIELD_RIGHT = "right"
const FIELD_SOLVED = "solved"
const FIELD_HABITAT_CLIPS = "habitat_clips"
const FIELD_SET_CLIPS = "set_clips"
const FIELD_CROOK_LEFT = "crook_left"
const FIELD_TIP_SHOWN = "tip_shown"
const FIELD_ANIMAL_SHIFT = "animal_shift"
const FIELD_PUSHES = "pushes"
const HABITAT_SITE = "animal_map_habitat"
const RIGHT_SITE = "animal_map_right"
const WRONG_SITE = "animal_map_wrong"
const SOLVED_SITE = "animal_map_solved"
const SETS_PER_HABITAT = 2
const RIGHT_ANIMAL = 0
const CROOK_STEP = 50
const CROOK_PAST_CENTER = 15
const CROOK_ABOVE_FOOT = 50

var _table: Dictionary = {}
var _random_pick: RrfRandomPick = null
var _habitat = 0
var _set_number = 0

static func create(table: Dictionary, random_pick: RrfRandomPick) -> RrfAnimalMapRules:
	var rules = RrfAnimalMapRules.new()
	rules._table = table
	rules._random_pick = random_pick
	return rules

static func set_for(habitat_number: int, solved: int, threshold: int, single_set_habitat: int) -> int:
	var is_second = solved >= threshold and habitat_number != single_set_habitat
	return habitat_number * SETS_PER_HABITAT + (1 if is_second else 0)

static func ranks(boxes: Array[Rect2i]) -> Array[int]:
	var order = range(boxes.size())
	order.sort_custom(func(first, second):
		return boxes[first].end.y < boxes[second].end.y or (boxes[first].end.y == boxes[second].end.y and first < second))
	var result: Array[int] = []
	result.resize(boxes.size())
	for rank in order.size():
		result[order[rank]] = rank
	return result

static func goal_of(box: Rect2i) -> Vector2i:
	return Vector2i(box.position.x + box.size.x / 2 + CROOK_PAST_CENTER, box.end.y - CROOK_ABOVE_FOOT)

static func pull_steps(box: Rect2i, crook_width: int, tip_width: int) -> Array:
	var goal = goal_of(box).x
	var course = {"right": goal - (goal / CROOK_STEP + 1) * CROOK_STEP, "tip_shown": false, "shift": 0}
	var steps: Array = []
	var record = func(pushes: bool):
		steps.append({FIELD_CROOK_LEFT: course.right - crook_width, FIELD_TIP_SHOWN: course.tip_shown, FIELD_ANIMAL_SHIFT: course.shift, FIELD_PUSHES: pushes})
	record.call(false)
	while course.right < goal:
		course.right += CROOK_STEP
		record.call(false)
	course.right += tip_width
	record.call(true)
	course.right -= tip_width
	course.tip_shown = true
	record.call(false)
	while course.right > -box.size.x:
		course.right -= CROOK_STEP
		course.shift -= CROOK_STEP
		record.call(false)
	record.call(false)
	return steps

func deal(solved: int) -> void:
	_habitat = _random_pick.pick(HABITAT_SITE, int(_table[FIELD_HABITAT_COUNT]))
	_set_number = set_for(_habitat, solved, int(_table[FIELD_SOLVED_FOR_CLASS_TWO]), int(_table[FIELD_SINGLE_SET_HABITAT]))

func habitat() -> int:
	return _habitat

func set_number() -> int:
	return _set_number

func is_right(animal: int) -> bool:
	return animal == RIGHT_ANIMAL

func answer_clips(right: bool) -> Array[String]:
	var sound = str(_table[FIELD_RIGHT_SOUND if right else FIELD_WRONG_SOUND])
	var voices: Array = _table[FIELD_RIGHT if right else FIELD_WRONG]
	var voice = str(voices[_random_pick.pick(RIGHT_SITE if right else WRONG_SITE, voices.size())])
	var subject = str(_table[FIELD_SET_CLIPS][_set_number] if right else _table[FIELD_HABITAT_CLIPS][_habitat])
	var clips: Array[String] = [sound, voice, subject]
	return clips

func solved_clip() -> String:
	var voices: Array = _table[FIELD_SOLVED]
	return str(voices[_random_pick.pick(SOLVED_SITE, voices.size())])
