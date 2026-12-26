class_name RrsProgress
extends RefCounted

const NEW_PLAYER_ACTIVITY = -2
const RETURNING_ACTIVITY = -1
const WORLD_OPENED_ACTIVITY = 0
const NOT_FINISHED = 0
const FINISHED = 1
const SONG_DUE = -1
const LAST_RUNWAY = 11
const LAST_SKILLWAY = 29
const LAST_MIRROR = 11
const LAST_ACTIVITY = 11
const LAST_STAGE = 12
const FIRST_SKILLWAYS_OF_PARTS = [0, 10, 20]
const SKILLWAY_ROOM_COUNT = 30
const RUNWAY_COUNT = 12
const WORLD_VIEW_COUNT = 6
const MAXIMUM_TOTAL_POINTS = 99999
const RANKED_LIMIT_COUNT = 5
const RESULT_FIELDS = ["points_earned", "points_possible", "activity_points", "bonus_points"]

const ENTRY_WORLD = "world"
const ENTRY_SONG = "song"
const ENTRY_CLOSING = "closing"
const ENTRY_SKILLWAY = "skillway_entrance"
const ENTRY_RUNWAY = "runway_entrance"
const ENTRY_MIRROR = "mirror"
const ENTRY_ACTIVITY_ROOM = "activity_room"
const SCREEN_MIRROR_HALL = "mirror_hall"
const SCREEN_TOWER_ROOM = "tower_room"

static func new_record(random: RandomNumberGenerator) -> Dictionary:
	var record = _blank_record()
	for room in SKILLWAY_ROOM_COUNT:
		record.skillway_sets[room] = random.randi_range(0, 1)
	return record

static func restored(stored: Dictionary) -> Dictionary:
	var record = _blank_record()
	record.place = _clean(stored, "place", 0, 1000)
	record.world_view = _clean(stored, "world_view", 0, WORLD_VIEW_COUNT - 1)
	record.activity = _clean(stored, "activity", NEW_PLAYER_ACTIVITY, LAST_ACTIVITY)
	record.runway = _clean(stored, "runway", 0, LAST_RUNWAY)
	record.skillway = _clean(stored, "skillway", 0, LAST_SKILLWAY)
	record.mirror = _clean(stored, "mirror", 0, LAST_MIRROR)
	record.finished = _clean(stored, "finished", SONG_DUE, FINISHED)
	record.rewarded = _clean(stored, "rewarded", 0, LAST_STAGE)
	record.stage = _clean(stored, "stage", 0, LAST_STAGE)
	for field in RESULT_FIELDS:
		record[field] = _clean(stored, field, -MAXIMUM_TOTAL_POINTS, MAXIMUM_TOTAL_POINTS)
	record.total_points = _clean(stored, "total_points", 0, MAXIMUM_TOTAL_POINTS)
	record.rank = _clean(stored, "rank", 0, RANKED_LIMIT_COUNT)
	_restore_bits(record.skillway_sets, stored.get("skillway_sets"))
	_restore_bits(record.runway_seen, stored.get("runway_seen"))
	return record

static func door_is_open(record: Dictionary, door: Dictionary) -> bool:
	if not door.has("leads_to"):
		return false
	return record.stage >= int(door.open_from_stage) and record.stage <= int(door.open_to_stage)

static func find_door(doors: Array, region: int) -> Dictionary:
	for door in doors:
		if int(door.region) == region:
			return door
	return {}

static func take_door(record: Dictionary, region: int, doors: Array) -> bool:
	var door = find_door(doors, region)
	if not door_is_open(record, door):
		return false
	var row: Dictionary = door.leads_to
	record.skillway = int(row.skillway_position)
	record.runway = int(row.runway)
	record.mirror = int(row.mirror)
	record.activity = int(row.activity)
	record.place = maxi(record.place, int(row.play_order_position))
	return true

static func advance(record: Dictionary, play_order: Array) -> bool:
	_advance_counter(record, _entry_name(play_order, record.place))
	record.place = mini(record.place + 1, play_order.size() - 1)
	var entry: Dictionary = play_order[record.place]
	if entry.has("skip"):
		record.place = mini(record.place + int(entry.skip), play_order.size() - 1)
		return false
	match _entry_name(play_order, record.place):
		ENTRY_SONG, ENTRY_CLOSING:
			record.finished = SONG_DUE
			record.activity = RETURNING_ACTIVITY
		ENTRY_ACTIVITY_ROOM:
			record.activity = maxi(record.activity, 0)
			record.stage = maxi(record.stage, record.activity)
			record.finished = NOT_FINISHED
			return true
		ENTRY_MIRROR:
			record.finished = NOT_FINISHED
			return true
	return false

