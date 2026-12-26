class_name RrsSkillwaySpeech
extends RefCounted

const SHORT_WAIT_MILLISECONDS = 10000
const LONG_WAIT_MILLISECONDS = 60000
const WALKING_LINE = 0
const REACH_LINE = 1

var memory: Dictionary
var _rule_count: int
var _how_to_count: int
var _rule_position = 0
var _rule_turn = true

func _init(rule_count: int, how_to_count: int, shared_memory: Dictionary) -> void:
	_rule_count = rule_count
	_how_to_count = how_to_count
	memory = shared_memory
	for key in ["walk_left", "walk_right", "pressed_up", "reached"]:
		if not memory.has(key):
			memory[key] = false
	if not memory.has("how_to"):
		memory["how_to"] = 0
	if not memory.has("short_wait"):
		memory["short_wait"] = false
	if not _walking_learned() or not memory["reached"]:
		memory["short_wait"] = true
		memory["how_to"] = 0

func idle_milliseconds() -> int:
	return SHORT_WAIT_MILLISECONDS if memory["short_wait"] else LONG_WAIT_MILLISECONDS

func learn_left() -> void:
	memory["walk_left"] = true

func learn_right() -> void:
	memory["walk_right"] = true

func learn_up() -> void:
	memory["pressed_up"] = true

func learn_reach() -> void:
	memory["reached"] = true

func learn_picture() -> void:
	learn_left()
	learn_right()
	learn_up()

func next() -> Array:
	if _rule_turn:
		_rule_turn = false
		var rule_line = _rule_position % _rule_count
		_rule_position += 1
		return [{"rule": rule_line}]
	_rule_turn = true
	return _next_how_to()

func _walking_learned() -> bool:
	return memory["walk_left"] and memory["walk_right"] and memory["pressed_up"]

func _next_how_to() -> Array:
	var position: int = memory["how_to"]
	var guard = 0
	while guard < _how_to_count:
		if position == WALKING_LINE and memory["reached"]:
			position += 1
		elif position == REACH_LINE and _walking_learned():
			position += 1
		else:
			break
		guard += 1
	if position == WALKING_LINE:
		if _walking_learned():
			_rule_turn = false
			memory["how_to"] = position + 1
			return [{"how_to": position}]
		memory["how_to"] = REACH_LINE + 1
		memory["short_wait"] = false
		return [{"how_to": WALKING_LINE}, {"how_to": REACH_LINE}]
	if position == REACH_LINE:
		memory["how_to"] = REACH_LINE + 1
		memory["short_wait"] = false
		return [{"how_to": position}]
	memory["how_to"] = (position + 1) % _how_to_count
	return [{"how_to": position}]

static func other_draw(count: int, last: int, random: RandomNumberGenerator) -> int:
	var drawn = random.randi_range(0, count - 1)
	if drawn == last:
		drawn = (drawn + 1) % count
	return drawn
