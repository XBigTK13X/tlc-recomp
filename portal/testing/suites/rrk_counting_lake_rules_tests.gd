extends RefCounted

const SEED = 6868
const DEALS = 300
const Judge = RrkCountingLakeRules.Judge
const Kind = RrkCountingLakeRules.Kind

func run(runner: Node) -> void:
	_test_level_and_stage(runner)
	_test_size_limit(runner)
	_test_layouts(runner)
	_test_kind_and_slots(runner)
	_test_deal_singles(runner)
	_test_deal_bundles(runner)
	_test_deal_combs(runner)
	_test_deal_sums(runner)
	_test_move(runner)
	_test_judge_singles(runner)
	_test_judge_groups(runner)
	_test_judge_sums(runner)
	_test_sum_order(runner)
	_test_wrong_step(runner)
	_test_prompt_lines(runner)
	_test_feedback_lines(runner)
	_test_instruction_lines(runner)
	_test_count_lines(runner)
	_test_stage_end(runner)
	_test_rewards(runner)
	_test_race(runner)
	_test_demo(runner)

func _rules() -> RrkCountingLakeRules:
	var random = RandomNumberGenerator.new()
	random.seed = SEED
	return RrkCountingLakeRules.new(random)

func _piece(kind: int, size: int, slot: int) -> RrkCountingLakePiece:
	var piece = RrkCountingLakePiece.new()
	piece.kind = kind
	piece.size = size
	piece.boat_slot = slot
	return piece

func _round(level: int, kind: int = Kind.BOX) -> RrkCountingLakeRound:
	var round = RrkCountingLakeRound.new()
	round.level = level
	round.kind = kind
	return round

func _boat(round: RrkCountingLakeRound, specs: Array) -> void:
	round.pieces.clear()
	for index in range(specs.size()):
		round.pieces.append(_piece(specs[index][0], specs[index][1], index))

func _test_level_and_stage(runner: Node) -> void:
	var levels = []
	var stages = []
	for counter in range(13):
		levels.append(RrkCountingLakeRules.level_for(counter))
		stages.append(RrkCountingLakeRules.stage_for(counter))
	runner.assert_eq(levels, [1, 1, 1, 2, 2, 2, 3, 3, 3, 4, 4, 4, 4], "counting lake level for counters 0..12")
	runner.assert_eq(stages, [0, 2, 4, 0, 2, 4, 0, 2, 4, 0, 2, 4, 0], "counting lake stage for counters 0..12")

func _test_size_limit(runner: Node) -> void:
	for level in range(1, 4):
		runner.assert_eq([RrkCountingLakeRules.size_limit(level, 0), RrkCountingLakeRules.size_limit(level, 2), RrkCountingLakeRules.size_limit(level, 4)], [5, 5, 10], "counting lake size limit level %d" % level)
	runner.assert_eq([RrkCountingLakeRules.size_limit(4, 0), RrkCountingLakeRules.size_limit(4, 2), RrkCountingLakeRules.size_limit(4, 4), RrkCountingLakeRules.size_limit(4, 5)], [4, 6, 9, 9], "counting lake size limit level 4")

func _test_layouts(runner: Node) -> void:
	var single = RrkCountingLakeRules.layout_for(1, 0)
	runner.assert_eq([single.water.size(), single.boat.size()], [30, 10], "counting lake single layout counts")
	runner.assert_eq([single.water[0], single.water[8], single.water[26], single.water[29], single.boat[0], single.boat[9]], [Vector2i(86, 150), Vector2i(86, 200), Vector2i(106, 350), Vector2i(256, 350), Vector2i(460, 270), Vector2i(540, 370)], "counting lake single layout positions")
	var group = RrkCountingLakeRules.layout_for(2, 2)
	runner.assert_eq([group.water.size(), group.boat.size(), group.water[0], group.water[8], group.boat[2]], [9, 3, Vector2i(86, 150), Vector2i(100, 350), Vector2i(450, 369)], "counting lake group layout")
	runner.assert_eq(RrkCountingLakeRules.layout_for(3, 4).boat.size(), 3, "counting lake level 3 boat slots")
	runner.assert_eq(RrkCountingLakeRules.layout_for(4, 0).boat.size(), 2, "counting lake level 4 boat slots")
	var big = RrkCountingLakeRules.layout_for(2, 4)
	runner.assert_eq([big.water.size(), big.boat.size(), big.water[6], big.boat[1]], [7, 2, Vector2i(195, 355), Vector2i(450, 350)], "counting lake big group layout")

