extends RefCounted

const EducationPages = preload("res://game/rr2/overlay/rr2_panel_education_pages.gd")
const LevelsPages = preload("res://game/rr2/overlay/rr2_panel_levels_pages.gd")
const ScorePages = preload("res://game/rr2/overlay/rr2_panel_score_pages.gd")

static func create(panel) -> TlcControlPanelPage:
	var page = TlcControlPanelPage.new()
	for sheet_key in Rr2PanelBook.main_page_buttons(panel.context):
		_add_button(panel, page, sheet_key)
	return page

static func toggle_track(enabled: bool) -> int:
	return Rr2Assets.PanelToggleTrack.ON if enabled else Rr2Assets.PanelToggleTrack.OFF

static func _add_button(panel, page: TlcControlPanelPage, sheet_key: String) -> void:
	var session: Rr2Session = panel.module.session
	var profile_name = session.active_profile
	match sheet_key:
		Rr2Assets.PANEL_HELP_BUTTON:
			var help = page.add_button(sheet_key, Rr2Assets.PANEL_HELP_POSITION, Rr2Assets.PANEL_HELP_SPEECH, toggle_track(session.speech_enabled(profile_name)))
			help.action = func(_button): await _help(panel)
		Rr2Assets.PANEL_EDUCATION_BUTTON:
			var education = page.add_button(sheet_key, Rr2Assets.PANEL_EDUCATION_POSITION, Rr2Assets.PANEL_EDUCATION_SPEECH)
			education.action = func(_button): panel.open_page(EducationPages.topics_page(panel))
		Rr2Assets.PANEL_LEVELS_BUTTON:
			var levels = page.add_button(sheet_key, Rr2Assets.PANEL_LEVELS_POSITION, Rr2Assets.PANEL_LEVELS_SPEECH)
			levels.action = func(_button): LevelsPages.open(panel)
		Rr2Assets.PANEL_SIGN_IN_BUTTON:
			var sign_in = page.add_button(sheet_key, Rr2Assets.PANEL_SIGN_IN_POSITION, Rr2Assets.PANEL_SIGN_IN_SPEECH)
			sign_in.action = func(_button): panel.close_panel_to_sign_in()
		Rr2Assets.PANEL_MAIN_MENU_BUTTON:
			var main_menu = page.add_button(sheet_key, Rr2Assets.PANEL_MAIN_MENU_POSITION, Rr2Assets.PANEL_MAIN_MENU_SPEECH)
			main_menu.action = func(_button): panel.close_panel_to_main_menu()
		Rr2Assets.PANEL_SCORE_BUTTON:
			var score_position = Rr2Assets.PANEL_SCORE_HUB_POSITION if Rr2PanelBook.is_hub(panel.context) else Rr2Assets.PANEL_SCORE_ACTIVITY_POSITION
			var score = page.add_button(sheet_key, score_position)
			score.action = func(_button): ScorePages.open(panel)
		Rr2Assets.PANEL_SPEECH_BUTTON:
			var speech = page.add_button(sheet_key, Rr2Assets.PANEL_SPEECH_POSITION, "", toggle_track(session.speech_enabled(profile_name)))
			speech.action = func(button): await _toggle_speech(panel, page.button_with_sheet(Rr2Assets.PANEL_HELP_BUTTON), button)
		Rr2Assets.PANEL_SOUND_BUTTON:
			var sound = page.add_button(sheet_key, Rr2Assets.PANEL_SOUND_POSITION, "", toggle_track(session.sound_enabled(profile_name)))
			sound.action = func(button): await _toggle_sound(panel, button)
		Rr2Assets.PANEL_EXIT_BUTTON:
			var exit_button = page.add_button(sheet_key, Rr2Assets.PANEL_EXIT_POSITION)
			exit_button.action = func(_button): panel.close_panel_for_quit()

static func _help(panel) -> void:
	var session: Rr2Session = panel.module.session
	if session.speech_enabled(session.active_profile):
		panel.close_panel_for_help()
		return
	await panel.show_message(Rr2Assets.DIALOG_HELP_NEEDS_SPEECH_MESSAGE)

static func _toggle_speech(panel, help_button, speech_button) -> void:
	var module: Rr2Module = panel.module
	var session: Rr2Session = module.session
	var turning_on = not session.speech_enabled(session.active_profile)
	session.set_speech_enabled(session.active_profile, turning_on)
	session.save()
	panel.set_button_track(help_button, toggle_track(turning_on))
	panel.set_button_track(speech_button, toggle_track(turning_on))
	if turning_on:
		module.apply_sound_settings()
	if not await panel.say_line(Rr2Assets.PANEL_SPEECH_ON_SPEECH if turning_on else Rr2Assets.PANEL_SPEECH_OFF_SPEECH):
		return
	module.apply_sound_settings()

static func _toggle_sound(panel, sound_button) -> void:
	var module: Rr2Module = panel.module
	var session: Rr2Session = module.session
	var turning_on = not session.sound_enabled(session.active_profile)
	session.set_sound_enabled(session.active_profile, turning_on)
	session.save()
	panel.set_button_track(sound_button, toggle_track(turning_on))
	module.apply_sound_settings()
	await panel.say_line(Rr2Assets.PANEL_SOUND_ON_SPEECH if turning_on else Rr2Assets.PANEL_SOUND_OFF_SPEECH)
