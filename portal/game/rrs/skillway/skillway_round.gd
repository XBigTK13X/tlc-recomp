class_name RrsSkillwayRound
extends RefCounted

var slots: Array[int] = []
var earned = 0
var possible = 0
var wrong_count = 0
var pieces_caught = 0
var _gone: Dictionary = {}

func _init(dealt: Array[int]) -> void:
	slots = dealt
	possible = RrsSkillwayRules.fitting_count(dealt) * RrsSkillwayRules.FITTING_POINTS

func is_there(slot: int) -> bool:
	return slot >= 0 and slot < slots.size() and slots[slot] >= 0 and not _gone.has(slot)

func take(slot: int) -> int:
	if not is_there(slot):
		return 0
	_gone[slot] = true
	if RrsSkillwayRules.fits(slots[slot]):
		earned += RrsSkillwayRules.FITTING_POINTS
		return RrsSkillwayRules.FITTING_POINTS
	wrong_count += 1
	earned = maxi(earned + RrsSkillwayRules.WRONG_POINTS, 0)
	return RrsSkillwayRules.WRONG_POINTS

func catch_bonus() -> void:
	pieces_caught += 1
	earned += RrsSkillwayRules.BONUS_PIECE_POINTS
	possible += RrsSkillwayRules.BONUS_PIECE_POINTS

func bonus() -> int:
	return RrsSkillwayRules.bonus_points(earned, wrong_count, possible)