func _test_kind_and_slots(runner: Node) -> void:
	var rules = _rules()
	var repeated = false
	var duplicated = false
	var previous = -1
	for index in range(DEALS):
		var level = index % 4 + 1
		var round = rules.deal(level, index % 6, previous)
		if previous >= 0 and round.kind == previous:
			repeated = true
		previous = round.kind
		var seen = {}
		for piece in round.pieces:
			if seen.has(piece.water_slot):
				duplicated = true
			seen[piece.water_slot] = true
			if piece.water_slot < 0 or piece.water_slot >= RrkCountingLakeRules.layout_for(level, index % 6).water.size():
				duplicated = true
	runner.assert_true(not repeated, "counting lake kind never repeats")
	runner.assert_true(not duplicated, "counting lake water slots unique and in range")

func _test_deal_singles(runner: Node) -> void:
	var rules = _rules()
	var good = true
	var seen_stage_range = true
	for index in range(DEALS):
		var stage = index % 6
		var round = rules.deal(1, stage, -1)
		var limit = RrkCountingLakeRules.size_limit(1, stage)
		var right = 0
		for piece in round.pieces:
			if piece.size != 1:
				good = false
			if piece.kind == round.kind:
				right += 1
		var fill = round.pieces.size() - round.target
		if round.target < stage + 1 or round.target > limit:
			seen_stage_range = false
		if fill < 5 or fill > 24 - round.target or right < round.target:
			good = false
	runner.assert_true(good, "counting lake level 1 pieces are singles with fill 5..24-target")
	runner.assert_true(seen_stage_range, "counting lake level 1 target range per stage")

func _test_deal_bundles(runner: Node) -> void:
	var rules = _rules()
	var good = true
	var variants_early = true
	var variants_late = {}
	for index in range(DEALS):
		var stage = index % 6
		var round = rules.deal(2, stage, -1)
		var limit = RrkCountingLakeRules.size_limit(2, stage)
		var right = 0
		for piece in round.pieces:
			if piece.kind != round.kind or piece.cel != piece.size - 1:
				good = false
			if piece.size == round.size:
				right += 1
			elif piece.size < 2 or piece.size > limit:
				good = false
			if stage < 4 and piece.sheet_variant != 1:
				variants_early = false
			if stage >= 4:
				variants_late[piece.sheet_variant] = true
		var max_groups = 3 if stage < 3 else 2
		if round.groups < 1 or round.groups > max_groups or right != round.groups:
			good = false
		if round.pieces.size() > RrkCountingLakeRules.layout_for(2, stage).water.size():
			good = false
	runner.assert_true(good, "counting lake level 2 deal rules")
	runner.assert_true(variants_early, "counting lake level 2 variant 1 before stage 4")
	runner.assert_eq(variants_late.keys().size(), 2, "counting lake level 2 variants 2 and 3 from stage 4")
	runner.assert_true(not variants_late.has(1), "counting lake level 2 stage 4 never variant 1")

func _test_deal_combs(runner: Node) -> void:
	var rules = _rules()
	var good = true
	for index in range(DEALS):
		var stage = index % 6
		var round = rules.deal(3, stage, -1)
		var right = 0
		for piece in round.pieces:
			if piece.size == round.size:
				right += 1
				if piece.kind != round.kind:
					good = false
			if piece.cel < 0 or piece.cel >= maxi(3 * (piece.size - 1), 12):
				good = false
		if right != round.groups or round.groups < 1 or round.groups > 3:
			good = false
		var fill = round.pieces.size() - round.groups
		if fill < 4 or fill > 9 - round.groups:
			good = false
	runner.assert_true(good, "counting lake level 3 deal rules")

