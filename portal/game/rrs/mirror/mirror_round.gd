class_name RrsMirrorRound
extends RefCounted

const RIGHT_POINTS = 10
const WRONG_POINTS = 5

var sections: Array[int] = []
var answered: Array[bool] = []
var current: int = 0
var earned: int = 0
var answers_given: int = 0
var _right_count: int = 0

static func create(level_row: Dictionary, random: RandomNumberGenerator) -> RrsMirrorRound:
	var dealt = RrsMirrorRound.new()
	dealt._right_count = int(level_row.right_count)
	dealt.sections = RrsMirrorRules.deal(int(level_row.left_count), dealt._right_count, random)
	dealt.answered.resize(dealt.sections.size())
	return dealt

func section() -> int:
	return sections[current]

func answer(left: bool) -> bool:
	if answered[current]:
		return false
	answered[current] = true
	answers_given += 1
	var right = left == RrsMirrorRules.is_left(section(), _right_count)
	if right:
		earned += RIGHT_POINTS
	else:
		earned = maxi(earned - WRONG_POINTS, 0)
	return right

func move_on() -> bool:
	for offset in range(1, sections.size()):
		var candidate = (current + offset) % sections.size()
		if not answered[candidate]:
			current = candidate
			return true
	return false

func is_complete() -> bool:
	return not answered.has(false)

func possible() -> int:
	return sections.size() * RIGHT_POINTS

func stores_result() -> bool:
	return answers_given > 0
