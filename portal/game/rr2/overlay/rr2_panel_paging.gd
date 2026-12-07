extends RefCounted

static func add_done(panel, page: TlcControlPanelPage) -> void:
	var done = page.add_button(Rr2Assets.PANEL_DONE_BUTTON, Rr2Assets.PANEL_DONE_POSITION)
	done.action = func(_button): panel.close_page()

static func add_back(page: TlcControlPanelPage, enabled: bool) -> TlcControlPanelPage.PanelButton:
	return page.add_button(Rr2Assets.PANEL_BACK_PAGE_BUTTON, Rr2Assets.PANEL_BACK_PAGE_POSITION, "", track(enabled))

static func add_next(page: TlcControlPanelPage, enabled: bool) -> TlcControlPanelPage.PanelButton:
	return page.add_button(Rr2Assets.PANEL_NEXT_PAGE_BUTTON, Rr2Assets.PANEL_NEXT_PAGE_POSITION, "", track(enabled))

static func add_book_buttons(panel, page: TlcControlPanelPage, page_index: int, page_for: Callable) -> void:
	var count = Rr2PanelBook.page_count(panel.context)
	if count > 1:
		var back = add_back(page, Rr2PanelBook.can_go_back(page_index))
		if Rr2PanelBook.can_go_back(page_index):
			back.action = func(_button): panel.swap_page(page_for.call(panel, page_index - 1))
		var next = add_next(page, Rr2PanelBook.can_go_next(page_index, count))
		if Rr2PanelBook.can_go_next(page_index, count):
			next.action = func(_button): panel.swap_page(page_for.call(panel, page_index + 1))
	add_done(panel, page)

static func track(enabled: bool) -> int:
	return Rr2Assets.PanelPageButtonTrack.ENABLED if enabled else Rr2Assets.PanelPageButtonTrack.DISABLED
