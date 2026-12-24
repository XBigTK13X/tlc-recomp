class_name RrfProgress
extends RefCounted

const START_LEVEL = 1
const HIGHEST_LEVEL = 3
const PAINTING_ACTIVITY = "picture_painting"
const FIELD_LEVELS = "levels"
const FIELD_ROUNDS = "rounds"
const FIELD_SOLVED = "solved"
const FIELD_FIRST_VISITS = "first_visits"
const FIELD_HOUR_SHOWN = "hour_shown"
const FIELD_PROJECTS = "projects"
const PROJECT_ACTIVITY = "board_measure"

var record: Dictionary = {}
var table: Dictionary = {}

static func create(profile_record: Dictionary, clock_table: Dictionary) -> RrfProgress:
	var progress = RrfProgress.new()
	progress.record = profile_record
	progress.table = clock_table
	return progress

static func new_record() -> Dictionary:
	return {FIELD_LEVELS: {}, FIELD_ROUNDS: {}, FIELD_SOLVED: {}, FIELD_FIRST_VISITS: {}, FIELD_HOUR_SHOWN: 0, FIELD_PROJECTS: 0}

static func restored(stored: Dictionary) -> Dictionary:
	var created = new_record()
	_restore_counts(stored, created, FIELD_LEVELS, START_LEVEL, HIGHEST_LEVEL)
	_restore_counts(stored, created, FIELD_ROUNDS, 0, -1)
	_restore_counts(stored, created, FIELD_SOLVED, 0, -1)
	var visits = stored.get(FIELD_FIRST_VISITS, {})
	if visits is Dictionary:
		for screen_name in visits:
			if visits[screen_name] is bool:
				created[FIELD_FIRST_VISITS][str(screen_name)] = visits[screen_name]
	created[FIELD_HOUR_SHOWN] = maxi(0, _number(stored.get(FIELD_HOUR_SHOWN, 0)))
	created[FIELD_PROJECTS] = maxi(0, _number(stored.get(FIELD_PROJECTS, 0)))
	return created

static func _restore_counts(stored: Dictionary, created: Dictionary, field: String, lowest: int, highest: int) -> void:
	var values = stored.get(field, {})
	if not values is Dictionary:
		return
	for entry_name in values:
		var value = maxi(lowest, _number(values[entry_name]))
		created[field][str(entry_name)] = value if highest < 0 else mini(value, highest)

static func _number(value) -> int:
	return int(value) if value is int or value is float else 0

func count_round(activity: String) -> bool:
	var rule = _rule(activity)
	if rule.is_empty():
		return false
	var count = mini(rounds(activity) + 1, int(rule.rounds))
	var earned = START_LEVEL
	if count >= int(rule.level_3_rounds):
		earned = HIGHEST_LEVEL
	elif count >= int(rule.level_2_rounds):
		earned = START_LEVEL + 1
	var new_level = maxi(level(activity), earned)
	var changed = count != rounds(activity) or new_level != level(activity)
	record[FIELD_ROUNDS][activity] = count
	record[FIELD_LEVELS][activity] = new_level
	return changed

func level(activity: String) -> int:
	return int(record[FIELD_LEVELS].get(activity, START_LEVEL))

func finished_projects() -> int:
	return _number(record.get(FIELD_PROJECTS, 0))

func finish_project() -> void:
	count_round(PROJECT_ACTIVITY)
	record[FIELD_PROJECTS] = finished_projects() + 1

func rounds(activity: String) -> int:
	return int(record[FIELD_ROUNDS].get(activity, 0))

func is_complete(activity: String) -> bool:
	var rule = _rule(activity)
	return not rule.is_empty() and rounds(activity) >= int(rule.rounds)

func total_rounds() -> int:
	var total = 0
	for rule in table.activities:
		total += mini(rounds(rule.activity), int(rule.rounds))
	return total

func hour() -> int:
	return mini(total_rounds() / int(table.rounds_per_hour), int(table.final_hour))

func hours_left() -> int:
	return maxi(1, int(table.final_hour) - hour())

func hour_shown() -> int:
	return int(record[FIELD_HOUR_SHOWN])

func due_hour() -> int:
	return hour() if hour() > hour_shown() else 0

func mark_hour_shown(shown: int) -> bool:
	if shown <= hour_shown():
		return false
	record[FIELD_HOUR_SHOWN] = shown
	return true

func raise_paintings(saved_count: int) -> bool:
	var rule = _rule(PAINTING_ACTIVITY)
	if rule.is_empty():
		return false
	var count = mini(saved_count, int(rule.rounds))
	if count <= rounds(PAINTING_ACTIVITY):
		return false
	record[FIELD_ROUNDS][PAINTING_ACTIVITY] = count
	return true

func is_finished() -> bool:
	return total_rounds() >= int(table.total_rounds) and hour_shown() >= int(table.final_hour)

func solved(place: String) -> int:
	return int(record[FIELD_SOLVED].get(place, 0))

func count_solved(place: String) -> void:
	record[FIELD_SOLVED][place] = solved(place) + 1

func is_first_visit(screen_name: String) -> bool:
	return record[FIELD_FIRST_VISITS].get(screen_name, true)

func clear_first_visit(screen_name: String) -> bool:
	if not is_first_visit(screen_name):
		return false
	record[FIELD_FIRST_VISITS][screen_name] = false
	return true

func _rule(activity: String) -> Dictionary:
	for rule in table.get("activities", []):
		if rule.activity == activity:
			return rule
	return {}
