class_name RrfBoardMeasureSpeeches
extends RefCounted

const BABS = "babs"
const RABBIT = "rabbit"
const STEP_WORK = "work"
const STEP_CLOUD_CLOSE = "cloud_close"
const STEP_CHANGE = "change"
const STEP_CLOUD_OPEN = "cloud_open"
const STEP_BEHIND = "behind"
const STEP_PUSH = "push"
const STEP_GONE = "gone"
const COMMON_PAIRS = 4
const LAST_LEVEL_PAIRS = 2
const LAST_LEVEL = 3
const MIDDLE_LEVEL = 2
const PLURAL = 0
const SINGULAR = 1

var _table: Dictionary
var _random_pick: RrfRandomPick

static func create(table: Dictionary, random_pick: RrfRandomPick) -> RrfBoardMeasureSpeeches:
	var speeches = RrfBoardMeasureSpeeches.new()
	speeches._table = table
	speeches._random_pick = random_pick
	return speeches

func greeting(first_visit: bool) -> Array[Dictionary]:
	var speech: Array[Dictionary] = [_gesture(BABS, "arrive")]
	if first_visit:
		for line in _table["first_visit"]:
			speech.append(_clip(line["speaker"], line["clip"]))
	else:
		speech.append(_clip(BABS, _draw("board_measure_greeting", _table["greetings"])))
	return speech

func order(level: int, unit: int, whole: int, has_half: bool, is_one: bool) -> Array[Dictionary]:
	var pair: int
	if level == LAST_LEVEL:
		pair = COMMON_PAIRS + _random_pick.pick("board_measure_order_last", LAST_LEVEL_PAIRS)
	else:
		pair = _random_pick.pick("board_measure_order", COMMON_PAIRS)
	var speech: Array[Dictionary] = [_clip(BABS, _table["openers"][pair]), _clip(BABS, _table["amounts"][whole - 1])]
	if has_half:
		speech.append(_clip(BABS, _table["half"]))
	speech.append(_clip(BABS, _table["unit_names"][unit][SINGULAR if is_one else PLURAL]))
	speech.append(_clip(BABS, _table["closers"][pair]))
	return speech

func block_name(unit: int) -> Array[Dictionary]:
	return _babs_clips([_table["unit_names"][unit][SINGULAR]])

func tip(number: int) -> Array[Dictionary]:
	return _babs_clips(_table["tips"][number])

func help(level: int, was_stacked: bool, has_block: bool) -> Array[Dictionary]:
	var lines: Dictionary = _table["help"]
	if not was_stacked:
		return _babs_clips(lines["carrying" if has_block else "empty"])
	var speech = _babs_clips(lines["stacked"])
	if level >= MIDDLE_LEVEL:
		speech.append(_clip(BABS, lines["level_%d" % level]))
	return speech

func not_measured() -> Array[Dictionary]:
	return _babs_clips([_draw("board_measure_not_measured", _table["not_measured"])])

func rabbit_line() -> Array[Dictionary]:
	return [_clip(RABBIT, _table["rabbit_line"])]

func idle() -> Array[Dictionary]:
	return _babs_clips([_draw("board_measure_idle", _table["idle"])])

func wrong(too_long: bool) -> Array[Dictionary]:
	var lines: Dictionary = _table["wrong"]
	var side = "too_long" if too_long else "too_short"
	var speech = _babs_clips([
		_draw("board_measure_wrong_opener", lines["openers"]),
		_draw("board_measure_" + side, lines[side]),
	])
	speech.append(_step(STEP_GONE))
	speech.append(_clip(BABS, _draw("board_measure_wrong_end", lines["ends"])))
	return speech

func praise() -> Array[Dictionary]:
	return _babs_clips([_draw("board_measure_praise", _table["praise"])])

func build() -> Array[Dictionary]:
	return [
		_gesture(BABS, "turn"),
		_gesture(BABS, "hammer"),
		_step(STEP_WORK),
		_step(STEP_CLOUD_CLOSE),
		_step(STEP_CHANGE),
		_step(STEP_CLOUD_OPEN),
	]

func project_done(project: int) -> Array[Dictionary]:
	var speech: Array[Dictionary] = [
		_gesture(RABBIT, "rabbit_out"),
		_step(STEP_BEHIND),
		_project_gesture(RABBIT, "rabbit_behind", project),
		_gesture(BABS, "look"),
		_clip(BABS, _table["finished"][project]),
		_gesture(BABS, "turn_back"),
		_clip(RABBIT, _table["rabbit_finished"][project]),
		_step(STEP_PUSH),
		_gesture(RABBIT, "arrive"),
		_clip(BABS, _draw("board_measure_finish_end", _table["finish_ends"])),
	]
	speech.append_array(build())
	return speech

func _draw(site: String, clips: Array) -> String:
	return clips[_random_pick.pick(site, clips.size())]

func _babs_clips(clips: Array) -> Array[Dictionary]:
	var speech: Array[Dictionary] = []
	for clip in clips:
		speech.append(_clip(BABS, clip))
	return speech

func _clip(speaker: String, clip: String) -> Dictionary:
	return {"speaker": speaker, "clip": clip}

func _gesture(speaker: String, gesture_name: String) -> Dictionary:
	return {"speaker": speaker, "gesture": _table["gestures"][gesture_name]}

func _project_gesture(speaker: String, gesture_name: String, project: int) -> Dictionary:
	return {"speaker": speaker, "gesture": _table["gestures"][gesture_name][project]}

func _step(step_name: String) -> Dictionary:
	return {"step": step_name}
