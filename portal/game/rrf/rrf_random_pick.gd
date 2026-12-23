class_name RrfRandomPick
extends RefCounted

const HISTORY_LIMIT = 4

var random = RandomNumberGenerator.new()
var _histories: Dictionary = {}

func pick(site: String, count: int) -> int:
	if count <= 0:
		return 0
	var history: Array = _histories.get(site, [])
	var refused = history.slice(maxi(0, history.size() - mini(count - 1, HISTORY_LIMIT)))
	var choices = range(count).filter(func(choice): return not refused.has(choice))
	var picked: int = choices[random.randi_range(0, choices.size() - 1)]
	history.append(picked)
	if history.size() > HISTORY_LIMIT:
		history.pop_front()
	_histories[site] = history
	return picked
