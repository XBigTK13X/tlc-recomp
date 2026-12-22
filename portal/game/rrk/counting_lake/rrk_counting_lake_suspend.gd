class_name RrkCountingLakeSuspend
extends RefCounted

var decor: Array = []
var _hidden: Dictionary = {}

func apply(suspended: bool, board: RrkCountingLakeBoard, spike: RrkCountingLakeSpike) -> void:
	if board != null:
		board.set_suspended(suspended)
	if not suspended:
		for player in _hidden:
			if is_instance_valid(player):
				player.visible = _hidden[player]
		_hidden.clear()
		return
	var players: Array = decor.duplicate()
	if spike != null:
		players += [spike.spike, spike.first_cover, spike.second_cover]
	for player in players:
		if player != null and is_instance_valid(player) and not _hidden.has(player):
			_hidden[player] = player.visible
			player.visible = false
