extends "res://testing/suites/rr3_exit_route_activities.gd"

static func all_routes() -> Array:
	var states = OPENING_STATES + SHELL_STATES + LOCKED_STATES + ACTIVITY_STATES + PRESS_STATES + SCOOP_STATES + CLUE_STATES + PEEK_STATES + ED_STATES + OVERLAY_STATES + QUESTION_STATES + HELP_BASES.map(func(base): return HELP_PREFIX + base)
	return states + states.map(func(state): return FORCED_PREFIX + state) + ESCAPE_ROUTES + COMMAND_ROUTES

static func route_for_cycle(cycle_index: int) -> String:
	var routes = all_routes()
	return routes[cycle_index % routes.size()]

func leave(portal_host: Node, route: String) -> bool:
	module = portal_host.module
	_begin(portal_host)
	if module.back_exits_game():
		return false
	_prepare_player()
	var left = false
	if route.begins_with(FORCED_PREFIX):
		left = _enter(route.trim_prefix(FORCED_PREFIX)) and _force()
	elif ESCAPE_ROUTES.has(route):
		left = _leave_by_escape(route.trim_prefix("escape_"))
	elif COMMAND_ROUTES.has(route):
		left = _leave_by_command(route)
	else:
		left = _enter(route) and _leave_by_back(route)
	return left and _saved_level() == MARKER_LEVEL

func _force() -> bool:
	if exited:
		return false
	module.exit_requested.emit()
	return exited

func _enter_opening(segment: Rr3Assets.OpeningSegment) -> bool:
	return _show(module.show_opening.bind(segment, false)) and _screen() is Rr3OpeningScreen and _screen().segment == segment

func _enter_sign_in() -> bool:
	return _show(module.show_sign_in) and _screen() is Rr3SignInScreen

func _enter_main_menu() -> bool:
	return _show(module.show_main_menu) and _screen() is Rr3MainMenuScreen

