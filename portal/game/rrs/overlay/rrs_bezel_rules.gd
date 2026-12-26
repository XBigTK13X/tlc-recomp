class_name RrsBezelRules
extends RefCounted

const ACTIVITIES = "activities"
const STAGES = "stages"
const THOUSAND = 1000

var table: Dictionary = {}
var random: RandomNumberGenerator = null
var explains_next = false

static func create(bezel_table: Dictionary, generator: RandomNumberGenerator) -> RrsBezelRules:
	var rules = RrsBezelRules.new()
	rules.table = bezel_table
	rules.random = generator
	return rules

static func points_text(points: int) -> String:
	var capped = mini(points, RrsProgress.MAXIMUM_TOTAL_POINTS)
	if capped < THOUSAND:
		return str(capped)
	return "%d,%03d" % [capped / THOUSAND, capped % THOUSAND]

static func shown_pictures(count: int) -> Array[int]:
	var pictures: Array[int] = []
	pictures.assign(range(count + 1))
	return pictures

static func slide_position(from: int, to: int, step: int) -> int:
	return int(move_toward(from, to, step))

func next_line(group: String, count: int) -> String:
	var explains = explains_next
	explains_next = not explains_next
	var entry: Dictionary
	if group == ACTIVITIES:
		if not explains:
			entry = table.activity_counts[count]
		else:
			entry = table.no_activities if count == 0 else table.about_activities
	else:
		entry = table.about_stages if explains else table.stage_counts[count]
	var sounds: Array = entry.sounds
	return str(sounds[random.randi_range(0, sounds.size() - 1)])
