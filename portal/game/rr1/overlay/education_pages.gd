extends RefCounted

const ControlPanelPage = preload("res://game/rr1/overlay/control_panel_page.gd")

const PAGE_LAYER = 20

static func topics_page(panel) -> ControlPanelPage:
	var page = ControlPanelPage.new()
	page.on_enter = func(): panel.create_page_actor(Rr1Assets.PANEL_EDUCATION_INTRO_PAGE, PAGE_LAYER)
	for ii in Rr1Assets.PANEL_EDUCATION_TABS.size():
		var topic = ii
		var tab = page.add_button(Rr1Assets.PANEL_EDUCATION_TABS[ii], Rr1Assets.PANEL_FRAME_POSITION)
		tab.action = func(_button): panel.open_page(topic_page(panel, topic))
	var done = page.add_button(Rr1Assets.PANEL_DONE_BUTTON, Rr1Assets.PANEL_FRAME_POSITION)
	done.action = func(_button): panel.close_page()
	return page

static func topic_page(panel, topic: int) -> ControlPanelPage:
	var sheets: Array = Rr1Assets.PANEL_EDUCATION_PAGES[topic]
	var state = {"index": 0, "actor": null}
	var page = ControlPanelPage.new()
	var back = page.add_button(Rr1Assets.PANEL_BACK_A_PAGE_BUTTON, Rr1Assets.PANEL_FRAME_POSITION, "", _page_button_track(false))
	var next = page.add_button(Rr1Assets.PANEL_NEXT_PAGE_BUTTON, Rr1Assets.PANEL_FRAME_POSITION, "", _page_button_track(sheets.size() > 1))
	var done = page.add_button(Rr1Assets.PANEL_DONE_BUTTON, Rr1Assets.PANEL_FRAME_POSITION)
	page.on_enter = func(): state.actor = panel.create_page_actor(sheets[state.index], PAGE_LAYER)
	var flip = func(step: int):
		var target = clampi(state.index + step, 0, sheets.size() - 1)
		if target == state.index:
			return
		state.index = target
		panel.release_page_actor(state.actor)
		state.actor = panel.create_page_actor(sheets[target], PAGE_LAYER)
		panel.set_button_track(back, _page_button_track(target > 0))
		panel.set_button_track(next, _page_button_track(target < sheets.size() - 1))
	back.action = func(_button): flip.call(-1)
	next.action = func(_button): flip.call(1)
	done.action = func(_button): panel.close_page()
	return page

static func _page_button_track(enabled: bool) -> int:
	return Rr1Assets.PanelPageButtonTrack.ENABLED if enabled else Rr1Assets.PanelPageButtonTrack.DISABLED
