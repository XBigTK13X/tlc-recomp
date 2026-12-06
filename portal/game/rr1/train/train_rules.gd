class_name TrainRules extends RefCounted

const CAR_COUNT = 4
const WORD_LENGTH = 3
const LEVEL_MASKS = [[], [3], [6], [3, 5], [3, 5, 6]]
const KEEP_FIRST = 4
const KEEP_MIDDLE = 2
const KEEP_LAST = 1
const SHUFFLE_SWAPS = 10
const HINT_STREAK = 1
const FAIL_STREAK = 2
const NO_WORD = -1
const POOL_MASKS = [KEEP_FIRST, KEEP_MIDDLE, KEEP_LAST]
const POOL_OTHER_POSITIONS = [[1, 2], [0, 2], [0, 1]]
const WINNER_SLOTS = {3: [1, 2], 5: [0, 2], 6: [0, 1]}
const SHUFFLE_PAIRS = [[0, 1], [1, 2], [0, 2]]

class TrainChoices extends RefCounted:
	var words: Array[String] = []
	var word_indices: Array[int] = []
	var winner_index: int = 0
	var mask: int = 0

class TrainPickResult extends RefCounted:
	var correct: bool = false
	var wrong_streak: int = 0
	var hint: bool = false
	var failed: bool = false
	var complete: bool = false
	var word_index: int = NO_WORD

var level: int = 1
var words: Array = []
var visit_marks: Array[bool] = []
var visit_mark_count: int = 0
var chain: Array[int] = []
var cars: Array[String] = []
var step: int = 1
var wrong_streak: int = 0
var train_count: int = 0
var choices: TrainChoices = null

static func create(start_level: int, word_list: Array) -> TrainRules:
	var rules = TrainRules.new()
	rules.level = start_level
	rules.words = word_list
	rules._clear_visit_marks()
	rules._clear_cars()
	return rules

static func same_mask(word_a: String, word_b: String) -> int:
	var mask = 0
	for position in WORD_LENGTH:
		if word_a.substr(position, 1) == word_b.substr(position, 1):
			mask += POOL_MASKS[position]
	return mask

static func is_valid_next(current: String, word: String, for_level: int) -> bool:
	if for_level < 1 or for_level >= LEVEL_MASKS.size():
		return false
	return LEVEL_MASKS[for_level].has(same_mask(current, word))

static func shared_letters(word_a: String, word_b: String) -> Array[bool]:
	var flags: Array[bool] = []
	for position in WORD_LENGTH:
		flags.append(word_a.substr(position, 1) == word_b.substr(position, 1))
	return flags

static func roll(count: int, rng: RandomNumberGenerator) -> int:
	return rng.randi_range(1, maxi(count, 1))

func set_level(new_level: int, rng: RandomNumberGenerator) -> String:
	level = new_level
	_clear_visit_marks()
	return start_train(rng)

func start_train(rng: RandomNumberGenerator) -> String:
	train_count += 1
	step = 1
	wrong_streak = 0
	choices = null
	_clear_cars()
	if not _build_chain(rng):
		chain = []
		return ""
	cars[0] = words[chain[0]]
	choices = next_choices(rng)
	return cars[0]

func next_choices(rng: RandomNumberGenerator) -> TrainChoices:
	if chain.size() != CAR_COUNT or step < 1 or step >= CAR_COUNT:
		return null
	var current: String = words[chain[step - 1]]
	var winner = chain[step]
	var pools: Array = []
	for pool_index in POOL_MASKS.size():
		var pool = _pool(current, pool_index)
		if pool.is_empty():
			return null
		pools.append(pool)
	var indices: Array[int] = []
	for pool in pools:
		indices.append(pool[roll(pool.size(), rng) - 1])
	var mask = same_mask(current, words[winner])
	var coin = roll(2, rng)
	indices[WINNER_SLOTS[mask][coin - 1]] = winner
	for ii in SHUFFLE_SWAPS:
		var pair = SHUFFLE_PAIRS[roll(SHUFFLE_PAIRS.size(), rng) - 1]
		var held = indices[pair[0]]
		indices[pair[0]] = indices[pair[1]]
		indices[pair[1]] = held
	var result = TrainChoices.new()
	result.word_indices = indices
	for word_index in indices:
		result.words.append(words[word_index])
	result.winner_index = indices.find(winner)
	result.mask = mask
	return result