func _test_deal_sums(runner: Node) -> void:
	var rules = _rules()
	var good = true
	var fills = {}
	for index in range(DEALS):
		var stage = index % 6
		var round = rules.deal(4, stage, -1)
		var limit = RrkCountingLakeRules.size_limit(4, stage)
		if round.first + round.second > 10 or round.total != round.first + round.second:
			good = false
		if round.first > limit or round.second > limit or round.first < 1 or round.second < 1:
			good = false
		for piece in round.pieces.slice(2):
			if piece.kind == round.kind and piece.size == round.total:
				good = false
		fills[round.pieces.size() - 2] = true
	runner.assert_true(good, "counting lake level 4 deal rules")
	runner.assert_eq(fills.keys().size(), 3, "counting lake level 4 fill ranges 4..6")
	runner.assert_true(fills.has(4) and fills.has(6) and not fills.has(3) and not fills.has(7), "counting lake level 4 fill bounds")

func _test_move(runner: Node) -> void:
	var rules = _rules()
	var round = rules.deal(4, 0, -1)
	var first = round.pieces[0]
	var second = round.pieces[1]
	var third = round.pieces[2]
	var water = first.water_slot
	runner.assert_true(rules.move(round, first), "counting lake move into the boat")
	runner.assert_eq(first.boat_slot, 0, "counting lake first boat slot")
	runner.assert_true(rules.move(round, second), "counting lake second move")
	runner.assert_eq(second.boat_slot, 1, "counting lake second boat slot")
	runner.assert_true(not rules.move(round, third), "counting lake full boat refuses")
	runner.assert_eq(third.boat_slot, -1, "counting lake refused piece stays in the water")
	runner.assert_true(rules.move(round, first), "counting lake click returns a boat piece")
	runner.assert_eq([first.boat_slot, first.water_slot], [-1, water], "counting lake piece returns to its water slot")
	runner.assert_true(rules.move(round, third), "counting lake freed slot reused")
	runner.assert_eq(third.boat_slot, 0, "counting lake lowest free slot")
	runner.assert_eq(rules.boat_pieces(round), [third, second], "counting lake boat pieces in slot order")
	rules.clear_boat(round)
	runner.assert_eq(rules.boat_pieces(round).size(), 0, "counting lake clear boat")

func _test_judge_singles(runner: Node) -> void:
	var rules = _rules()
	var round = _round(1)
	round.target = 3
	_boat(round, [])
	runner.assert_eq(rules.judge(round), Judge.EMPTY, "counting lake level 1 empty")
	_boat(round, [[Kind.BOX, 1], [Kind.BOX, 1], [Kind.CAN, 1]])
	runner.assert_eq(rules.judge(round), Judge.WRONG_KIND, "counting lake level 1 wrong kind at the target count")
	_boat(round, [[Kind.BOX, 1], [Kind.CAN, 1]])
	runner.assert_eq(rules.judge(round), Judge.NOT_CLOSE, "counting lake level 1 wrong kind off count")
	_boat(round, [[Kind.BOX, 1], [Kind.BOX, 1]])
	runner.assert_eq(rules.judge(round), Judge.TOO_FEW, "counting lake level 1 too few")
	_boat(round, [[Kind.BOX, 1], [Kind.BOX, 1], [Kind.BOX, 1], [Kind.BOX, 1]])
	runner.assert_eq(rules.judge(round), Judge.TOO_MANY, "counting lake level 1 too many")
	_boat(round, [[Kind.BOX, 1], [Kind.BOX, 1], [Kind.BOX, 1]])
	runner.assert_eq(rules.judge(round), Judge.RIGHT, "counting lake level 1 right")

func _test_judge_groups(runner: Node) -> void:
	var rules = _rules()
	for level in [2, 3]:
		var round = _round(level)
		round.size = 4
		round.groups = 2
		_boat(round, [])
		runner.assert_eq(rules.judge(round), Judge.EMPTY, "counting lake level %d empty" % level)
		_boat(round, [[Kind.BOX, 4], [Kind.BOX, 3]])
		runner.assert_eq(rules.judge(round), Judge.WRONG_NUMBER, "counting lake level %d wrong number" % level)
		_boat(round, [[Kind.BOX, 4]])
		runner.assert_eq(rules.judge(round), Judge.MORE_GROUPS, "counting lake level %d more groups" % level)
		_boat(round, [[Kind.BOX, 4], [Kind.BOX, 4]])
		runner.assert_eq(rules.judge(round), Judge.RIGHT, "counting lake level %d right" % level)
	var combs = _round(3)
	combs.size = 4
	combs.groups = 1
	_boat(combs, [[Kind.CAN, 4]])
	runner.assert_eq(rules.judge(combs), Judge.RIGHT, "counting lake level 3 ignores kind")