static func current_stop(record: Dictionary, play_order: Array) -> Dictionary:
	var entry_name = _entry_name(play_order, record.place)
	var part = record.world_view / 2
	var stop = {"screen": entry_name, "song": 0, "tower_row": part}
	if entry_name == ENTRY_MIRROR:
		stop.screen = SCREEN_MIRROR_HALL
	elif entry_name == ENTRY_SONG:
		if record.finished == NOT_FINISHED:
			stop.screen = SCREEN_TOWER_ROOM
		elif part >= 2:
			stop.screen = ENTRY_CLOSING
		else:
			stop.song = part + 1
	return stop

static func mark_finished(record: Dictionary) -> void:
	record.finished = FINISHED

static func mark_rewarded(record: Dictionary) -> void:
	record.rewarded = clampi(record.activity + 1, record.rewarded, LAST_STAGE)

static func song_started(record: Dictionary) -> void:
	record.finished = NOT_FINISHED

static func world_opened(record: Dictionary) -> void:
	if record.activity == NEW_PLAYER_ACTIVITY:
		record.activity = WORLD_OPENED_ACTIVITY

static func returning_sign_in(record: Dictionary) -> void:
	if record.place == 0 and record.activity != NEW_PLAYER_ACTIVITY:
		record.activity = RETURNING_ACTIVITY

static func store_result(record: Dictionary, earned: int, possible: int, activity_points: int, bonus_points: int) -> void:
	record.points_earned = earned
	record.points_possible = possible
	record.activity_points = activity_points
	record.bonus_points = bonus_points

static func commit_result(record: Dictionary, rank_limits: Array) -> Dictionary:
	var result = {"old_total": record.total_points, "old_rank": record.rank}
	for field in RESULT_FIELDS:
		result[field] = record[field]
		record[field] = 0
	record.total_points = clampi(record.total_points + result.activity_points + result.bonus_points, 0, MAXIMUM_TOTAL_POINTS)
	var reached = 0
	for ii in mini(RANKED_LIMIT_COUNT, rank_limits.size()):
		if record.total_points >= int(rank_limits[ii]):
			reached = ii + 1
	record.rank = maxi(record.rank, reached)
	record.stage = maxi(record.stage, record.rewarded)
	result["total"] = record.total_points
	result["rank"] = record.rank
	result["stage"] = record.stage
	return result

static func flip_skillway_set(record: Dictionary, room: int) -> bool:
	if room < 0 or room >= SKILLWAY_ROOM_COUNT:
		return false
	record.skillway_sets[room] = 1 - record.skillway_sets[room]
	return true

static func mark_runway_seen(record: Dictionary, runway: int) -> bool:
	if runway < 0 or runway >= RUNWAY_COUNT:
		return false
	var seen = record.runway_seen[runway] == 1
	record.runway_seen[runway] = 1
	return seen

static func _advance_counter(record: Dictionary, entry_name: String) -> void:
	match entry_name:
		ENTRY_RUNWAY:
			record.runway = mini(record.runway + 1, LAST_RUNWAY)
		ENTRY_SKILLWAY:
			var step = 2 if FIRST_SKILLWAYS_OF_PARTS.has(record.skillway) else 1
			record.skillway = mini(record.skillway + step, LAST_SKILLWAY)
		ENTRY_ACTIVITY_ROOM:
			record.activity = mini(record.activity + 1, LAST_ACTIVITY)
		ENTRY_MIRROR:
			record.mirror = mini(record.mirror + 1, LAST_MIRROR)

static func _entry_name(play_order: Array, place: int) -> String:
	return str(play_order[clampi(place, 0, play_order.size() - 1)].get("screen", ""))

static func _blank_record() -> Dictionary:
	var record = {"place": 0, "world_view": 0, "activity": NEW_PLAYER_ACTIVITY, "runway": 0, "skillway": 0, "mirror": 0, "finished": NOT_FINISHED, "rewarded": 0, "stage": 0, "total_points": 0, "rank": 0}
	for field in RESULT_FIELDS:
		record[field] = 0
	for bits in [["skillway_sets", SKILLWAY_ROOM_COUNT], ["runway_seen", RUNWAY_COUNT]]:
		var filled: Array = []
		filled.resize(bits[1])
		filled.fill(0)
		record[bits[0]] = filled
	return record

static func _clean(stored: Dictionary, field: String, minimum: int, maximum: int) -> int:
	var value = stored.get(field)
	if not (value is float or value is int):
		return clampi(NEW_PLAYER_ACTIVITY if field == "activity" else 0, minimum, maximum)
	return clampi(int(value), minimum, maximum)

static func _restore_bits(target: Array, stored: Variant) -> void:
	if not stored is Array:
		return
	for ii in mini(target.size(), stored.size()):
		target[ii] = 1 if (stored[ii] is float or stored[ii] is int) and int(stored[ii]) == 1 else 0
