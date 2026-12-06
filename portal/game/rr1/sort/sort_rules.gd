class_name SortRules extends RefCounted

enum SortOutcome { CORRECT, MISTAKE, DISCARDED }

const LEVEL_COUNT = 4
const ROUND_LENGTH = 5
const MATCH_PERCENT = 60
const LEVEL_MASK_INDEX = [0, 2, 1]
const LEVEL_SLOT = [0, 2, 1]
const RANDOM_SLOT_LEVEL = 4
const WORD_LENGTH = 3
const BLANK = "_"
const ALPHABET = "abcdefghijklmnopqrstuvwxyz"
const MASK_ON = "1"
const NO_WORD = -1

var level = 1
var pattern_slot = 0
var pattern_letter = ""
var words: Array = []
var used: Array = []
var current_word_index = NO_WORD
var kept: Array = []
var trash_mistakes: Array = []
var correct_count = 0
var mistake_count = 0

static func start_round(round_level: int, chosen_letter: String, round_words: Array, masks: Array, rng: RandomNumberGenerator, visit_used: Array = []) -> SortRules:
	var rules = SortRules.new()
	rules.level = clampi(round_level, 1, LEVEL_COUNT)
	rules.words = round_words
	if visit_used.size() != round_words.size():
		visit_used.resize(round_words.size())
		visit_used.fill(false)
	rules.used = visit_used
	if rules.level == RANDOM_SLOT_LEVEL:
		var slot_kind = rng.randi_range(1, LEVEL_SLOT.size())
		rules.pattern_slot = LEVEL_SLOT[slot_kind - 1]
		rules.pattern_letter = random_letter(masks[LEVEL_MASK_INDEX[slot_kind - 1]], rng)
	else:
		rules.pattern_slot = LEVEL_SLOT[rules.level - 1]
		if chosen_letter.is_empty():
			rules.pattern_letter = random_letter(masks[LEVEL_MASK_INDEX[rules.level - 1]], rng)
		else:
			rules.pattern_letter = chosen_letter
	rules.next_crate(rng)
	return rules

static func letters_for_strip(strip_level: int, masks: Array) -> Array[String]:
	if strip_level < 1 or strip_level >= RANDOM_SLOT_LEVEL:
		var empty: Array[String] = []
		return empty
	return letters_for_mask(masks[LEVEL_MASK_INDEX[strip_level - 1]])

static func letters_for_mask(mask: String) -> Array[String]:
	var letters: Array[String] = []
	for ii in mini(mask.length(), ALPHABET.length()):
		if mask[ii] == MASK_ON:
			letters.append(ALPHABET[ii])
	return letters

static func random_letter(mask: String, rng: RandomNumberGenerator) -> String:
	var letters = letters_for_mask(mask)
	if letters.is_empty():
		push_error("SortRules: mask has no letters")
		return ""
	return letters[rng.randi_range(0, letters.size() - 1)]

static func matches(word: String, slot: int, letter: String) -> bool:
	return slot >= 0 and slot < word.length() and word[slot] == letter

func pattern_text() -> String:
	var text = ""
	for ii in WORD_LENGTH:
		text += pattern_letter if ii == pattern_slot else BLANK
	return text

func current_word() -> String:
	if current_word_index == NO_WORD:
		return ""
	return words[current_word_index]

func current_matches() -> bool:
	return current_word_index != NO_WORD and word_matches(current_word_index)

func word_matches(word_index: int) -> bool:
	return matches(words[word_index], pattern_slot, pattern_letter)

func unused_indices(matching: bool) -> Array[int]:
	var indices: Array[int] = []
	for ii in words.size():
		if not used[ii] and word_matches(ii) == matching:
			indices.append(ii)
	return indices

func clear_marks() -> void:
	used.fill(false)

func next_crate(rng: RandomNumberGenerator) -> int:
	var matching = unused_indices(true)
	var other = unused_indices(false)
	if kept.size() + trash_mistakes.size() == 0 and matching.size() <= 4:
		clear_marks()
		matching = unused_indices(true)
		other = unused_indices(false)
	if matching.is_empty() or other.is_empty():
		clear_marks()
		matching = unused_indices(true)
		other = unused_indices(false)
	if matching.is_empty() or other.is_empty():
		push_error("SortRules: word list has no " + ("matching" if matching.is_empty() else "non-matching") + " word for " + pattern_text())
		current_word_index = NO_WORD
		return NO_WORD
	var pool = matching if rng.randi_range(1, 100) <= MATCH_PERCENT else other
	current_word_index = pool[rng.randi_range(0, pool.size() - 1)]
	used[current_word_index] = true
	return current_word_index

func choose_letter(letter: String, rng: RandomNumberGenerator) -> void:
	pattern_letter = letter
	next_crate(rng)

func decide(kept_crate: bool, rng: RandomNumberGenerator) -> SortOutcome:
	if is_round_complete() or current_word_index == NO_WORD:
		push_error("SortRules: decide called with no crate waiting")
		return SortOutcome.DISCARDED
	var word_index = current_word_index
	var matched = word_matches(word_index)
	var outcome = SortOutcome.DISCARDED
	if kept_crate:
		kept.append({"word_index": word_index, "matched": matched})
		if matched:
			correct_count += 1
			outcome = SortOutcome.CORRECT
		else:
			mistake_count += 1
			outcome = SortOutcome.MISTAKE
	elif matched:
		trash_mistakes.append(word_index)
		mistake_count += 1
		outcome = SortOutcome.MISTAKE
	current_word_index = NO_WORD
	if not is_round_complete():
		next_crate(rng)
	return outcome

func is_round_complete() -> bool:
	return correct_count + mistake_count >= ROUND_LENGTH

func is_perfect() -> bool:
	return is_round_complete() and correct_count == ROUND_LENGTH

func mistakes() -> Array:
	var listed: Array = trash_mistakes.duplicate()
	for entry in kept:
		if not entry["matched"]:
			listed.append(entry["word_index"])
	return listed