func _test_judge_sums(runner: Node) -> void:
	var rules = _rules()
	var round = _round(4)
	round.first = 3
	round.second = 2
	round.total = 5
	_boat(round, [])
	runner.assert_eq(rules.judge(round), Judge.EMPTY, "counting lake level 4 empty")
	_boat(round, [[Kind.BOX, 3], [Kind.CAN, 2]])
	runner.assert_eq(rules.judge(round), Judge.WRONG_KIND, "counting lake level 4 wrong kind with two pieces")
	_boat(round, [[Kind.CAN, 5]])
	runner.assert_eq(rules.judge(round), Judge.WRONG_GROUP, "counting lake level 4 wrong group with one piece")
	_boat(round, [[Kind.BOX, 3], [Kind.BOX, 1]])
	runner.assert_eq(rules.judge(round), Judge.TOO_FEW, "counting lake level 4 too few")
	_boat(round, [[Kind.BOX, 4], [Kind.BOX, 3]])
	runner.assert_eq(rules.judge(round), Judge.TOO_MANY, "counting lake level 4 too many")
	_boat(round, [[Kind.BOX, 3], [Kind.BOX, 2]])
	runner.assert_eq(rules.judge(round), Judge.RIGHT, "counting lake level 4 right")

func _test_sum_order(runner: Node) -> void:
	var rules = _rules()
	var round = _round(4)
	round.first = 3
	round.second = 2
	round.total = 5
	_boat(round, [[Kind.BOX, 4], [Kind.BOX, 1]])
	runner.assert_eq(rules.judge(round), Judge.RIGHT, "counting lake level 4 different pair also right")
	runner.assert_eq([round.first, round.second], [4, 1], "counting lake level 4 first and second follow slot order")

func _test_wrong_step(runner: Node) -> void:
	var first = RrkCountingLakeRules.wrong_step(0, Judge.TOO_FEW, 2)
	runner.assert_eq(first, {"count": 1, "instruct": false, "clear": false}, "counting lake first wrong counts")
	var third = RrkCountingLakeRules.wrong_step(2, Judge.TOO_FEW, 2)
	runner.assert_eq(third, {"count": 0, "instruct": true, "clear": true}, "counting lake third wrong instructs and clears")
	var level_one = RrkCountingLakeRules.wrong_step(2, Judge.NOT_CLOSE, 1)
	runner.assert_eq(level_one, {"count": 0, "instruct": true, "clear": false}, "counting lake level 1 keeps the boat")
	runner.assert_eq(RrkCountingLakeRules.wrong_step(1, Judge.EMPTY, 3), {"count": 1, "instruct": false, "clear": false}, "counting lake empty does not count")
	runner.assert_eq(RrkCountingLakeRules.wrong_step(2, Judge.RIGHT, 3), {"count": 2, "instruct": false, "clear": false}, "counting lake right does not count")
	runner.assert_eq(RrkCountingLakeRules.wrong_step(2, Judge.MORE_GROUPS, 4)["clear"], true, "counting lake level 4 clears")

func _test_prompt_lines(runner: Node) -> void:
	var round = _round(1, Kind.BOTTLE)
	round.target = 1
	runner.assert_eq(RrkCountingLakeRules.prompt_lines(round), ["MATFIND", "MAT1BOTTLE"], "counting lake level 1 singular prompt")
	round.target = 4
	runner.assert_eq(RrkCountingLakeRules.prompt_lines(round), ["MATFIND", "MAT4BOTTLES"], "counting lake level 1 plural prompt")
	round = _round(2, Kind.BOX)
	round.size = 3
	runner.assert_eq(RrkCountingLakeRules.prompt_lines(round), ["MATFINDGROUPS", "MAT3BOXES"], "counting lake level 2 prompt")
	round = _round(3, Kind.CAN)
	round.size = 6
	runner.assert_eq(RrkCountingLakeRules.prompt_lines(round), ["MATFINDGROUPS", "MAT6"], "counting lake level 3 prompt")
	round = _round(4, Kind.CAN)
	round.total = 7
	runner.assert_eq(RrkCountingLakeRules.prompt_lines(round), ["MATLETSMAKEGROUP", "MAT7CANS"], "counting lake level 4 prompt")