func _enter(state: String) -> bool:
	if ACTIVITY_STATES.has(state):
		return _enter_activity(state.trim_prefix("activity_"))
	if SCOOP_STATES.has(state):
		return _enter_scoop(state)
	if CLUE_STATES.has(state):
		return _enter_clue(state)
	if PEEK_STATES.has(state):
		return _enter_peek(state)
	if ED_STATES.has(state):
		return _enter_ed_words(state)
	if PRESS_STATES.has(state):
		return _enter_press(state)
	if state.begins_with(HELP_PREFIX):
		if not _enter(state.trim_prefix(HELP_PREFIX)):
			return false
		module.open_help_topics((_screen() as Rr3Screen).options_screen_name())
		return module.flow.top_screen() is Rr3HelpTopicsScreen
	var music = module.host.use_music_player()
	match state:
		"logo":
			return _enter_opening(Rr3Assets.OpeningSegment.LOGO) and not music.is_idle()
		"logo_done":
			return _enter_opening(Rr3Assets.OpeningSegment.LOGO) and _hold_until(func(): return _screen().animation_done, LOGO_TICK_LIMIT)
		"second":
			return _enter_opening(Rr3Assets.OpeningSegment.SECOND) and _hold_until(sound.is_playing)
		"titles":
			return _enter_opening(Rr3Assets.OpeningSegment.TITLES) and _hold_until(sound.is_playing)
		"continue":
			return _enter_opening(Rr3Assets.OpeningSegment.CONTINUE)
		"opening_quit_question":
			if not _enter("titles"):
				return false
			Portal.handle_back()
			return _overlaid()
		"sign_in":
			return _enter_sign_in() and sound.is_playing() and not music.is_idle()
		"main_menu":
			return _enter_main_menu() and sound.is_playing() and not music.is_idle()
		"press_animation":
			for activity in Rr3Session.ACTIVITIES:
				module.session.set_finished(PROFILE_NAME, activity, true)
			if not _enter_main_menu():
				return false
			return _hold_until(func(): return _screen().press_animation != null and _screen().press_animation.is_active())
		"dissolving":
			if not _enter_sign_in():
				return false
			module.show_main_menu()
			_hold(2)
			return _screen() is Rr3SignInScreen and module.dissolve.is_running()
		"sign_in_typing":
			if not _enter_sign_in():
				return false
			_press_spot(Rr3SignInScreen.BUTTON_SPOTS[Rr3SignInView.SignInButton.NEW])
			_type_text(TYPED_TEXT)
			return _screen().roster.has_pending() and module.host.text_entry_active
		"sign_in_sound_lock":
			if not _enter_sign_in():
				return false
			_press_spot(Rr3SignInScreen.SOUND_SPOT)
			_hold(1)
			return true
		"sign_in_leaving":
			if not _enter_sign_in():
				return false
			_key(KEY_ENTER)
			return _screen().leaving
		"main_menu_picking":
			if not _enter_main_menu():
				return false
			_key(Rr3MainMenuRules.PICK_KEYS[0])
			return _screen().picked == 0 and not _screen().leaving
		"main_menu_leaving":
			return _enter("main_menu_picking") and _hold_until(func(): return _screen().leaving)
		"sign_in_quit_question":
			return _enter_sign_in() and _asked_by_back()
		"main_menu_quit_question":
			return _enter_main_menu() and _asked_by_back()
		"sign_in_message":
			if not _enter_sign_in():
				return false
			module.open_message(Rr3Assets.UI_SIGN_IN_FULL)
		"sign_in_remove_question":
			if not _enter_sign_in():
				return false
			_key(KEY_R, true)
		"press_not_ready":
			if not _enter_main_menu():
				return false
			module.open_press_not_ready()
			return _hold_until(sound.is_playing) and _overlaid()
		"options_sign_in":
			return _enter_sign_in() and _open_options()
		"options_main_menu":
			return _enter_main_menu() and _open_options()
		"options_activity":
			return _enter_activity(MARKER_ACTIVITY) and _open_options()
		"options_press":
			return _enter_activity(PRESS) and _open_options()
		"help_topics":
			if not _enter_main_menu():
				return false
			module.open_help_topics(Rr3OptionsRules.MAIN_MENU)
		"help_page":
			if not _enter_main_menu():
				return false
			module.open_help(Rr3OptionsRules.topics_for(Rr3OptionsRules.MAIN_MENU)[0])
		"level_grid":
			if not _enter_main_menu():
				return false
			module.open_level_grid()
		"level_picker":
			if not _enter_activity(MARKER_ACTIVITY):
				return false
			module.open_level_picker(MARKER_ACTIVITY)
		"level_instruction":
			if not _enter_activity(MARKER_ACTIVITY):
				return false
			module.session.set_level_instruction_mask(PROFILE_NAME, 0)
			if not module.show_level_instruction(MARKER_ACTIVITY):
				return false
			_hold(MID_SEQUENCE_TICKS)
		"second_instruction":
			if not _enter_activity(MARKER_ACTIVITY):
				return false
			module.session.set_second_instruction_mask(PROFILE_NAME, 0)
			if not module.show_second_instruction(Rr3DialogRules.SecondInstruction.values()[0]):
				return false
			_hold(MID_SEQUENCE_TICKS)
		_:
			return false
	return _overlaid()

