class_name RrkCampLibraryRules
extends RefCounted

const CHARACTER_COUNT = 4
const PLACE_COUNT = 4
const OPTION_COUNT = 3
const PAGE_COUNT = 4
const SHELF_SIZE = 16
const RECORD_SIZE = 5
const NONE = -1
const QUESTION_GROUPS = ["place_question", "weather_question", "animal_question", "action_question"]
const COMPLETED_GROUPS = ["place", "weather", "animal", "action"]

var table: Dictionary = {}
var character = NONE
var place = NONE
var weather = NONE
var animal = NONE
var action = NONE
var page = 0
var books: Array = []
var next_slot = 0
var shelf_full = false
var _pronoun_indices: Array = []

static func create(story_table: Dictionary, stored_books: Array) -> RrkCampLibraryRules:
	var rules = RrkCampLibraryRules.new()
	rules.table = story_table
	rules._index_pronouns()
	for slot in SHELF_SIZE:
		var record = stored_books[slot] if slot < stored_books.size() and stored_books[slot] is Array else []
		rules.books.append(record.duplicate() if record.size() == RECORD_SIZE else _empty_record())
	rules.next_slot = SHELF_SIZE
	for slot in SHELF_SIZE:
		if _is_empty(rules.books[slot]):
			rules.next_slot = slot
			break
	rules.shelf_full = rules.next_slot == SHELF_SIZE
	if rules.shelf_full:
		rules.next_slot = 0
	return rules

static func _empty_record() -> Array:
	return [NONE, NONE, NONE, NONE, NONE]

static func _is_empty(record: Array) -> bool:
	return record.is_empty() or int(record[0]) < 0

func begin_story(character_index: int) -> void:
	character = character_index
	place = NONE
	weather = NONE
	animal = NONE
	action = NONE
	page = 0

func choose(option: int) -> bool:
	var limit = PLACE_COUNT if page == 0 else OPTION_COUNT
	if character < 0 or option < 0 or option >= limit:
		return false
	match page:
		0:
			if option != place:
				weather = NONE
				animal = NONE
				action = NONE
			place = option
		1:
			weather = option
		2:
			animal = option
		_:
			action = option
	return true

func chosen(page_index: int) -> int:
	match page_index:
		0:
			return place
		1:
			return weather
		2:
			return animal
		3:
			return action
	return NONE

func can_go_forward() -> bool:
	return chosen(page) != NONE

func go_forward() -> bool:
	if not can_go_forward() or page >= PAGE_COUNT - 1:
		return false
	page += 1
	return true

func go_back() -> bool:
	if page <= 0:
		return false
	page -= 1
	return true

func is_complete() -> bool:
	return character >= 0 and place >= 0 and weather >= 0 and animal >= 0 and action >= 0

func pronoun_index() -> int:
	return _pronoun_indices[character] if character >= 0 and character < _pronoun_indices.size() else 0

func text_key(page_index: int) -> String:
	var rows = table.pages[page_index]
	if chosen(page_index) == NONE:
		return rows.question[_question_index(page_index)]
	return rows.completed[_completed_index(page_index)]

func clip(page_index: int) -> Dictionary:
	var asked = chosen(page_index) == NONE
	var group: String = QUESTION_GROUPS[page_index] if asked else COMPLETED_GROUPS[page_index]
	var cue_index = _question_cue_index(page_index) if asked else _completed_cue_index(page_index)
	var cue_rows: Array = table.cues[group]
	return {"sound": _sound(page_index, asked), "cues": cue_rows[cue_index]}

func option_clip(page_index: int, option: int) -> String:
	match page_index:
		0:
			return table.places[option].name_clip
		1:
			return table.weather_names[option]
		2:
			return table.animal_names[maxi(place, 0)][option]
	return table.action_names[maxi(place, 0)][option]

func option_count(page_index: int) -> int:
	return PLACE_COUNT if page_index == 0 else OPTION_COUNT

func load_book(slot: int) -> bool:
	if slot < 0 or slot >= SHELF_SIZE or _is_empty(books[slot]):
		return false
	var record: Array = books[slot]
	character = int(record[0])
	place = int(record[1])
	weather = int(record[2])
	animal = int(record[3])
	action = int(record[4])
	page = 0
	return true

func book_count() -> int:
	return SHELF_SIZE if shelf_full else next_slot

func save_story() -> Dictionary:
	if not is_complete():
		return {}
	var slot = next_slot
	var line: String = table.saved_lines[1 if shelf_full else 0]
	books[slot] = [character, place, weather, animal, action]
	next_slot = slot + 1
	if next_slot >= SHELF_SIZE:
		next_slot = 0
		shelf_full = true
	return {"slot": slot, "books": books.duplicate(true), "line": line}

func _question_index(page_index: int) -> int:
	match page_index:
		0:
			return character
		1:
			return pronoun_index()
	return character * PLACE_COUNT + place

func _question_cue_index(page_index: int) -> int:
	return character * PLACE_COUNT + place if page_index == 2 else character

func _completed_index(page_index: int) -> int:
	match page_index:
		0:
			return character * PLACE_COUNT + place
		1:
			return pronoun_index() * OPTION_COUNT + weather
		2:
			return (character * PLACE_COUNT + place) * OPTION_COUNT + animal
	return (character * PLACE_COUNT + place) * OPTION_COUNT + action

func _completed_cue_index(page_index: int) -> int:
	if page_index == 1:
		return character * OPTION_COUNT + weather
	return _completed_index(page_index)

func _sound(page_index: int, asked: bool) -> String:
	match page_index:
		0:
			return table.characters[character].place_question if asked else table.place_clips[_completed_index(0)]
		1:
			return table.weather_questions[pronoun_index()] if asked else table.weather_clips[_completed_index(1)]
		2:
			return table.animal_questions[_question_index(2)] if asked else table.animal_clips[_completed_index(2)]
	return table.characters[character].action_question if asked else table.action_clips[_completed_index(3)]

func _index_pronouns() -> void:
	var order: Array = []
	for row in table.get("characters", []):
		if not order.has(row.pronoun):
			order.append(row.pronoun)
		_pronoun_indices.append(order.find(row.pronoun))
