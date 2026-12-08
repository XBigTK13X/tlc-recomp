extends RefCounted

const LETTERS = "bcdfghjklm"
const PAIR_COUNT = 43
const SHARED_PAIRS = 6
const BLOCKED_PAIRS = [30, 31, 32, 33, 34, 35, 36, 37, 38]
const GROUP_COUNT = 4
const PART_COUNT = 13
const PATTERN_COUNT = 26

static func nonsense(prefix: String, index: int) -> String:
	return prefix + LETTERS[index / LETTERS.length()] + LETTERS[index % LETTERS.length()]

static func synthetic_tables() -> Dictionary:
	var pairs: Array = []
	for ii in PAIR_COUNT:
		var first = "qzz" if ii < SHARED_PAIRS else nonsense("qa", ii)
		pairs.append([first, nonsense("qo", ii)])
	var families: Array = []
	var fragments: Array = []
	for group_index in GROUP_COUNT:
		families.append(_family(group_index))
		var next_group = (group_index + 1) % GROUP_COUNT
		fragments.append([_own_part(next_group, 5), _own_part(next_group, 6)])
	var patterns: Array = []
	var legal: Array = []
	for ii in PATTERN_COUNT:
		patterns.append({"sound_id": ii, "word": nonsense("v", ii)})
		legal.append(["bab", "cec", "did", "fof"])
	return {
		"word_mine_compound_pairs": pairs,
		"word_mine_blocked_words": BLOCKED_PAIRS.map(func(pair_index): return nonsense("qo", pair_index)),
		"word_mine_family_words": {"level_1": families, "level_2": families},
		"word_mine_family_fragments": {"level_1": fragments, "level_2": fragments},
		"word_mine_patterns": patterns,
		"word_mine_legal_words": legal,
	}

static func _label(group_index: int) -> String:
	return nonsense("x", group_index)

static func _own_part(group_index: int, part_index: int) -> String:
	return nonsense("z", group_index * PART_COUNT + part_index)

static func _family(group_index: int) -> Array:
	var previous_group = (group_index + GROUP_COUNT - 1) % GROUP_COUNT
	var parts: Array = []
	for ii in PART_COUNT:
		parts.append(_own_part(group_index, ii))
	parts[10] = _label(previous_group)
	parts[11] = _own_part(previous_group, 0)
	parts[12] = _label(previous_group) + _own_part(previous_group, 1)
	var records: Array = [{"sound_id": 0, "word": _label(group_index)}]
	for part in parts:
		records.append({"sound_id": 0, "word": part})
		records.append({"sound_id": 0, "word": _label(group_index) + part})
	return records