func _leave_by_back(state: String) -> bool:
	if OPENING_STATES.has(state):
		if state == "logo_done":
			Portal.handle_back()
			if not _settle() or _overlaid() or _screen().segment != Rr3Assets.OpeningSegment.SECOND:
				return false
		return _back_and_confirm()
	if state == "clue_options" or state == "peek_options" or state == "ed_options":
		return _close_overlay_and_leave()
	if PRESS_STATES.has(state):
		return _leave_press(state)
	if ACTIVITY_STATES.has(state) or SCOOP_STATES.has(state) or CLUE_STATES.has(state) or PEEK_STATES.has(state) or ED_STATES.has(state):
		return _back_to_menu() and _back_and_confirm()
	if LOCKED_STATES.has(state):
		Portal.handle_back()
		if _overlaid() or exited:
			return false
		return _leave_after_lock(state)
	if OVERLAY_STATES.has(state) or state.begins_with(HELP_PREFIX):
		return _close_overlay_and_leave()
	if QUESTION_STATES.has(state):
		Portal.handle_back()
		if not _settle() or _overlaid() or not _asked_by_back() or not _answer(Rr3QuestionDialog.NO):
			return false
		_hold(2)
		return not exited and not _overlaid() and _back_and_confirm()
	return _back_and_confirm()

func _leave_after_lock(state: String) -> bool:
	match state:
		"sign_in_sound_lock":
			_hold(Rr3Assets.SIGN_IN_SOUND_LOCK_MILLISECONDS / TlcSequence.MILLISECONDS_PER_TICK)
		"sign_in_leaving":
			if not _hold_until(func(): return _screen() is Rr3MainMenuScreen) or not _settle():
				return false
		_:
			if not _hold_until(_is_activity) or not _settle() or not _back_to_menu():
				return false
	return _back_and_confirm()

func _close_overlay_and_leave() -> bool:
	Portal.handle_back()
	_hold(2)
	if exited or _overlaid():
		return false
	if _screen() is Rr3PressScreen:
		return _leave_press("press_board")
	if _is_activity() and not _back_to_menu():
		return false
	return _back_and_confirm()

func _leave_by_escape(state: String) -> bool:
	if not _enter(state):
		return false
	_key(KEY_ESCAPE)
	if state == "second" or state == "sign_in" or state == "main_menu":
		if not _overlaid():
			return false
		_key(KEY_ENTER)
	elif _overlaid():
		return false
	_step_until(func(): return exited)
	return exited

func _leave_by_command(route: String) -> bool:
	for command in [Rr3OptionsRules.SAVE_EXIT, Rr3OptionsRules.NEW_PLAYER, Rr3OptionsRules.RETURN_TO_MENU]:
		if not route.begins_with(command):
			continue
		var target = route.trim_prefix(command + "_")
		if not _enter("options_" + target):
			return false
		_press_spot(command)
		if not _hold_until(func(): return module.flow.top_screen() is TlcFormDialog):
			return false
		if command == Rr3OptionsRules.SAVE_EXIT:
			return _confirm_exit()
		var destination = Rr3SignInScreen if command == Rr3OptionsRules.NEW_PLAYER else Rr3MainMenuScreen
		if not _answer(Rr3QuestionDialog.YES) or not _settle() or not is_instance_of(_screen(), destination):
			return false
		return _saved_level() == MARKER_LEVEL and _back_and_confirm()
	return false

func _enter_press(state: String) -> bool:
	if state == "press_movie":
		return _show(module.show_activity.bind(PRESS)) and _screen() is Rr3PressMovie
	if not _enter_activity(PRESS):
		return false
	if state == "press_question":
		_key(KEY_ESCAPE)
		return module.flow.top_screen() is TlcFormDialog
	if state == "press_printing":
		_key(KEY_ENTER)
		return _screen().is_previewing()
	if state == "press_exported":
		_screen().save_newspaper()
		return module.flow.top_screen() is TlcFormDialog
	return true

func _leave_press(state: String) -> bool:
	if state == "press_movie":
		_key(KEY_ESCAPE)
		return _settle() and _screen() is Rr3MainMenuScreen and _back_and_confirm()
	if state != "press_board":
		_key(KEY_ESCAPE)
		_hold(2)
		if exited or _overlaid() or not _screen() is Rr3PressScreen or _screen().is_previewing():
			return false
	_key(KEY_ESCAPE)
	if not _answer(Rr3QuestionDialog.YES) or not _settle() or not _screen() is Rr3MainMenuScreen:
		return false
	return _back_and_confirm()
