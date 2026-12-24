class_name RrfPicturePaintingSpeeches
extends RefCounted

const SHOW_SLOTS = "slots"
const SHOW_TOOLS = "tools"
const SHOW_COLORS = "colors"
const SHOW_ARROWS = "arrows"
const REMARK_ODDS = 8

var _table: Dictionary
var _random_pick: RrfRandomPick

static func create(table: Dictionary, random_pick: RrfRandomPick) -> RrfPicturePaintingSpeeches:
	var speeches = RrfPicturePaintingSpeeches.new()
	speeches._table = table
	speeches._random_pick = random_pick
	return speeches

func greeting(first_visit: bool) -> Array[Dictionary]:
	var speech: Array[Dictionary] = [_clip(_table["turn_to_player"])]
	if first_visit:
		speech.append(_clip(_table["first_visit_opening"]))
		speech.append_array(_tour())
		for clip in _table["first_visit_closing"]:
			speech.append(_clip(clip))
	else:
		speech.append(_clip(_draw("picture_painting_greeting", _table["greetings"])))
	speech.append(_clip(_table["turn_back"]))
	return speech

func help(is_holding: bool) -> Array[Dictionary]:
	if is_holding:
		return _glance(_draw("picture_painting_hand_full", _table["hand_full"]))
	var speech: Array[Dictionary] = [_clip(_table["turn_to_player"]), _clip(_table["help_opening"])]
	speech.append_array(_tour())
	speech.append(_clip(_table["turn_back"]))
	return speech

func slot_name(slot: int, is_new: bool) -> Array[Dictionary]:
	var speech: Array[Dictionary] = []
	if is_new:
		speech.append({"sound": _table["slot_sound"]})
	speech.append(_clip(_table["turn_to_player"]))
	speech.append(_clip(_table["slot_names"][slot]))
	speech.append(_clip(_table["turn_back"]))
	return speech

func idle() -> Array[Dictionary]:
	return _glance(_draw("picture_painting_idle", _table["idle"]))

func chatter() -> Array[Dictionary]:
	if _random_pick.random.randi_range(0, REMARK_ODDS - 1) == 0:
		return [_clip(_draw("picture_painting_remark", _table["remarks"]))]
	var gestures: Array = _table["painting_gestures"]
	return [_clip(gestures[_random_pick.random.randi_range(0, gestures.size() - 1)])]

func farewell(changed_slot: bool, counts_round: bool, slot: int) -> Array[Dictionary]:
	var speech: Array[Dictionary] = [_clip(_table["turn_to_player"])]
	if changed_slot:
		speech.append(_clip(_draw("picture_painting_farewell", _table["farewells"])))
	elif counts_round:
		speech.append(_clip(_table["new_picture_farewells"][slot]))
	return speech

func _tour() -> Array[Dictionary]:
	var tour: Dictionary = _table["tour"]
	var speech: Array[Dictionary] = [
		_clip(tour["slots"]), {"show": SHOW_SLOTS},
		_clip(tour["tools"]), {"show": SHOW_TOOLS},
		_clip(tour["colors"]), {"show": SHOW_COLORS},
	]
	for clip in tour["stamps"]:
		speech.append(_clip(clip))
	speech.append({"show": SHOW_ARROWS})
	return speech

func _glance(clip: String) -> Array[Dictionary]:
	return [_clip(_table["glance"]), _clip(clip), _clip(_table["glance_back"])]

func _draw(site: String, clips: Array) -> String:
	return clips[_random_pick.pick(site, clips.size())]

func _clip(clip: String) -> Dictionary:
	return {"clip": clip}
