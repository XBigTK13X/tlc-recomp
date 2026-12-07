extends RefCounted

const Paging = preload("res://game/rr2/overlay/rr2_panel_paging.gd")

static func open(panel) -> void:
	var page = page_for(panel, 0)
	if Rr2PanelBook.levels_open_mode(panel.context) == Rr2PanelBook.OpenMode.PUSH:
		panel.open_page(page)
	else:
		panel.swap_page(page)

static func page_for(panel, page_index: int) -> TlcControlPanelPage:
	var activity: String = Rr2PanelBook.activities(panel.context)[page_index]
	var activity_index = Rr2Session.ACTIVITIES.find(activity)
	var session: Rr2Session = panel.module.session
	var profile_name = session.active_profile
	var state = {"level": session.level(profile_name, activity)}
	var page = TlcControlPanelPage.new()
	var rows: Array = []
	for ii in Rr2Assets.PANEL_LEVEL_ROWS[activity_index].size():
		rows.append(page.add_button(Rr2Assets.PANEL_LEVEL_ROWS[activity_index][ii], Rr2Assets.PANEL_LEVEL_ROW_POSITIONS[activity_index][ii], "", _row_track(ii == state.level)))
	for ii in rows.size():
		var row_level = ii
		rows[ii].action = func(_button):
			state.level = row_level
			for jj in rows.size():
				panel.set_button_track(rows[jj], _row_track(jj == row_level))
	Paging.add_book_buttons(panel, page, page_index, page_for)
	page.on_enter = func(): panel.create_page_actor_at(Rr2Assets.PANEL_LEVEL_CAPTIONS[activity_index], Rr2Assets.PANEL_CAPTION_LAYER, Rr2Assets.PANEL_LEVEL_CAPTION_POSITION)
	page.on_exit = func():
		if not panel.levels_cancelled and state.level != session.level(profile_name, activity):
			session.set_level(profile_name, activity, state.level)
			session.save()
	return page

static func _row_track(current: bool) -> int:
	return Rr2Assets.PanelLevelRowTrack.CURRENT if current else Rr2Assets.PanelLevelRowTrack.OTHER
