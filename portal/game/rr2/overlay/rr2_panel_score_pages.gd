extends RefCounted

const Paging = preload("res://game/rr2/overlay/rr2_panel_paging.gd")

static func open(panel) -> void:
	panel.open_page(page_for(panel, 0))

static func page_for(panel, page_index: int) -> TlcControlPanelPage:
	var activity: String = Rr2PanelBook.activities(panel.context)[page_index]
	var activity_index = Rr2Session.ACTIVITIES.find(activity)
	var labels: Array[TlcTextLabel] = []
	var page = TlcControlPanelPage.new()
	Paging.add_book_buttons(panel, page, page_index, page_for)
	page.on_enter = func():
		panel.create_page_actor_at(Rr2Assets.PANEL_SCORE_HEADERS[activity_index], Rr2Assets.PANEL_PAGE_LAYER, Rr2Assets.PANEL_SCORE_HEADER_POSITION)
		_add_numbers(panel, activity, labels)
	page.on_exit = func():
		for label in labels:
			panel.release_text_label(label)
		labels.clear()
	return page

static func _add_numbers(panel, activity: String, labels: Array[TlcTextLabel]) -> void:
	var session: Rr2Session = panel.module.session
	var profile_name = session.active_profile
	for ii in Rr2Assets.ACTIVITY_LEVEL_COUNT:
		var baseline = Rr2Assets.PANEL_SCORE_FIRST_BASELINE + Rr2Assets.PANEL_SCORE_ROW_STRIDE * ii
		var correct = session.correct_count(profile_name, activity, ii)
		labels.append(_label(panel, str(ii + 1), Vector2i(Rr2Assets.PANEL_SCORE_LEVEL_X, baseline)))
		if activity == Rr2Session.activity_name(Rr2Assets.Activity.MATCH):
			labels.append(_right_label(panel, str(correct), Vector2i(Rr2Assets.PANEL_SCORE_SINGLE_COUNT_RIGHT, baseline)))
			continue
		var tries = session.try_count(profile_name, activity, ii)
		labels.append(_right_label(panel, str(correct), Vector2i(Rr2Assets.PANEL_SCORE_CORRECT_RIGHT, baseline)))
		labels.append(_right_label(panel, str(tries), Vector2i(Rr2Assets.PANEL_SCORE_TRIES_RIGHT, baseline)))
		labels.append(_right_label(panel, Rr2PanelBook.score_row(correct, tries), Vector2i(Rr2Assets.PANEL_SCORE_PERCENTAGE_RIGHT, baseline)))

static func _label(panel, text: String, point: Vector2i) -> TlcTextLabel:
	return panel.create_text_label(Rr2Assets.PANEL_SCORE_FONT, text, Rr2Assets.PANEL_SCORE_INK, point)

static func _right_label(panel, text: String, point: Vector2i) -> TlcTextLabel:
	var label = _label(panel, text, point)
	label.place(point - Vector2i(label.measure(text), 0))
	return label
