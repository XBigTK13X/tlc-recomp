class_name RrsJournalReward
extends RefCounted

const KEPT_TEXT = "text"
const KEPT_CARET = "caret"

static func open_story(session: RrsSession, editor: RrsStoryEditor, beginning: String) -> bool:
	var kept: Dictionary = session.unfinished.get(RrsModule.JOURNAL_SCREEN, {})
	if str(kept.get(KEPT_TEXT, "")).is_empty():
		editor.prefill(beginning)
	else:
		editor.restore(str(kept[KEPT_TEXT]), int(kept[KEPT_CARET]))
	return not kept.is_empty()

static func leave(session: RrsSession, editor: RrsStoryEditor, entries: Array) -> void:
	if not session.has_active():
		return
	var points = RrsJournalRules.score(editor.text, entries)
	var record = session.record()
	session.store_result(0, 0, maxi(points, int(record.activity_points)), maxi(RrsJournalRules.bonus(points), int(record.bonus_points)))
	if RrsJournalRules.is_finished(points):
		session.mark_finished()
	session.unfinished[RrsModule.JOURNAL_SCREEN] = {KEPT_TEXT: editor.text, KEPT_CARET: editor.caret}
	session.save()