func _test_feedback_lines(runner: Node) -> void:
	var rules = _rules()
	var single = _round(1, Kind.BOX)
	var groups = _round(2, Kind.CAN)
	groups.size = 3
	var combs = _round(3, Kind.CAN)
	combs.size = 4
	var sums = _round(4, Kind.BOTTLE)
	sums.total = 6
	runner.assert_eq(rules.feedback_lines(single, Judge.EMPTY, 0), ["RRCLICK"], "counting lake empty line")
	runner.assert_eq(rules.feedback_lines(single, Judge.RIGHT, 0), ["MATCORRECT1"], "counting lake right line one")
	runner.assert_eq(rules.feedback_lines(single, Judge.RIGHT, 1), ["MATCORRECT2"], "counting lake right line two")
	runner.assert_eq(rules.feedback_lines(single, Judge.TOO_MANY, 0), ["MATWRONGTOOMANY"], "counting lake too many line")
	runner.assert_eq(rules.feedback_lines(sums, Judge.TOO_MANY, 0), ["MATWRONGGROUPBIG"], "counting lake level 4 too many line")
	runner.assert_eq(rules.feedback_lines(single, Judge.TOO_FEW, 0), ["MATWRONGNOTENOUGH"], "counting lake too few line")
	runner.assert_eq(rules.feedback_lines(sums, Judge.TOO_FEW, 0), ["MATWRONGGROUPSMALL"], "counting lake level 4 too few line")
	runner.assert_eq(rules.feedback_lines(single, Judge.NOT_CLOSE, 0), ["MATWRONGNOTCLOSE"], "counting lake not close line")
	runner.assert_eq(rules.feedback_lines(single, Judge.WRONG_KIND, 0), ["MATHELPBOXES"], "counting lake level 1 help line")
	runner.assert_eq(rules.feedback_lines(sums, Judge.WRONG_KIND, 0), ["MATHELPGROUP2", "MAT6BOTTLES"], "counting lake level 4 help line")
	runner.assert_eq(rules.feedback_lines(sums, Judge.WRONG_GROUP, 0), ["MATWRONGGROUP", "MAT6BOTTLES"], "counting lake wrong group line")
	runner.assert_eq(rules.feedback_lines(groups, Judge.WRONG_NUMBER, 0), ["MATWRONGNUMBER", "MATPUTBACKGROUP"], "counting lake wrong number line")
	runner.assert_eq(rules.feedback_lines(groups, Judge.MORE_GROUPS, 0), ["MATWRONGMOREGROUPS1", "MAT3CANS", "MATWRONGMOREGROUPS2"], "counting lake more groups level 2")
	runner.assert_eq(rules.feedback_lines(combs, Judge.MORE_GROUPS, 0), ["MATWRONGMOREGROUPS1", "MAT4", "MATWRONGMOREGROUPS2"], "counting lake more groups level 3")

func _test_instruction_lines(runner: Node) -> void:
	runner.assert_eq(RrkCountingLakeRules.instruction_lines(1, 0), ["MATINSPICKUP", "MATINSCLICKONNET"], "counting lake level 1 instruction")
	runner.assert_eq(RrkCountingLakeRules.instruction_lines(2, 0), ["MATINSPICKUPGROUP", "MATINSPICKUPGROUPEX", "MATINSCLICKONNET"], "counting lake level 2 instruction")
	runner.assert_eq(RrkCountingLakeRules.instruction_lines(3, 0), ["MATINSFINDGROUPS", "MATINSFINDGROUPSEX", "MATINSCLICKONNET"], "counting lake level 3 instruction")
	runner.assert_eq(RrkCountingLakeRules.instruction_lines(4, 0), ["MATINSMAKEOWNGROUP", "MATINSMAKEOWNGROUPEX", "MATINSCLICKONNET"], "counting lake level 4 instruction")
	for level in range(1, 5):
		runner.assert_eq(RrkCountingLakeRules.instruction_lines(level, 1).back(), "MATINSHURRY", "counting lake level %d hurry with speed" % level)
		runner.assert_true(not RrkCountingLakeRules.instruction_lines(level, 0).has("MATINSHURRY"), "counting lake level %d no hurry at speed 0" % level)

