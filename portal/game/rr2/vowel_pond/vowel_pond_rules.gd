class_name Rr2VowelPondRules
extends RefCounted

const FISH_COUNT = 8
const MATCHES_PER_SIDE = 3
const ITEMS_PER_GEM = 10
const GEMS_PER_LEVEL = 3
const TARGETS_PER_GROUP = 4
const WRONG_STREAK_LIMIT = 2
const VOWEL_COUNT = 5
const TARGET_CHOICES = 3
const SHORT_LEVEL = 0
const LONG_LEVEL = 1
const MIXED_LEVEL = 2
const PAIR_LEVEL = 3
const LONG_TARGET_OFFSET = 20
const PICK_ATTEMPTS = 200

enum Outcome { IGNORED, WRONG, CORRECT }

var level: int = SHORT_LEVEL
var group: int = -1
var target_index: int = -1
var fish: Array[Rr2VowelPondFish] = []
var current_fish: int = -1
var left_words: Array[String] = []
var right_words: Array[String] = []
var correct_count: int = 0
var try_count: int = 0
var item_count: int = 0
var gem_count: int = 0
var wrong_streak: int = 0
var level_complete: bool = false

var _words: Rr2Words
var _rng: RandomNumberGenerator
var _group_bag: Array[int] = []
var _from_left: bool = false

static func create(start_level: int, words: Rr2Words, rng: RandomNumberGenerator) -> Rr2VowelPondRules:
	var rules = Rr2VowelPondRules.new()
	rules.level = clampi(start_level, SHORT_LEVEL, PAIR_LEVEL)
	rules._words = words
	rules._rng = rng
	return rules

func load_progress(correct: int, tries: int, items: int, gems: int, complete: bool) -> void:
	correct_count = correct
	try_count = tries
	item_count = items
	gem_count = gems
	level_complete = complete

func new_round(repeat_group: bool = false) -> bool:
	if not repeat_group or group < 0:
		group = _draw_group()
	if not _build_round():
		return false
	_shuffle(fish)
	return true

func lesson_round() -> bool:
	group = _draw_group()
	return _build_round()

func target_word() -> String:
	return str(_target_record().get("word", ""))

func target_sound_id() -> int:
	return int(_target_record().get("sound_id", -1))

func vowel() -> int:
	return group % VOWEL_COUNT

func is_long(side: int = 1) -> bool:
	if level == PAIR_LEVEL:
		return side == 1
	if level == MIXED_LEVEL:
		return group >= VOWEL_COUNT
	return level == LONG_LEVEL

func label_track(side: int) -> int:
	if side == 2 and level != PAIR_LEVEL:
		return -1
	if level == MIXED_LEVEL:
		return group
	return vowel() + (VOWEL_COUNT if is_long(side) else 0)

func next_fish() -> Rr2VowelPondFish:
	var cursor = current_fish
	var from_left = _from_left
	for ii in fish.size():
		cursor += 1
		if cursor >= fish.size():
			cursor = 0
			from_left = not from_left
		if fish[cursor].present:
			current_fish = cursor
			_from_left = from_left
			fish[cursor].from_left = from_left
			return fish[cursor]
	return null

func catch_fish(side: int) -> Outcome:
	if not _can_catch(side):
		return Outcome.IGNORED
	_clear_completed_scores()
	var caught = fish[current_fish]
	try_count += 1
	if caught.side != side:
		wrong_streak += 1
		caught.present = caught.side != 0
		return Outcome.WRONG
	correct_count += 1
	wrong_streak = 0
	caught.present = false
	var listed = left_words if side == 1 else right_words
	listed.append(caught.word)
	return Outcome.CORRECT

func has_match_left() -> bool:
	return first_match_from_current() != null

func first_match_from_current() -> Rr2VowelPondFish:
	for ii in fish.size():
		var candidate = fish[(maxi(current_fish, 0) + ii) % fish.size()]
		if candidate.present and candidate.side != 0:
			return candidate
	return null

func consume_replay() -> bool:
	if level == PAIR_LEVEL or wrong_streak < WRONG_STREAK_LIMIT:
		return false
	wrong_streak = 0
	return true

func add_items() -> bool:
	item_count += 2 if level == PAIR_LEVEL else 1
	return item_count >= ITEMS_PER_GEM

func convert_items_to_gem() -> bool:
	item_count = 0
	gem_count += 1
	if gem_count < GEMS_PER_LEVEL:
		return false
	gem_count = 0
	level_complete = true
	return true

func next_level() -> int:
	return mini(level + 1, PAIR_LEVEL)

func _can_catch(side: int) -> bool:
	if current_fish < 0 or current_fish >= fish.size() or not fish[current_fish].present:
		return false
	return side == 1 or (side == 2 and level == PAIR_LEVEL)

func _clear_completed_scores() -> void:
	if not level_complete:
		return
	level_complete = false
	correct_count = 0
	try_count = 0

func _draw_group() -> int:
	if _group_bag.is_empty():
		var bag_size = VOWEL_COUNT * 2 if level == MIXED_LEVEL else VOWEL_COUNT
		_group_bag.assign(range(bag_size))
	return _group_bag.pop_at(_rng.randi_range(0, _group_bag.size() - 1))

func _build_round() -> bool:
	fish.clear()
	left_words.clear()
	right_words.clear()
	current_fish = -1
	_from_left = false
	target_index = -1
	if level != PAIR_LEVEL:
		var offset = LONG_TARGET_OFFSET if level == LONG_LEVEL else 0
		target_index = offset + group * TARGETS_PER_GROUP + _rng.randi_range(0, TARGET_CHOICES - 1)
		if _target_record().is_empty():
			return false
	return _add_pair_fish() if level == PAIR_LEVEL else _add_single_fish()

func _add_single_fish() -> bool:
	var others = _groups_without([group])
	for ii in MATCHES_PER_SIDE:
		if not _add_fish([group], 1):
			return false
	while fish.size() < FISH_COUNT:
		if not _add_fish(others, 0):
			return false
	return true

func _add_pair_fish() -> bool:
	var long_group = group + VOWEL_COUNT
	for side in [1, 2]:
		for ii in MATCHES_PER_SIDE:
			if not _add_fish([long_group if side == 1 else group], side):
				return false
	var others = _groups_without([group, long_group])
	while fish.size() < FISH_COUNT:
		if not _add_fish(others, 0):
			return false
		others.erase(fish.back().group)
	return true

func _add_fish(groups: Array, side: int) -> bool:
	if groups.is_empty():
		return false
	var target = target_word()
	for ii in PICK_ATTEMPTS:
		var fish_group: int = groups[_rng.randi_range(0, groups.size() - 1)]
		var records = _words.vowel_words(level, fish_group)
		if records.is_empty():
			continue
		var record_index = _rng.randi_range(0, records.size() - 1)
		if _is_record_used(record_index) or (side != 0 and records[record_index].word == target):
			continue
		fish.append(Rr2VowelPondFish.create(fish_group, record_index, records[record_index], side))
		return true
	return false

func _is_record_used(record_index: int) -> bool:
	return fish.any(func(other): return other.record_index == record_index)

func _groups_without(excluded: Array) -> Array:
	return range(_words.vowel_group_count(level)).filter(func(index): return not excluded.has(index))

func _target_record() -> Dictionary:
	var targets = _words.vowel_demo_words()
	if target_index < 0 or target_index >= targets.size():
		return {}
	return targets[target_index]

func _shuffle(items: Array) -> void:
	for ii in range(items.size() - 1, 0, -1):
		var jj = _rng.randi_range(0, ii)
		var held = items[ii]
		items[ii] = items[jj]
		items[jj] = held
