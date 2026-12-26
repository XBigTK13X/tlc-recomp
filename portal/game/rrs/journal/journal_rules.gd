class_name RrsJournalRules
extends RefCounted

const LEVEL_COUNT = 3
const ACTIVITIES_PER_LEVEL = 4
const LISTED_WORD_POINTS = 50
const OTHER_WORD_POINTS = 40
const SCORE_LIMIT = 2000
const FINISHED_POINTS = 300
const BONUS_POINTS = 200
const REMINDER_COUNT = 3
const REGION_GATE_MILLISECONDS = 1000
const WORD_RUN_LIMIT = 127
const COMPARED_LIMIT = 49
const LIST_END = "*"
const PHRASE_MARK = "\""
const BREAKS = [" ", "\n", "\r"]
const SIGN_RANGES = [[0x00, 0x2f], [0x3a, 0x40], [0x5b, 0x60], [0xa0, 0xca], [0xd2, 0xd5], [0xe1, 0xe3]]
const OPENING_DOUBLE_QUOTE = 0xd2
const OPENING_SINGLE_QUOTE = 0xd4
const FIRST_HIGH_CODE = 0x80
const CAPITAL_A = 0x41
const CAPITAL_Z = 0x5a
const SMALL_OFFSET = 0x20
const FIRST_DIGIT = 0x30
const LAST_DIGIT = 0x39
const FIRST_SMALL = 0x61
const PAST_SMALL_Z = 0x7b

static func level_for(activity: int) -> int:
	return clampi(activity / ACTIVITIES_PER_LEVEL, 0, LEVEL_COUNT - 1)

static func score(text: String, entries: Array) -> int:
	var listed = _listed(entries)
	var total = 0
	for word in words_of(text, _phrases(listed)):
		total += OTHER_WORD_POINTS if _search(word, listed) < 0 else LISTED_WORD_POINTS
		if total >= SCORE_LIMIT:
			return SCORE_LIMIT
	return total

static func words_of(text: String, phrases: Array) -> PackedStringArray:
	var words = PackedStringArray()
	var word = ""
	var position = 0
	while position < text.length():
		var character = _plain(text[position])
		if word.is_empty():
			if _is_sign(RrsMacRoman.code_of(character.unicode_at(0))):
				position += 1
				continue
			var phrase_length = _phrase_length(text, position, phrases)
			if phrase_length > 0:
				position += phrase_length + 1
				continue
		position += 1
		if character not in BREAKS:
			word += character
			if word.length() < WORD_RUN_LIMIT:
				continue
		words.append(word)
		word = ""
	if not word.is_empty():
		words.append(word)
	return words

static func normalized(word: String) -> String:
	var kept = ""
	for ii in mini(word.length(), COMPARED_LIMIT):
		var code = RrsMacRoman.code_of(word.unicode_at(ii))
		if code == 0 or code >= FIRST_HIGH_CODE:
			break
		if code >= CAPITAL_A and code <= CAPITAL_Z:
			code += SMALL_OFFSET
		kept += String.chr(code)
	while not kept.is_empty() and _is_trailing_sign(kept.unicode_at(kept.length() - 1)):
		kept = kept.left(-1)
	return kept

static func find_entry(word: String, entries: Array) -> int:
	return _search(word, _listed(entries))

static func is_finished(points: int) -> bool:
	return points >= FINISHED_POINTS

static func bonus(points: int) -> int:
	return BONUS_POINTS if is_finished(points) else 0

static func reminder_turn(turn: int) -> int:
	return posmod(turn, REMINDER_COUNT)

static func region_ready(now: int, last_start: int) -> bool:
	return now >= last_start + REGION_GATE_MILLISECONDS

static func _listed(entries: Array) -> Array:
	var end = entries.find(LIST_END)
	return entries if end < 0 else entries.slice(0, end)

static func _phrases(listed: Array) -> Array:
	var phrases: Array = []
	for entry: String in listed:
		if not entry.begins_with(PHRASE_MARK):
			break
		phrases.append(entry.get_slice(PHRASE_MARK, 1))
	return phrases

static func _search(word: String, listed: Array) -> int:
	var sought = RrsMacRoman.codes(normalized(word))
	if sought.is_empty():
		return -1
	var low = 0
	var high = listed.size() - 1
	while low <= high:
		var middle = (low + high) / 2
		var order = _order(sought, RrsMacRoman.codes(listed[middle]))
		if order == 0:
			return middle
		if order < 0:
			high = middle - 1
		else:
			low = middle + 1
	return -1

static func _order(first: PackedInt32Array, second: PackedInt32Array) -> int:
	for ii in mini(first.size(), second.size()):
		if first[ii] != second[ii]:
			return signi(first[ii] - second[ii])
	return signi(first.size() - second.size())

static func _plain(character: String) -> String:
	var code = RrsMacRoman.code_of(character.unicode_at(0))
	if code == OPENING_DOUBLE_QUOTE:
		return "\""
	if code == OPENING_SINGLE_QUOTE:
		return "'"
	return character

static func _is_sign(code: int) -> bool:
	return SIGN_RANGES.any(func(bounds): return code >= bounds[0] and code <= bounds[1])

static func _is_trailing_sign(code: int) -> bool:
	var is_digit = code >= FIRST_DIGIT and code <= LAST_DIGIT
	var is_letter = code >= FIRST_SMALL and code < PAST_SMALL_Z
	return code < PAST_SMALL_Z and not is_digit and not is_letter

static func _phrase_length(text: String, position: int, phrases: Array) -> int:
	for phrase: String in phrases:
		if text.substr(position, phrase.length()) == phrase:
			return phrase.length()
	return 0
