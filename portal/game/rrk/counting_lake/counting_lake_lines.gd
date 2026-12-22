class_name RrkCountingLakeLines
extends RefCounted

enum Judge { EMPTY, RIGHT, TOO_MANY, TOO_FEW, WRONG_KIND, NOT_CLOSE, WRONG_GROUP, WRONG_NUMBER, MORE_GROUPS }

const SINGULAR = ["CAN", "BOX", "BOTTLE"]
const PLURAL = ["CANS", "BOXES", "BOTTLES"]
const CORRECT_VARIANTS = 2

const REWARDS = {
	1: {
		2: ["RRREWARDRAFT", "MATTHANKS", "RRREWARDRAFTLIST", "MATREWARDNEEDPADDLES", "RRREWARDFIND"],
		4: ["RRREWARDPADDLES", "MATGREAT"],
		6: ["RRREWARDLIFESAVER", "MATREWARDNEEDONE"],
	},
	2: {
		2: ["RRREWARDPONCHO", "MATREWARDRAIN"],
		4: ["RRREWARDSWIMSUIT", "MATREWARDFITONE"],
		6: ["RRREWARDWHISTLE", "MATREWARDUSE"],
	},
	3: {
		2: ["RRREWARDMASK", "MATTHANKS"],
		4: ["RRREWARDSNORKLE", "MATREWARDSWIM"],
		6: ["RRREWARDFINS", "MATREWARDSNORKLE"],
	},
	4: {
		2: ["RRREWARDSUNSCREEN", "MATREWARDNEEDTHAT"],
		4: ["RRREWARDTOWELS", "MATTHANKS"],
		6: ["RRREWARDCOMPASS", "MATTHANKSREADER"],
	},
}

static func word(kind: int, count: int) -> String:
	return SINGULAR[kind] if count == 1 else PLURAL[kind]

static func prompt_lines(round: RrkCountingLakeRound) -> Array[String]:
	var lines: Array[String] = []
	match round.level:
		1:
			lines.append("MATFIND")
			lines.append("MAT%d%s" % [round.target, word(round.kind, round.target)])
		2:
			lines.append("MATFINDGROUPS")
			lines.append("MAT%d%s" % [round.size, word(round.kind, round.size)])
		3:
			lines.append("MATFINDGROUPS")
			lines.append("MAT%d" % round.size)
		_:
			lines.append("MATLETSMAKEGROUP")
			lines.append("MAT%d%s" % [round.total, word(round.kind, round.total)])
	return lines

static func instruction_lines(level: int, speed: int) -> Array[String]:
	var lines: Array[String] = []
	match level:
		1:
			lines.append("MATINSPICKUP")
		2:
			lines.append("MATINSPICKUPGROUP")
			lines.append("MATINSPICKUPGROUPEX")
		3:
			lines.append("MATINSFINDGROUPS")
			lines.append("MATINSFINDGROUPSEX")
		_:
			lines.append("MATINSMAKEOWNGROUP")
			lines.append("MATINSMAKEOWNGROUPEX")
	lines.append("MATINSCLICKONNET")
	if speed > 0:
		lines.append("MATINSHURRY")
	return lines

static func feedback_lines(round: RrkCountingLakeRound, result: int, variant: int) -> Array[String]:
	var lines: Array[String] = []
	var group_level = round.level == 4
	match result:
		Judge.EMPTY:
			lines.append("RRCLICK")
		Judge.RIGHT:
			lines.append("MATCORRECT%d" % (variant % CORRECT_VARIANTS + 1))
		Judge.TOO_MANY:
			lines.append("MATWRONGGROUPBIG" if group_level else "MATWRONGTOOMANY")
		Judge.TOO_FEW:
			lines.append("MATWRONGGROUPSMALL" if group_level else "MATWRONGNOTENOUGH")
		Judge.NOT_CLOSE:
			lines.append("MATWRONGNOTCLOSE")
		Judge.WRONG_KIND:
			if group_level:
				lines.append("MATHELPGROUP2")
				lines.append("MAT%d%s" % [round.total, word(round.kind, round.total)])
			else:
				lines.append("MATHELP%s" % PLURAL[round.kind])
		Judge.WRONG_GROUP:
			lines.append("MATWRONGGROUP")
			lines.append("MAT%d%s" % [round.total, word(round.kind, round.total)])
		Judge.WRONG_NUMBER:
			lines.append("MATWRONGNUMBER")
			lines.append("MATPUTBACKGROUP")
		Judge.MORE_GROUPS:
			lines.append("MATWRONGMOREGROUPS1")
			if round.level == 3:
				lines.append("MAT%d" % round.size)
			else:
				lines.append("MAT%d%s" % [round.size, word(round.kind, round.size)])
			lines.append("MATWRONGMOREGROUPS2")
	return lines

static func count_lines(round: RrkCountingLakeRound, boat: Array, random: RandomNumberGenerator) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	if round.level == 1:
		for index in range(boat.size()):
			lines.append({"line": _number_line(index + 1, random), "outline": index})
		if not boat.is_empty():
			lines.append({"line": "RR" + word(round.kind, boat.size()), "outline": boat.size() - 1})
		return lines
	if round.level == 4 and boat.size() >= 2:
		lines.append({"line": _number_line(round.first, random), "outline": 0})
		lines.append({"line": "RR" + word(round.kind, round.first), "outline": 0})
		lines.append({"line": "RRAND", "outline": -1})
		lines.append({"line": _number_line(round.second, random), "outline": 1})
		lines.append({"line": "RR" + word(round.kind, round.second), "outline": 1})
		lines.append({"line": "RRMAKESGROUPOF", "outline": -1})
		lines.append({"line": _number_line(round.total, random), "outline": -1})
		lines.append({"line": "RR" + word(round.kind, round.total), "outline": -1})
	return lines

static func reward_lines(level: int, stage: int) -> Array[String]:
	var lines: Array[String] = []
	if REWARDS.has(level) and REWARDS[level].has(stage):
		lines.assign(REWARDS[level][stage])
	return lines

static func _number_line(number: int, random: RandomNumberGenerator) -> String:
	return "RR%d%s" % [number, "A" if random.randi_range(0, 1) == 0 else "B"]
