class_name RrkCountingLakeRules
extends RefCounted

const Kind = RrkCountingLakePiece.Kind
const Judge = RrkCountingLakeLines.Judge

const KIND_COUNT = 3
const LEVEL_COUNT = 4
const SUPPLIES_PER_LEVEL = 3
const STAGES_PER_LEVEL = 6
const BIG_GROUP_STAGE = 4
const SPECIAL_STAGE = 3
const SUM_LIMIT = 10
const BONUS_LEVEL = 3
const SINGLE_WATER_ROWS = [[150, 86, 8], [200, 86, 6], [250, 86, 6], [300, 86, 6], [350, 106, 4]]
const SINGLE_BOAT = [
	Vector2i(460, 270), Vector2i(510, 270), Vector2i(560, 270), Vector2i(610, 270),
	Vector2i(460, 320), Vector2i(510, 320), Vector2i(560, 320), Vector2i(610, 320),
	Vector2i(490, 370), Vector2i(540, 370),
]
const GROUP_WATER = [
	Vector2i(86, 150), Vector2i(256, 150), Vector2i(86, 200), Vector2i(256, 200),
	Vector2i(86, 250), Vector2i(256, 250), Vector2i(86, 300), Vector2i(256, 300), Vector2i(100, 350),
]
const GROUP_BOAT = [Vector2i(450, 265), Vector2i(450, 317), Vector2i(450, 369)]
const BIG_WATER = [
	Vector2i(86, 150), Vector2i(256, 150), Vector2i(86, 220), Vector2i(256, 220),
	Vector2i(86, 290), Vector2i(256, 290), Vector2i(195, 355),
]
const BIG_BOAT = [Vector2i(450, 275), Vector2i(450, 350)]
const FORMING_BOAT_SLOTS = 2

var _random: RandomNumberGenerator = null

func _init(random: RandomNumberGenerator) -> void:
	_random = random

static func level_for(counter: int) -> int:
	return mini(floori(counter / float(SUPPLIES_PER_LEVEL)) + 1, LEVEL_COUNT)

static func stage_for(counter: int) -> int:
	return counter % SUPPLIES_PER_LEVEL * 2

static func size_limit(level: int, stage: int) -> int:
	if level < 4:
		return 5 if stage <= 2 else 10
	var base = stage + 4 if stage < 3 else stage + 5
	return mini(base, 9)

static func layout_for(level: int, stage: int) -> RrkCountingLakeLayout:
	var layout = RrkCountingLakeLayout.new()
	if level == 1:
		for row in SINGLE_WATER_ROWS:
			for index in range(row[2]):
				layout.water.append(Vector2i(row[1] + 50 * index, row[0]))
		layout.boat.assign(SINGLE_BOAT)
	elif level == 2 and stage >= BIG_GROUP_STAGE:
		layout.water.assign(BIG_WATER)
		layout.boat.assign(BIG_BOAT)
	else:
		layout.water.assign(GROUP_WATER)
		layout.boat.assign(GROUP_BOAT.slice(0, FORMING_BOAT_SLOTS if level == 4 else GROUP_BOAT.size()))
	return layout

func deal(level: int, stage: int, previous_kind: int) -> RrkCountingLakeRound:
	var round = RrkCountingLakeRound.new()
	round.level = level
	round.stage = stage
	round.kind = _pick_kind(previous_kind)
	var limit = size_limit(level, stage)
	match level:
		1:
			_deal_singles(round, limit)
		2:
			_deal_bundles(round, limit)
		3:
			_deal_combs(round, limit)
		_:
			_deal_sums(round, limit)
	_assign_water_slots(round)
	return round

func move(round: RrkCountingLakeRound, piece: RrkCountingLakePiece) -> bool:
	if piece.boat_slot >= 0:
		piece.boat_slot = -1
		return true
	var capacity = layout_for(round.level, round.stage).boat.size()
	var taken = {}
	for other in round.pieces:
		if other.boat_slot >= 0:
			taken[other.boat_slot] = true
	for slot in range(capacity):
		if not taken.has(slot):
			piece.boat_slot = slot
			return true
	return false

func boat_pieces(round: RrkCountingLakeRound) -> Array:
	var boat: Array = []
	for piece in round.pieces:
		if piece.boat_slot >= 0:
			boat.append(piece)
	boat.sort_custom(func(left, right): return left.boat_slot < right.boat_slot)
	return boat

func clear_boat(round: RrkCountingLakeRound) -> void:
	for piece in round.pieces:
		piece.boat_slot = -1

