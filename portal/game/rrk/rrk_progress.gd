class_name RrkProgress
extends RefCounted

const SUPPLY_MAX = 12
const SETTER_MAX = 13
const SUPPLIES_PER_LEVEL = 3
const LEVEL_COUNT = 4
const BONUS_TRIGGER_COUNT = 6
const STORY_EVEN_LIMIT = 11
const STORY_ODD_LIMIT = 23
const STORY_ODD_START = 12
const TRIVIA_EVEN_LIMIT = 20
const TRIVIA_ODD_LIMIT = 41
const TRIVIA_ODD_START = 20
const VISITED_COUNT = 15
const LIBRARY_BOOK_COUNT = 16
const LIBRARY_BOOK_SIZE = 5
const STORY_STEP_DIVISOR = 5
const ANNOUNCE_NONE = 0
const ANNOUNCE_SITE_FULL = 0xb
const ANNOUNCE_BONUS_OFFSET = 5

static func new_record() -> Dictionary:
	var library_books: Array = []
	for ii in LIBRARY_BOOK_COUNT:
		library_books.append(_filled(LIBRARY_BOOK_SIZE, -1))
	return {
		"counters": _filled(RrkAssets.PATH_COUNT, 0),
		"bonus": _filled(RrkAssets.PATH_COUNT, 0),
		"intro_flags": _filled(RrkAssets.PATH_COUNT, 0),
		"scene_e_flags": _filled(RrkAssets.PATH_COUNT, 0),
		"practice_levels": _filled(RrkAssets.PATH_COUNT, 1),
		"visited": _filled(VISITED_COUNT, 0),
		"library_books": library_books,
		"factoid_id": 0,
		"factoid_ver": 0,
		"story_ver": 0,
		"story_id": 0,
		"story_limit": STORY_EVEN_LIMIT,
		"trivia_limit": TRIVIA_EVEN_LIMIT,
		"music": 1,
		"printing": 1,
		"speech": 1,
		"spike_speed": 0,
		"painting": [],
	}

static func restored(stored: Dictionary) -> Dictionary:
	var record = new_record()
	record.counters = _clean_array(stored.get("counters"), RrkAssets.PATH_COUNT, 0, 0, SUPPLY_MAX)
	record.bonus = _clean_array(stored.get("bonus"), RrkAssets.PATH_COUNT, 0, 0, 1)
	record.intro_flags = _clean_array(stored.get("intro_flags"), RrkAssets.PATH_COUNT, 0, 0, 1)
	record.scene_e_flags = _clean_array(stored.get("scene_e_flags"), RrkAssets.PATH_COUNT, 0, 0, 1)
	record.practice_levels = _clean_array(stored.get("practice_levels"), RrkAssets.PATH_COUNT, 1, 1, LEVEL_COUNT)
	record.visited = _clean_array(stored.get("visited"), VISITED_COUNT, 0, 0, 1)
	var stored_books = stored.get("library_books")
	for ii in LIBRARY_BOOK_COUNT:
		var book = stored_books[ii] if stored_books is Array and ii < stored_books.size() else null
		record.library_books[ii] = _clean_array(book, LIBRARY_BOOK_SIZE, -1, -1, 0x7fffffff)
	record.factoid_id = maxi(int(stored.get("factoid_id", 0)), 0)
	record.factoid_ver = maxi(int(stored.get("factoid_ver", 0)), 0)
	record.story_ver = maxi(int(stored.get("story_ver", 0)), 0)
	record.story_id = maxi(int(stored.get("story_id", 0)), 0)
	record.story_limit = story_limit_for(record.story_ver)
	record.trivia_limit = TRIVIA_ODD_LIMIT if int(stored.get("trivia_limit", TRIVIA_EVEN_LIMIT)) == TRIVIA_ODD_LIMIT else TRIVIA_EVEN_LIMIT
	for key in ["music", "printing", "speech"]:
		record[key] = 1 if int(stored.get(key, 1)) != 0 else 0
	record.painting = RrkPlayfulPaintingRules.cleaned(stored.get("painting"))
	record.spike_speed = clampi(int(stored.get("spike_speed", 0)), 0, 3)
	return record

static func story_limit_for(story_ver: int) -> int:
	return STORY_ODD_LIMIT if story_ver % 2 == 1 else STORY_EVEN_LIMIT

static func valid_path(path: int) -> bool:
	return path >= 1 and path <= RrkAssets.PATH_COUNT

static func counter(record: Dictionary, path: int) -> int:
	return record.counters[path - 1] if valid_path(path) else 0

static func set_counter(record: Dictionary, path: int, value: int) -> bool:
	if not valid_path(path) or value < 0 or value > SETTER_MAX:
		return false
	record.counters[path - 1] = value
	return true

