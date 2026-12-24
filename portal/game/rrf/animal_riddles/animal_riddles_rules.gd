class_name RrfAnimalRiddlesRules
extends RefCounted

const SITE_PREFIX = "animal_riddles_"
const SPEAKER_BABS = "babs"
const SPEAKER_VOICE = "voice"
const RIGHT_ON_BOARD = 4
const WRONG_ON_BOARD = 3
const NO_ANIMAL = -1
const HELP_CHOICES = 2
const HELP_RIDDLE = 0

var _table: Dictionary = {}
var _random_pick: RrfRandomPick
var _riddle: Dictionary = {}
var _animals: Array[Dictionary] = []

static func create(table: Dictionary, random_pick: RrfRandomPick) -> RrfAnimalRiddlesRules:
	var rules = RrfAnimalRiddlesRules.new()
	rules._table = table
	rules._random_pick = random_pick
	return rules

func deal(level: int) -> void:
	var rows: Array = _table["levels"][level - 1]
	_riddle = rows[_draw("riddle", rows.size())]
	_animals.clear()
	_deal_animals("right", RIGHT_ON_BOARD, true)
	_deal_animals("wrong", WRONG_ON_BOARD, false)
	_shuffle()

func text() -> String:
	return _riddle["text"]

func clues() -> Array[int]:
	var numbers: Array[int] = []
	numbers.assign(_riddle["clues"].map(func(clue): return int(clue)))
	return numbers

func animals() -> Array[Dictionary]:
	return _animals.duplicate(true)

func greeting(first_visit: bool) -> Array[Dictionary]:
	if not first_visit:
		return _speech([_babs(_table["greeting"])])
	var lines: Array = _table["first_visit"].map(func(clip): return _line(SPEAKER_VOICE if _table["voice_clips"].has(clip) else SPEAKER_BABS, clip))
	lines.append_array(_button_help())
	return _speech(lines)

func riddle_speech() -> Array[Dictionary]:
	var lines: Array = [_babs(_any("riddle_openers"))]
	lines.append_array(_clue())
	return _speech(lines)

func help_speech() -> Array[Dictionary]:
	if _draw("help", HELP_CHOICES) == HELP_RIDDLE:
		return riddle_speech()
	return _speech(_button_help())

func idle_speech() -> Array[Dictionary]:
	var clips: Array = _table["idle"]
	var choice = _draw("idle", clips.size())
	return _speech(_with_arm(choice, clips[choice]))

func found_speech(animal: int) -> Array[Dictionary]:
	return _speech([_babs(_table["found"]), _babs(str(int(_table["animal_base"]) + animal))])

func refused_speech() -> Array[Dictionary]:
	return _speech([_gesture("lever")])

func reward_speech() -> Array[Dictionary]:
	var lines: Array = [
		_babs(_any("praise")),
		_gesture("out"),
		_babs(_any("summary_openers")),
		_gesture("back"),
	]
	lines.append_array(_clue())
	var ends: Array = _table["reward_ends"]
	var choice = _draw("reward_ends", ends.size())
	lines.append_array(_with_arm(choice, ends[choice]))
	return _speech(lines)

func _deal_animals(field: String, amount: int, fits: bool) -> void:
	var fields: Array = _riddle[field]
	var chosen: Array[int] = []
	while chosen.size() < amount:
		var animal = int(fields[_draw(field, fields.size())])
		if animal != NO_ANIMAL and not chosen.has(animal):
			chosen.append(animal)
			_animals.append({"animal": animal, "fits": fits})

func _shuffle() -> void:
	for ii in range(_animals.size() - 1, 0, -1):
		var jj = _random_pick.random.randi_range(0, ii)
		var held = _animals[ii]
		_animals[ii] = _animals[jj]
		_animals[jj] = held

func _clue() -> Array:
	var lines: Array = []
	for clue in clues():
		if not lines.is_empty():
			lines.append(_babs(_table["clue_joint"]))
		lines.append(_babs(str(int(_table["clue_base"]) + clue)))
	return lines

func _button_help() -> Array:
	var clips: Array = _table["button_help"]
	return [_babs(clips[0]), {"button_show": true}, _babs(clips[1])]

func _with_arm(choice: int, clip: String) -> Array:
	if choice == 0:
		return [_gesture("out"), _babs(clip), _gesture("back")]
	return [_babs(clip)]

func _draw(site: String, count: int) -> int:
	return _random_pick.pick(SITE_PREFIX + site, count)

func _any(field: String) -> String:
	var clips: Array = _table[field]
	return clips[_draw(field, clips.size())]

func _line(speaker: String, clip: String) -> Dictionary:
	return {"speaker": speaker, "clip": clip}

func _babs(clip: String) -> Dictionary:
	return _line(SPEAKER_BABS, clip)

func _gesture(gesture_name: String) -> Dictionary:
	return {"gesture": _table["gestures"][gesture_name]}

func _speech(lines: Array) -> Array[Dictionary]:
	var speech: Array[Dictionary] = []
	speech.assign(lines)
	return speech
