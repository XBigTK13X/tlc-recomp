class_name Rr3DialogRules
extends RefCounted

enum SecondInstruction { STORY = 1, MYSTERY = 2, CARTOON = 3 }

static func level_instruction_index(activity: int, level: int) -> int:
	return activity * Rr3Assets.ACTIVITY_LEVEL_COUNT + level

static func level_instruction_due(mask: int, activity: int, level: int) -> bool:
	return mask & (1 << level_instruction_index(activity, level)) == 0

static func mark_level_instruction(mask: int, activity: int, level: int) -> int:
	return mask | (1 << level_instruction_index(activity, level))

static func second_instruction_due(mask: int, kind: SecondInstruction) -> bool:
	return mask & (1 << kind) == 0

static func mark_second_instruction(mask: int, kind: SecondInstruction) -> int:
	return mask | (1 << kind)