func _test_count_lines(runner: Node) -> void:
	var rules = _rules()
	var round = _round(1, Kind.CAN)
	_boat(round, [[Kind.CAN, 1], [Kind.CAN, 1], [Kind.CAN, 1]])
	var lines = rules.count_lines(round)
	var names = []
	var outlines = []
	for entry in lines:
		names.append(entry["line"].substr(0, 3) + entry["line"].substr(4) if entry["line"].length() == 4 and entry["line"].begins_with("RR") else entry["line"])
		outlines.append(entry["outline"])
	runner.assert_eq(names, ["RR1", "RR2", "RR3", "RRCANS"], "counting lake level 1 count lines")
	runner.assert_eq(outlines, [0, 1, 2, 2], "counting lake level 1 outlines in slot order")
	var single = _round(1, Kind.BOX)
	_boat(single, [[Kind.BOX, 1]])
	runner.assert_eq(rules.count_lines(single)[1]["line"], "RRBOX", "counting lake singular count word")
	var sums = _round(4, Kind.BOTTLE)
	sums.first = 1
	sums.second = 3
	sums.total = 4
	_boat(sums, [[Kind.BOTTLE, 1], [Kind.BOTTLE, 3]])
	var group_lines = rules.count_lines(sums)
	var group_names = []
	for entry in group_lines:
		group_names.append(entry["line"])
	runner.assert_eq(group_names.size(), 8, "counting lake level 4 count line total")
	runner.assert_true(group_names[0] in ["RR1A", "RR1B"] and group_names[1] == "RRBOTTLE", "counting lake level 4 first bundle")
	runner.assert_eq(group_names[2], "RRAND", "counting lake level 4 and")
	runner.assert_true(group_names[3] in ["RR3A", "RR3B"] and group_names[4] == "RRBOTTLES", "counting lake level 4 second bundle")
	runner.assert_eq(group_names[5], "RRMAKESGROUPOF", "counting lake level 4 makes a group of")
	runner.assert_true(group_names[6] in ["RR4A", "RR4B"] and group_names[7] == "RRBOTTLES", "counting lake level 4 total")
	var group_outlines = []
	for entry in group_lines:
		group_outlines.append(entry["outline"])
	runner.assert_eq(group_outlines, [0, 0, -1, 1, 1, -1, -1, -1], "counting lake level 4 outlines")
	var other = _round(2)
	_boat(other, [[Kind.BOX, 3]])
	runner.assert_eq(rules.count_lines(other).size(), 0, "counting lake levels 2 and 3 do not count aloud")

func _test_stage_end(runner: Node) -> void:
	var even = RrkCountingLakeRules.stage_end(0, false, false)
	runner.assert_eq([even["stage"], even["spike_reset"], even["reward"], even["level_end"]], [1, false, false, false], "counting lake even stage end")
	var odd = RrkCountingLakeRules.stage_end(1, false, false)
	runner.assert_eq([odd["stage"], odd["spike_reset"], odd["reward"], odd["gopher_exit"]], [2, true, true, true], "counting lake odd stage end rewards")
	var practice = RrkCountingLakeRules.stage_end(3, true, false)
	runner.assert_eq([practice["spike_reset"], practice["reward"]], [true, false], "counting lake practice never rewards")
	var complete = RrkCountingLakeRules.stage_end(3, false, true)
	runner.assert_eq([complete["spike_reset"], complete["reward"]], [true, false], "counting lake complete never rewards")
	var last = RrkCountingLakeRules.stage_end(5, false, false)
	runner.assert_eq([last["stage"], last["reward"], last["gopher_exit"], last["level_end"]], [0, true, false, true], "counting lake stage 6 ends the level")

