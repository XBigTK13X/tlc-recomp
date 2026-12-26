class_name RrsScienceReward
extends RefCounted

static func deal(session: RrsSession, level_row: Dictionary) -> RrsScienceRound:
	if session.unfinished.has(RrsModule.SCIENCE_SCREEN):
		var restored = RrsScienceRound.restore(level_row, session.unfinished[RrsModule.SCIENCE_SCREEN])
		if restored != null:
			return restored
	return RrsScienceRound.create(level_row, session.random)

static func leave(session: RrsSession, round_state: RrsScienceRound) -> void:
	if not session.has_active():
		return
	if round_state.is_complete():
		session.unfinished.erase(RrsModule.SCIENCE_SCREEN)
		session.mark_finished()
	else:
		session.unfinished[RrsModule.SCIENCE_SCREEN] = round_state.to_store()
	session.store_result(round_state.earned, round_state.possible(), round_state.earned, round_state.bonus())
	session.save()
