class_name RrsSkillwayReward
extends RefCounted

static func finish(session: RrsSession, round_state: RrsSkillwayRound) -> void:
	session.store_result(round_state.earned, round_state.possible, round_state.earned, round_state.bonus())
	session.advance()

static func close(session: RrsSession, table: Dictionary) -> void:
	if session == null or not session.has_active():
		return
	var place = int(session.record().skillway)
	session.flip_skillway_set(int(table.places[place].room))
	session.save()