func _test_rewards(runner: Node) -> void:
	runner.assert_eq(RrkCountingLakeRules.reward_lines(1, 2).size(), 5, "counting lake level 1 stage 2 reward lines")
	runner.assert_eq(RrkCountingLakeRules.reward_lines(1, 4), ["RRREWARDPADDLES", "MATGREAT"], "counting lake level 1 stage 4 reward")
	runner.assert_eq(RrkCountingLakeRules.reward_lines(2, 6), ["RRREWARDWHISTLE", "MATREWARDUSE"], "counting lake level 2 stage 6 reward")
	runner.assert_eq(RrkCountingLakeRules.reward_lines(3, 2), ["RRREWARDMASK", "MATTHANKS"], "counting lake level 3 stage 2 reward")
	runner.assert_eq(RrkCountingLakeRules.reward_lines(4, 6), ["RRREWARDCOMPASS", "MATTHANKSREADER"], "counting lake level 4 stage 6 reward")
	runner.assert_eq(RrkCountingLakeRules.reward_lines(4, 3).size(), 0, "counting lake no reward at other stages")
	runner.assert_true(RrkCountingLakeRules.bonus_due(3, false, false), "counting lake bonus at level 3")
	runner.assert_true(not RrkCountingLakeRules.bonus_due(3, true, false), "counting lake bonus not twice")
	runner.assert_true(not RrkCountingLakeRules.bonus_due(3, false, true), "counting lake no bonus in practice")
	runner.assert_true(not RrkCountingLakeRules.bonus_due(2, false, false), "counting lake bonus only at level 3")

func _test_race(runner: Node) -> void:
	runner.assert_eq(RrkCountingLakeRules.race_frame_ms(1, 0, 1), 825, "counting lake slow race frame")
	runner.assert_eq(RrkCountingLakeRules.race_frame_ms(1, 0, 2), 500, "counting lake fast race frame")
	runner.assert_eq(RrkCountingLakeRules.race_frame_ms(3, 4, 1), 1255, "counting lake race frame level 3 stage 4")
	runner.assert_eq(RrkCountingLakeRules.race_frame_ms(2, 1, 0), 0, "counting lake no race at speed 0")
	var numbers = []
	for frame in [0, 45, 46, 60, 61, 84, 85, 96, 97, 114]:
		numbers.append(RrkCountingLakeRules.go_back_number(frame))
	runner.assert_eq(numbers, [1, 1, 2, 2, 3, 3, 4, 4, 5, 5], "counting lake go back thresholds")
	runner.assert_eq([RrkCountingLakeRules.stage_after_spike(0), RrkCountingLakeRules.stage_after_spike(1), RrkCountingLakeRules.stage_after_spike(3), RrkCountingLakeRules.stage_after_spike(4)], [0, 0, 2, 4], "counting lake odd stage drops after Spike wins")

func _test_demo(runner: Node) -> void:
	runner.assert_eq(RrkCountingLakeRules.demo_pieces(1).size(), 0, "counting lake level 1 has no demo")
	runner.assert_eq(RrkCountingLakeRules.demo_cues(1).size(), 0, "counting lake level 1 has no cues")
	var two = RrkCountingLakeRules.demo_pieces(2)
	runner.assert_eq([two.size(), two[0].kind, two[0].size], [1, Kind.BOTTLE, 3], "counting lake level 2 demo piece")
	var three = RrkCountingLakeRules.demo_pieces(3)
	runner.assert_eq([three.size(), three[0].cel, three[1].cel, three[1].size], [2, 4, 1, 3], "counting lake level 3 demo pieces")
	var four = RrkCountingLakeRules.demo_pieces(4)
	runner.assert_eq([four[0].size, four[1].size, four[2].size, four[2].boat_slot], [3, 2, 5, 2], "counting lake level 4 demo pieces")
	var cues_two = RrkCountingLakeRules.demo_cues(2)
	runner.assert_eq([cues_two[0]["time_ms"], cues_two[4]["time_ms"], cues_two[2]["outline"], cues_two[3]["outline"]], [3500, 8100, false, true], "counting lake level 2 cues")
	var cues_three = RrkCountingLakeRules.demo_cues(3)
	runner.assert_eq([cues_three[0]["time_ms"], cues_three[4]["time_ms"], cues_three[0]["piece"], cues_three[3]["piece"]], [5350, 12218, -1, 1], "counting lake level 3 cues")
	var cues_four = RrkCountingLakeRules.demo_cues(4)
	runner.assert_eq([cues_four.size(), cues_four[8]["time_ms"], cues_four[1]["piece"], cues_four[1]["outline"], cues_four[2]["outline"]], [9, 11130, 2, true, false], "counting lake level 4 cues")