func pick(choice_index: int, rng: RandomNumberGenerator) -> TrainPickResult:
	if choices == null or is_train_complete() or choice_index < 0 or choice_index >= choices.words.size():
		return null
	var result = TrainPickResult.new()
	result.word_index = choices.word_indices[choice_index] if choice_index < choices.word_indices.size() else NO_WORD
	if choice_index == choices.winner_index:
		result.correct = true
		cars[step] = choices.words[choice_index]
		step += 1
		wrong_streak = 0
		result.complete = is_train_complete()
		choices = null if result.complete else next_choices(rng)
	else:
		wrong_streak += 1
		result.hint = wrong_streak == HINT_STREAK
		result.failed = wrong_streak >= FAIL_STREAK
	result.wrong_streak = wrong_streak
	return result

func is_train_complete() -> bool:
	return step == CAR_COUNT

func current_word() -> String:
	return cars[step - 1]

func winner_word() -> String:
	if choices == null:
		return ""
	return choices.words[choices.winner_index]

func engine_word_index() -> int:
	if chain.is_empty():
		return NO_WORD
	return chain[0]

func load_stage(stage: Dictionary, stage_step: int, winner_index: int) -> void:
	_clear_cars()
	var stage_cars: Array = stage.get("cars", [])
	for ii in mini(stage_cars.size(), CAR_COUNT):
		cars[ii] = str(stage_cars[ii]).strip_edges()
	step = stage_step
	wrong_streak = 0
	var stage_choices = TrainChoices.new()
	for word in stage.get("choices", []):
		stage_choices.words.append(str(word))
		stage_choices.word_indices.append(NO_WORD)
	stage_choices.winner_index = winner_index
	if winner_index >= 0 and winner_index < stage_choices.words.size():
		stage_choices.mask = same_mask(current_word(), stage_choices.words[winner_index])
	choices = stage_choices

func _clear_visit_marks() -> void:
	visit_marks.clear()
	visit_marks.resize(words.size())
	visit_marks.fill(false)
	visit_mark_count = 0

func _clear_cars() -> void:
	cars.clear()
	cars.resize(CAR_COUNT)
	cars.fill("")

func _pick_engine(rng: RandomNumberGenerator) -> int:
	if visit_mark_count >= words.size():
		_clear_visit_marks()
	var target = roll(words.size() - visit_mark_count, rng)
	var unmarked_seen = 0
	for ii in words.size():
		if visit_marks[ii]:
			continue
		unmarked_seen += 1
		if unmarked_seen == target:
			visit_marks[ii] = true
			visit_mark_count += 1
			return ii
	return NO_WORD

func _build_chain(rng: RandomNumberGenerator) -> bool:
	if words.is_empty():
		return false
	var attempts = 0
	while attempts < words.size() * 2:
		attempts += 1
		var engine = _pick_engine(rng)
		var train_marks: Array[bool] = []
		train_marks.resize(words.size())
		train_marks.fill(false)
		train_marks[engine] = true
		chain = [engine, NO_WORD, NO_WORD, NO_WORD]
		var depth = 1
		while depth > 0 and depth < CAR_COUNT:
			var candidates = _link_candidates(words[chain[depth - 1]], train_marks)
			if candidates.is_empty():
				depth -= 1
				continue
			var chosen = candidates[roll(candidates.size(), rng) - 1]
			chain[depth] = chosen
			train_marks[chosen] = true
			depth += 1
		if depth == CAR_COUNT:
			return true
	return false

func _link_candidates(previous: String, train_marks: Array[bool]) -> Array[int]:
	var candidates: Array[int] = []
	for ii in words.size():
		if not train_marks[ii] and is_valid_next(previous, words[ii], level):
			candidates.append(ii)
	return candidates

func _pool(current: String, pool_index: int) -> Array[int]:
	var pool: Array[int] = []
	var first_other = POOL_OTHER_POSITIONS[pool_index][0]
	var second_other = POOL_OTHER_POSITIONS[pool_index][1]
	for ii in words.size():
		var word: String = words[ii]
		if same_mask(current, word) != POOL_MASKS[pool_index]:
			continue
		if word.substr(first_other, 1) == current.substr(second_other, 1):
			continue
		if word.substr(second_other, 1) == current.substr(first_other, 1):
			continue
		pool.append(ii)
	return pool
