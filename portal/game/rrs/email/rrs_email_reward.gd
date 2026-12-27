class_name RrsEmailReward
extends RefCounted

static func open_letter(session: RrsSession, level_row: Dictionary) -> RrsEmailLetter:
	var kept = RrsEmailLetter.restore(level_row, session.unfinished.get(RrsModule.EMAIL_SCREEN))
	return kept if kept != null else RrsEmailLetter.create(level_row)

static func is_kept(session: RrsSession) -> bool:
	return session.unfinished.has(RrsModule.EMAIL_SCREEN)

static func leave(session: RrsSession, letter: RrsEmailLetter) -> void:
	if not session.has_active():
		return
	session.store_result(letter.earned(), letter.possible(), letter.earned(), RrsEmailRules.bonus(letter.mistakes))
	if letter.is_full():
		session.mark_finished()
	session.unfinished[RrsModule.EMAIL_SCREEN] = letter.to_store()
	session.save()