func judge(round: RrkCountingLakeRound) -> Judge:
	var boat = boat_pieces(round)
	if boat.is_empty():
		return Judge.EMPTY
	match round.level:
		1:
			return _judge_singles(round, boat)
		4:
			return _judge_sums(round, boat)
	return _judge_groups(round, boat)

static func wrong_step(count: int, result: int, level: int) -> Dictionary:
	if result == Judge.EMPTY or result == Judge.RIGHT:
		return {"count": count, "instruct": false, "clear": false}
	if count + 1 >= 3:
		return {"count": 0, "instruct": true, "clear": level >= 2}
	return {"count": count + 1, "instruct": false, "clear": false}

static func feedback_lines(round: RrkCountingLakeRound, result: int, variant: int) -> Array[String]:
	return RrkCountingLakeLines.feedback_lines(round, result, variant)

static func prompt_lines(round: RrkCountingLakeRound) -> Array[String]:
	return RrkCountingLakeLines.prompt_lines(round)

static func instruction_lines(level: int, speed: int) -> Array[String]:
	return RrkCountingLakeLines.instruction_lines(level, speed)

func count_lines(round: RrkCountingLakeRound) -> Array[Dictionary]:
	return RrkCountingLakeLines.count_lines(round, boat_pieces(round), _random)

static func stage_end(stage: int, practice: bool, complete: bool) -> Dictionary:
	var next_stage = stage + 1
	var odd = stage % 2 == 1
	var rewarded = odd and not practice and not complete
	var level_end = next_stage >= STAGES_PER_LEVEL
	return {
		"stage": 0 if level_end else next_stage,
		"spike_reset": odd,
		"reward": rewarded,
		"gopher_exit": rewarded and not level_end,
		"level_end": level_end,
	}

static func reward_lines(level: int, stage: int) -> Array[String]:
	return RrkCountingLakeLines.reward_lines(level, stage)

static func bonus_due(level: int, owned: bool, practice: bool) -> bool:
	return level == BONUS_LEVEL and not owned and not practice

static func race_frame_ms(level: int, stage: int, speed: int) -> int:
	if speed <= 0:
		return 0
	return 175 * level + 20 * stage + floori(650.0 / speed)

static func go_back_number(frame: int) -> int:
	if frame > 96:
		return 5
	if frame > 84:
		return 4
	if frame > 60:
		return 3
	if frame > 45:
		return 2
	return 1

static func stage_after_spike(stage: int) -> int:
	return stage - stage % 2

static func demo_pieces(level: int) -> Array:
	var specs: Array = []
	match level:
		2:
			specs = [[Kind.BOTTLE, 3, 0]]
		3:
			specs = [[Kind.CAN, 3, 4], [Kind.CAN, 3, 1]]
		4:
			specs = [[Kind.CAN, 3, 2], [Kind.CAN, 2, 1], [Kind.CAN, 5, 4]]
	var pieces: Array = []
	for index in range(specs.size()):
		var piece = RrkCountingLakePiece.new()
		piece.kind = specs[index][0]
		piece.size = specs[index][1]
		piece.cel = specs[index][2]
		piece.boat_slot = index
		pieces.append(piece)
	return pieces

static func demo_cues(level: int) -> Array[Dictionary]:
	var delays: Array = []
	var marks: Array = []
	match level:
		2:
			delays = [3500, 1100, 2000, 1000, 500]
			marks = [[0, true], [0, true], [0, false], [0, true], [0, true]]
		3:
			delays = [5350, 2000, 2868, 1500, 500]
			marks = [[-1, false], [0, true], [0, false], [1, true], [-1, false]]
		4:
			delays = [3150, 960, 1490, 900, 1100, 1000, 1050, 980, 500]
			marks = [[-1, false], [2, true], [2, false], [0, true], [0, false], [1, true], [1, false], [2, true], [2, false]]
	var cues: Array[Dictionary] = []
	var elapsed = 0
	for index in range(delays.size()):
		elapsed += delays[index]
		cues.append({"time_ms": elapsed, "piece": marks[index][0], "outline": marks[index][1]})
	return cues

func _pick(count: int) -> int:
	return _random.randi_range(0, count - 1)

func _pick_kind(previous_kind: int) -> int:
	if previous_kind < 0 or previous_kind >= KIND_COUNT:
		return _pick(KIND_COUNT)
	return (previous_kind + 1 + _pick(KIND_COUNT - 1)) % KIND_COUNT

func _add_piece(round: RrkCountingLakeRound, kind: int, size: int, cel: int, variant: int = 1) -> void:
	var piece = RrkCountingLakePiece.new()
	piece.kind = kind
	piece.size = size
	piece.cel = cel
	piece.sheet_variant = variant
	round.pieces.append(piece)

