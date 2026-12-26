class_name RrsMirrorReward
extends RefCounted

static func deal(session: RrsSession) -> void:
	session.unfinished[RrsProgress.ENTRY_MIRROR] = true

static func complete(session: RrsSession) -> void:
	session.unfinished.erase(RrsProgress.ENTRY_MIRROR)

static func leave(session: RrsSession, round_state: RrsMirrorRound) -> void:
	if not session.has_active():
		return
	if round_state.answers_given > 0:
		session.mark_finished()
	if round_state.stores_result():
		var bonus = RrsMirrorRules.bonus(round_state.earned, round_state.possible())
		session.store_result(round_state.earned, round_state.possible(), round_state.earned, bonus)
	session.save()
