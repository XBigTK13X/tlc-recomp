extends RefCounted

const EducationPages = preload("res://game/rr1/overlay/education_pages.gd")
const LevelsPanel = preload("res://game/rr1/overlay/levels_panel.gd")

const HUB_CONTEXT = "hub"
const SORT_CONTEXT = "sort"

static func main_page(panel) -> TlcControlPanelPage:
	var context: String = panel.context
	var session: Rr1Session = panel.module.session
	var page = TlcControlPanelPage.new()
	var help = _add_named_button(page, Rr1Assets.PANEL_HELP_BUTTON, toggle_track(session.speech_enabled))
	var education = _add_named_button(page, Rr1Assets.PANEL_EDUCATION_BUTTON)
	var levels = _add_named_button(page, Rr1Assets.PANEL_LEVELS_BUTTON)
	if context == Rr1Module.MATCH_ACTIVITY or context == Rr1Module.LABEL_ACTIVITY:
		_add_word_group_button(panel, page)
	if context == SORT_CONTEXT:
		var speed = page.add_button(Rr1Assets.PANEL_SORT_SPEED_BUTTON, Rr1Assets.PANEL_SETTING_BUTTON_POSITION, Rr1Assets.PANEL_SORT_SPEED_NAMES[session.sort_speed], session.sort_speed)
		speed.action = func(button): _advance_sort_speed(panel, button)
		_add_who_picks_button(panel, page)
	if context == HUB_CONTEXT:
		var sign_in = _add_named_button(page, Rr1Assets.PANEL_SIGN_IN_BUTTON)
		sign_in.action = func(_button): panel.close_panel_to_sign_in()
	else:
		var main_menu = _add_named_button(page, Rr1Assets.PANEL_MAIN_MENU_BUTTON)
		main_menu.action = func(_button): panel.close_panel_to_station_hub()
	var speech = page.add_button(Rr1Assets.PANEL_SPEECH_BUTTON, Rr1Assets.PANEL_BUTTON_POSITIONS[Rr1Assets.PANEL_SPEECH_BUTTON], "", toggle_track(session.speech_enabled))
	var sound = page.add_button(Rr1Assets.PANEL_SOUND_BUTTON, Rr1Assets.PANEL_BUTTON_POSITIONS[Rr1Assets.PANEL_SOUND_BUTTON], "", toggle_track(session.sound_enabled))
	var exit_button = page.add_button(Rr1Assets.PANEL_EXIT_BUTTON, Rr1Assets.PANEL_BUTTON_POSITIONS[Rr1Assets.PANEL_EXIT_BUTTON])
	help.action = func(_button): await _help(panel)
	education.action = func(_button): panel.open_page(EducationPages.topics_page(panel))
	levels.action = func(_button): panel.open_page(LevelsPanel.page_for(panel, LevelsPanel.first_page_activity(context)))
	speech.action = func(button): await _toggle_speech(panel, help, button)
	sound.action = func(button): await _toggle_sound(panel, button)
	exit_button.action = func(_button): panel.close_panel_for_quit()
	return page

static func toggle_track(enabled: bool) -> int:
	return Rr1Assets.PanelToggleTrack.ON if enabled else Rr1Assets.PanelToggleTrack.OFF

static func _add_named_button(page: TlcControlPanelPage, sheet_key: String, track: int = Rr1Assets.SheetTrack.FIRST) -> TlcControlPanelPage.PanelButton:
	return page.add_button(sheet_key, Rr1Assets.PANEL_BUTTON_POSITIONS[sheet_key], Rr1Assets.PANEL_BUTTON_NAMES.get(sheet_key, ""), track)

static func _help(panel) -> void:
	if panel.module.session.speech_enabled:
		panel.close_panel_for_help()
		return
	await panel.show_message(Rr1Assets.DIALOG_HELP_NEEDS_SPEECH)

static func _toggle_speech(panel, help_button, speech_button) -> void:
	var module: Rr1Module = panel.module
	var turning_on = not module.session.speech_enabled
	module.session.speech_enabled = turning_on
	module.session.save()
	panel.set_button_track(help_button, toggle_track(turning_on))
	panel.set_button_track(speech_button, toggle_track(turning_on))
	if turning_on:
		module.apply_sound_settings()
	await panel.say_line(Rr1Assets.PANEL_SPEECH_ON_LINE if turning_on else Rr1Assets.PANEL_SPEECH_OFF_LINE)
	module.apply_sound_settings()

static func _toggle_sound(panel, sound_button) -> void:
	var module: Rr1Module = panel.module
	var turning_on = not module.session.sound_enabled
	module.session.sound_enabled = turning_on
	module.session.save()
	panel.set_button_track(sound_button, toggle_track(turning_on))
	module.apply_sound_settings()
	await panel.say_line(Rr1Assets.PANEL_SOUND_ON_LINE if turning_on else Rr1Assets.PANEL_SOUND_OFF_LINE)

static func _advance_sort_speed(panel, speed_button) -> void:
	var session: Rr1Session = panel.module.session
	var speed = session.advance_sort_speed()
	session.save()
	panel.set_button_track(speed_button, speed)
	speed_button.name_sound = Rr1Assets.PANEL_SORT_SPEED_NAMES[speed]

static func _add_word_group_button(panel, page: TlcControlPanelPage) -> void:
	var screen: Rr1Screen = panel.module.flow.base_screen()
	if screen.chosen_group == Rr1Words.NO_GROUP:
		return
	var button = page.add_button(Rr1Assets.PANEL_WORD_GROUP_BUTTON, Rr1Assets.PANEL_SETTING_BUTTON_POSITION, Rr1Assets.PANEL_WORD_GROUP_NAMES[screen.chosen_group], screen.chosen_group)
	button.action = func(pressed_button): _advance_word_group(panel, screen, pressed_button)

static func _advance_word_group(panel, screen: Rr1Screen, group_button) -> void:
	var group_index = screen.advance_word_group()
	panel.set_button_track(group_button, group_index)
	group_button.name_sound = Rr1Assets.PANEL_WORD_GROUP_NAMES[group_index]

static func _add_who_picks_button(panel, page: TlcControlPanelPage) -> void:
	var session: Rr1Session = panel.module.session
	if session.level(session.active_profile, Rr1Module.SORT_ACTIVITY) == SortRules.LEVEL_COUNT:
		page.add_button(Rr1Assets.PANEL_SORT_WHO_PICKS_BUTTON, Rr1Assets.PANEL_SORT_WHO_PICKS_POSITION, "", Rr1Assets.PanelSortWhoPicksTrack.DISABLED)
		return
	var who_picks = session.sort_who_picks()
	var button = page.add_button(Rr1Assets.PANEL_SORT_WHO_PICKS_BUTTON, Rr1Assets.PANEL_SORT_WHO_PICKS_POSITION, Rr1Assets.PANEL_SORT_WHO_PICKS_NAMES[who_picks], who_picks)
	button.action = func(pressed_button): _toggle_who_picks(panel, pressed_button)

static func _toggle_who_picks(panel, who_picks_button) -> void:
	var session: Rr1Session = panel.module.session
	var who_picks = Rr1Session.SORT_CHILD_PICKS if session.sort_who_picks() == Rr1Session.SORT_RABBIT_PICKS else Rr1Session.SORT_RABBIT_PICKS
	session.set_sort_who_picks(who_picks)
	session.save()
	panel.set_button_track(who_picks_button, who_picks)
	who_picks_button.name_sound = Rr1Assets.PANEL_SORT_WHO_PICKS_NAMES[who_picks]