func _other_size(limit: int, asked: int) -> int:
	var size = _pick(limit - 1) + 2
	while size == asked:
		size = _pick(limit - 1) + 2
	return size

func _bundle_variant(stage: int) -> int:
	return _pick(2) + 2 if stage >= BIG_GROUP_STAGE else 1

func _deal_singles(round: RrkCountingLakeRound, limit: int) -> void:
	round.target = _pick(limit - round.stage) + round.stage + 1
	for index in range(round.target):
		_add_piece(round, round.kind, 1, 0)
	var fill = _pick(20 - round.target) + 5
	var run = maxi(floori(fill / 3.0), 1)
	for index in range(fill):
		_add_piece(round, (round.kind + floori(index / float(run))) % KIND_COUNT, 1, 0)

func _deal_bundles(round: RrkCountingLakeRound, limit: int) -> void:
	round.size = _pick(limit - 1) + 2
	round.groups = _pick(2) + 1 if round.stage >= SPECIAL_STAGE else _pick(3) + 1
	var variant = _bundle_variant(round.stage)
	for index in range(round.groups):
		_add_piece(round, round.kind, round.size, round.size - 1, variant)
	var fill_span = 7 - round.groups - 2 if round.stage >= SPECIAL_STAGE else 9 - round.groups - 2
	var fill = _pick(fill_span) + 3
	for index in range(fill):
		var other = _other_size(limit, round.size)
		_add_piece(round, round.kind, other, other - 1, _bundle_variant(round.stage))

func _deal_combs(round: RrkCountingLakeRound, limit: int) -> void:
	round.size = _pick(limit - 1) + 2
	round.groups = _pick(3) + 1
	for index in range(round.groups):
		_add_piece(round, round.kind, round.size, _comb_cel(round.size))
	var fill = _pick(9 - round.groups - 3) + 4
	for index in range(fill):
		var other = _other_size(limit, round.size)
		_add_piece(round, (round.kind + 1 + index) % KIND_COUNT, other, _comb_cel(other))

func _comb_cel(size: int) -> int:
	return _pick(maxi(3 * (size - 1), 12))

func _deal_sums(round: RrkCountingLakeRound, limit: int) -> void:
	round.first = _pick(limit) + 1
	round.second = _pick(limit) + 1
	while round.first + round.second > SUM_LIMIT:
		round.first = _pick(limit) + 1
		round.second = _pick(limit) + 1
	round.total = round.first + round.second
	_add_piece(round, round.kind, round.first, round.first - 1)
	_add_piece(round, round.kind, round.second, round.second - 1)
	var fill = _pick(3) + 4
	for index in range(fill):
		var kind = round.kind if index < 2 else _pick(KIND_COUNT)
		var size = _pick(limit) + 1
		while kind == round.kind and size == round.total:
			size = _pick(limit) + 1
		_add_piece(round, kind, size, size - 1)

func _assign_water_slots(round: RrkCountingLakeRound) -> void:
	var slots: Array = range(layout_for(round.level, round.stage).water.size())
	for index in range(slots.size() - 1, 0, -1):
		var swap = _pick(index + 1)
		var held = slots[index]
		slots[index] = slots[swap]
		slots[swap] = held
	for index in range(round.pieces.size()):
		round.pieces[index].water_slot = slots[index]

func _judge_singles(round: RrkCountingLakeRound, boat: Array) -> Judge:
	for piece in boat:
		if piece.kind != round.kind:
			return Judge.WRONG_KIND if boat.size() == round.target else Judge.NOT_CLOSE
	if boat.size() < round.target:
		return Judge.TOO_FEW
	if boat.size() > round.target:
		return Judge.TOO_MANY
	return Judge.RIGHT

func _judge_groups(round: RrkCountingLakeRound, boat: Array) -> Judge:
	for piece in boat:
		if piece.size != round.size:
			return Judge.WRONG_NUMBER
	if boat.size() < round.groups:
		return Judge.MORE_GROUPS
	return Judge.RIGHT

func _judge_sums(round: RrkCountingLakeRound, boat: Array) -> Judge:
	var sum = 0
	for piece in boat:
		if piece.kind != round.kind:
			return Judge.WRONG_KIND if boat.size() == 2 else Judge.WRONG_GROUP
		sum += piece.size
	if sum < round.total:
		return Judge.TOO_FEW
	if sum > round.total:
		return Judge.TOO_MANY
	if boat.size() >= 2:
		round.first = boat[0].size
		round.second = boat[1].size
	return Judge.RIGHT