static func award_supply(record: Dictionary, path: int) -> bool:
	if not valid_path(path) or counter(record, path) >= SUPPLY_MAX:
		return false
	record.counters[path - 1] += 1
	return true

static func bonus(record: Dictionary, path: int) -> int:
	return record.bonus[path - 1] if valid_path(path) else 0

static func bonus_due(record: Dictionary, path: int) -> bool:
	return valid_path(path) and counter(record, path) == BONUS_TRIGGER_COUNT and bonus(record, path) == 0

static func award_bonus(record: Dictionary, path: int) -> bool:
	if not valid_path(path) or bonus(record, path) != 0:
		return false
	record.bonus[path - 1] = 1
	return true

static func level(record: Dictionary, path: int, practice: bool) -> int:
	if not valid_path(path):
		return 1
	if practice:
		return record.practice_levels[path - 1]
	var supplies = counter(record, path)
	return LEVEL_COUNT if supplies >= SUPPLY_MAX else supplies / SUPPLIES_PER_LEVEL + 1

static func practice_level(record: Dictionary, path: int) -> int:
	return record.practice_levels[path - 1] if valid_path(path) else 1

static func set_practice_level(record: Dictionary, path: int, new_level: int) -> bool:
	if not valid_path(path) or new_level < 1 or new_level > LEVEL_COUNT:
		return false
	record.practice_levels[path - 1] = new_level
	return true

static func total_counters(record: Dictionary) -> int:
	return record.counters.reduce(func(sum, value): return sum + value, 0)

static func total_collected(record: Dictionary) -> int:
	return total_counters(record) + record.bonus.reduce(func(sum, value): return sum + value, 0)

static func is_complete(record: Dictionary) -> bool:
	return total_collected(record) == RrkAssets.SUPPLY_TOTAL

static func playthrough_is_second(record: Dictionary) -> bool:
	return record.story_ver % 2 == 1

static func reset_for_replay(record: Dictionary) -> void:
	var fresh = new_record()
	for key in ["counters", "bonus", "intro_flags"]:
		record[key] = fresh[key]
	for ii in range(1, LIBRARY_BOOK_COUNT):
		record.library_books[ii] = fresh.library_books[ii]
	var trivia_was_odd = record.factoid_id % 2 == 1
	record.factoid_ver += 1
	record.story_ver += 1
	record.story_limit = story_limit_for(record.story_ver)
	record.story_id = STORY_ODD_START if record.story_ver % 2 == 1 else 0
	record.trivia_limit = TRIVIA_ODD_LIMIT if trivia_was_odd else TRIVIA_EVEN_LIMIT
	record.factoid_id = TRIVIA_ODD_START if trivia_was_odd else 0

static func story_due(record: Dictionary) -> bool:
	var step = total_counters(record) / STORY_STEP_DIVISOR
	var story_id: int = record.story_id
	if record.story_ver % 2 == 0:
		return story_id < step and story_id < STORY_EVEN_LIMIT
	var position = story_id - STORY_ODD_START if story_id > STORY_EVEN_LIMIT else story_id
	return position < step and story_id < STORY_ODD_LIMIT

static func next_story_clip(record: Dictionary) -> int:
	record.story_id += 1
	if record.story_id > record.story_limit:
		record.story_id = 1
	return record.story_id

static func lenny_next(record: Dictionary, limit: int) -> int:
	record.factoid_id += 1
	if record.factoid_id > limit:
		record.factoid_id = 1
	return record.factoid_id

static func departure_snapshot(record: Dictionary, path: int) -> Dictionary:
	return {"path": path, "counters": record.counters.duplicate(), "bonus": record.bonus.duplicate()}

static func announcement_code(record: Dictionary, snapshot: Dictionary) -> int:
	if snapshot.is_empty() or not valid_path(int(snapshot.get("path", 0))):
		return ANNOUNCE_NONE
	var path: int = snapshot.path
	var before: int = snapshot.counters[path - 1]
	var now = counter(record, path)
	var code = ANNOUNCE_NONE
	if before < now:
		code = path
	if before == SUPPLY_MAX and now == SUPPLY_MAX:
		code = ANNOUNCE_SITE_FULL
	if snapshot.bonus[path - 1] != bonus(record, path):
		code = path + ANNOUNCE_BONUS_OFFSET
	return code

static func _filled(size: int, value: int) -> Array:
	var values: Array = []
	values.resize(size)
	values.fill(value)
	return values

static func _clean_array(stored, size: int, fallback: int, minimum: int, maximum: int) -> Array:
	var values = _filled(size, fallback)
	if stored is Array:
		for ii in mini(size, stored.size()):
			if stored[ii] is float or stored[ii] is int:
				values[ii] = clampi(int(stored[ii]), minimum, maximum)
	return values
