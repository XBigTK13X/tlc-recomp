extends RefCounted

const Paging = preload("res://game/rr2/overlay/rr2_panel_paging.gd")

static func topics_page(panel) -> TlcControlPanelPage:
	var page = TlcControlPanelPage.new()
	page.on_enter = func(): panel.create_page_actor_at(Rr2Assets.PANEL_EDUCATION_INTRO_PAGE, Rr2Assets.PANEL_PAGE_LAYER, Rr2Assets.PANEL_EDUCATION_PAGE_POSITION)
	for ii in Rr2Assets.PANEL_EDUCATION_TOPIC_BUTTONS.size():
		var topic = ii
		var button = page.add_button(Rr2Assets.PANEL_EDUCATION_TOPIC_BUTTONS[ii], Rr2Assets.PANEL_EDUCATION_TOPIC_POSITIONS[ii])
		button.action = func(_button): panel.open_page(topic_page(panel, topic))
	Paging.add_done(panel, page)
	return page

static func topic_page(panel, topic: int) -> TlcControlPanelPage:
	var sheets: Array = Rr2Assets.PANEL_EDUCATION_TOPIC_PAGES[topic]
	var state = {"index": 0, "actor": null}
	var page = TlcControlPanelPage.new()
	var back = Paging.add_back(page, false)
	var next = Paging.add_next(page, sheets.size() > 1)
	Paging.add_done(panel, page)
	var show_sheet = func(): state.actor = panel.create_page_actor_at(sheets[state.index], Rr2Assets.PANEL_PAGE_LAYER, Rr2Assets.PANEL_EDUCATION_PAGE_POSITION)
	page.on_enter = show_sheet
	var flip = func(step: int):
		var target = clampi(state.index + step, 0, sheets.size() - 1)
		if target == state.index:
			return
		state.index = target
		panel.release_page_actor(state.actor)
		show_sheet.call()
		panel.set_button_track(back, Paging.track(Rr2PanelBook.can_go_back(target)))
		panel.set_button_track(next, Paging.track(Rr2PanelBook.can_go_next(target, sheets.size())))
	back.action = func(_button): flip.call(-1)
	next.action = func(_button): flip.call(1)
	return page
