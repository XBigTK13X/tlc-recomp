class_name RrsScienceRound
extends RefCounted

const RIGHT_POINTS = 10
const WRONG_POINTS = 5

var sections: Array[int] = []
var answered: Array[bool] = []
var current: int = 0
var earned: int = 0
var _right_count: int = 0

static func create(level_row: Dictionary, random: RandomNumberGenerator) -> RrsScienceRound:
	var dealt = RrsScienceRound.new()
	dealt._right_count = int(level_row.right_count)
	dealt.sections = RrsMirrorRules.deal(int(level_row.left_count), dealt._right_count, random)
	dealt.answered.resize(dealt.sections.size())
	return dealt

static func restore(level_row: Dictionary, stored: Dictionary) -> RrsScienceRound:
	var total = int(level_row.left_count) + int(level_row.right_count)
	var size = mini(RrsMirrorRules.SECTIONS_PER_ROUND, total)
	var stored_sections: Array = stored.get("sections", [])
	var stored_answered: Array = stored.get("answered", [])
	if stored_sections.size() != size or stored_answered.size() != size:
		return null
	var restored = RrsScienceRound.new()
	for stored_section in stored_sections:
		var number = int(stored_section)
		if number < 1 or number > total or number in restored.sections:
			return null
		restored.sections.append(number)
	restored.answered.assign(stored_answered)
	restored.current = RrsScienceRules.first_open(restored.answered)
	if restored.current < 0:
		return null
	restored.earned = int(stored.get("earned", 0))
	restored._right_count = int(level_row.right_count)
	return restored

func to_store() -> Dictionary:
	return {"sections": sections.duplicate(), "answered": answered.duplicate(), "earned": earned}

func section() -> int:
	return sections[current]

func answer(left: bool) -> bool:
	if answered[current]:
		return false
	answered[current] = true
	var right = left == RrsMirrorRules.is_left(section(), _right_count)
	if right:
		earned += RIGHT_POINTS
	else:
		earned = maxi(earned - WRONG_POINTS, 0)
	return right

func move_on() -> bool:
	var following = RrsScienceRules.next_open(answered, current)
	if following < 0:
		return false
	current = following
	return true

func is_complete() -> bool:
	return not answered.has(false)

func possible() -> int:
	return sections.size() * RIGHT_POINTS

func bonus() -> int:
	return RrsMirrorRules.bonus(earned, possible())
