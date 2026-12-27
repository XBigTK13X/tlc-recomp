extends RefCounted

const TITLE_LAYER = 160
const BOOK = ["match", "sort", "label", "train"]
const ROWS = {
	"match": Rr1Assets.PANEL_MATCH_LEVEL_ROWS,
	"sort": Rr1Assets.PANEL_SORT_LEVEL_ROWS,
	"label": Rr1Assets.PANEL_LABEL_LEVEL_ROWS,
	"train": Rr1Assets.PANEL_TRAIN_LEVEL_ROWS,
}
const NAMES = {
	"match": Rr1Assets.PANEL_MATCH_LEVEL_NAMES,
	"sort": Rr1Assets.PANEL_SORT_LEVEL_NAMES,
	"label": Rr1Assets.PANEL_LABEL_LEVEL_NAMES,
	"train": Rr1Assets.PANEL_TRAIN_LEVEL_NAMES,
}

static func first_page_activity(context: String) -> String:
	return context if BOOK.has(context) else BOOK[0]

static func page_for(panel, activity: String) -> TlcControlPanelPage:
	var session: Rr1Session = panel.module.session
	var profile_name = session.active_profile
	var state = {"level": session.level(profile_name, activity)}
	var page = TlcControlPanelPage.new()
	var rows: Array = []
	for ii in ROWS[activity].size():
		rows.append(page.add_button(ROWS[activity][ii], Rr1Assets.PANEL_FRAME_POSITION, NAMES[activity][ii], _row_track(ii + 1 == state.level)))
	for ii in rows.size():
		var level = ii + 1
		rows[ii].action = func(_button):
			state.level = level
			for jj in rows.size():
				panel.set_button_track(rows[jj], _row_track(jj + 1 == level))
	var book_index = BOOK.find(activity)
	var done = page.add_button(Rr1Assets.PANEL_DONE_BUTTON, Rr1Assets.PANEL_FRAME_POSITION)
	done.action = func(_button): panel.close_page()
	if not BOOK.has(panel.context):
		_add_book_buttons(panel, page, book_index)
	page.on_enter = func(): panel.create_page_actor(Rr1Assets.PANEL_LEVEL_PAGE_TITLES[activity], TITLE_LAYER)
	page.on_exit = func():
		if session.has_profile(profile_name) and state.level != session.level(profile_name, activity):
			session.set_level(profile_name, activity, state.level)
			session.save()
	return page

static func _add_book_buttons(panel, page: TlcControlPanelPage, book_index: int) -> void:
	var next = page.add_button(Rr1Assets.PANEL_NEXT_PAGE_BUTTON, Rr1Assets.PANEL_FRAME_POSITION, "", _page_button_track(book_index < BOOK.size() - 1))
	var back = page.add_button(Rr1Assets.PANEL_BACK_A_PAGE_BUTTON, Rr1Assets.PANEL_FRAME_POSITION, "", _page_button_track(book_index > 0))
	if book_index < BOOK.size() - 1:
		next.action = func(_button): panel.swap_page(page_for(panel, BOOK[book_index + 1]))
	if book_index > 0:
		back.action = func(_button): panel.swap_page(page_for(panel, BOOK[book_index - 1]))

static func _row_track(current: bool) -> int:
	return Rr1Assets.PanelLevelRowTrack.CURRENT if current else Rr1Assets.PanelLevelRowTrack.OTHER

static func _page_button_track(enabled: bool) -> int:
	return Rr1Assets.PanelPageButtonTrack.ENABLED if enabled else Rr1Assets.PanelPageButtonTrack.DISABLED
