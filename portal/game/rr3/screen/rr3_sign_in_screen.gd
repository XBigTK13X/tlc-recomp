class_name Rr3SignInScreen
extends Rr3Screen

const BUTTON_SPOTS = ["cancel", "new", "start"]
const EXIT_SPOT = "exit"
const SOUND_SPOT = "sound"
const SILENT_KEYS = [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK]
const REPEATING_KEYS = [KEY_UP, KEY_DOWN]
const FLASH_STEPS = 4

var roster: Rr3SignInRoster = null
var view: Rr3SignInView = null
var roster_view: TlcRosterView = null
var scroll_bar: TlcScrollBar = null
var leaving = false
var _prompting = false
var _lock_ticks = 0
var _leave_ticks = 0
var _flash_ticks = 0
var _flash_button = Rr3SignInView.SignInButton.NONE
var _held_row = -1
var _held_ticks = 0

func enter() -> void:
	show_scene(Rr3Assets.SIGN_IN_PALETTE, Rr3Assets.SIGN_IN_BACKGROUND)
	roster = Rr3SignInRoster.from_names(module.session.profile_names())
	view = Rr3SignInView.create(stage.pack)
	add_widget(view)
	view.show_sound(module.session.sound_enabled())
	roster_view = TlcRosterView.create(stage.pack.font(Rr3Assets.FONT), _roster_style())
	add_widget(roster_view)
	scroll_bar = TlcScrollBar.create(Rr3Assets.SIGN_IN_ROSTER_SCROLL_RECT, Rr3Assets.SIGN_IN_FRAME_INK, Rr3Assets.SIGN_IN_BUTTON_FILL_INK, Rr3Assets.SIGN_IN_DISABLED_INK, Rr3Assets.SIGN_IN_ROW_COUNT)
	add_widget(scroll_bar)
	scroll_bar.value_changed.connect(_on_scrolled)
	for button in BUTTON_SPOTS.size():
		hotspots.add_rect(BUTTON_SPOTS[button], Rr3SignInView.button_hit_rect(button))
	hotspots.add_rect(EXIT_SPOT, Rr3Assets.SIGN_IN_EXIT_RECT)
	hotspots.add_rect(SOUND_SPOT, Rr3Assets.SIGN_IN_SOUND_TOGGLE_RECT)
	add_options_button()
	if roster.is_empty():
		roster.begin_new()
		_open_keyboard()
	_refresh()
	module.host.use_music_player().play(Rr3Assets.MAIN_MENU_MUSIC, true)
	if module.session.voice_enabled():
		start_line(Rr3Assets.SIGN_IN_PROMPT_SOUND)
	_prompting = true

func exit() -> void:
	stop_sound()
	module.host.use_music_player().stop()
	module.host.set_text_entry(false)

func options_screen_name() -> String:
	return Rr3OptionsRules.SIGN_IN

func asks_on_back() -> bool:
	return not leaving

func ask_to_leave() -> void:
	_end_prompt()
	_press_exit()

func on_tick() -> void:
	if leaving:
		_leave_ticks -= 1
		if _leave_ticks == 0:
			module.show_main_menu()
	_lock_ticks = maxi(_lock_ticks - 1, 0)
	view.show_sound(module.session.sound_enabled())
	_step_flash()
	scroll_bar.tick()
	_step_long_press()

func on_key_event(event: InputEventKey) -> bool:
	var keycode = event.keycode
	if _is_busy() or SILENT_KEYS.has(keycode) or (event.echo and not REPEATING_KEYS.has(keycode)):
		return true
	_end_prompt()
	_play_key_effect()
	_held_row = -1
	if event.ctrl_pressed:
		if keycode == KEY_R:
			_ask_to_remove()
	elif keycode == KEY_ESCAPE:
		_press_exit()
	elif keycode == KEY_ENTER or keycode == KEY_KP_ENTER:
		_press(Rr3SignInView.SignInButton.START)
	elif keycode == KEY_BACKSPACE or keycode == KEY_DELETE:
		roster.delete_letter()
		_refresh()
	elif REPEATING_KEYS.has(keycode):
		roster.move_highlight(-1 if keycode == KEY_UP else 1)
		_refresh()
	elif event.unicode >= Rr3Session.FIRST_PRINTABLE_CODE:
		_type(String.chr(event.unicode))
	return true

func options_button_rect() -> Rect2i:
	return Rr3Assets.SIGN_IN_OPTIONS_BUTTON_RECT

func can_toggle_options() -> bool:
	return super() and not _is_busy()

func on_hotspot(spot_name: String) -> void:
	if _is_busy():
		return
	_end_prompt()
	if spot_name == SOUND_SPOT:
		_toggle_sound()
		return
	if spot_name == OPTIONS_SPOT:
		module.open_options()
		return
	_play_key_effect()
	if spot_name == EXIT_SPOT:
		_press_exit()
	else:
		_press(BUTTON_SPOTS.find(spot_name))

func zone_at(point: Vector2i) -> String:
	if scroll_bar.covers(point):
		return "scroll_bar"
	var row = _row_at(point)
	return "row_%d" % row if row >= 0 and roster.top + row < roster.names.size() else super(point)

func on_pointer(event: InputEventMouse) -> bool:
	if _is_busy():
		return true
	var point = Vector2i(event.position.floor())
	if scroll_bar.handle_input(event):
		if event is InputEventMouseButton and event.pressed:
			_end_prompt()
			_play_key_effect()
		return true
	if event is InputEventMouseMotion:
		if _held_row >= 0 and _row_at(point) != _held_row:
			_held_row = -1
		return false
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return false
	if not event.pressed:
		_held_row = -1
		return false
	if not Rr3Assets.SIGN_IN_ROW_HIT_RECT.has_point(point):
		return false
	_end_prompt()
	_play_key_effect()
	_press_row(_row_at(point))
	return true

func _is_busy() -> bool:
	return leaving or _lock_ticks > 0

func _row_at(point: Vector2i) -> int:
	if not Rr3Assets.SIGN_IN_ROW_HIT_RECT.has_point(point):
		return -1
	return (point.y - Rr3Assets.SIGN_IN_ROW_HIT_RECT.position.y) / Rr3Assets.SIGN_IN_ROW_STRIDE

func _press_row(row: int) -> void:
	_open_keyboard()
	if not roster.select_row(row):
		return
	_held_row = row
	_held_ticks = 0
	_refresh()

func _type(character: String) -> void:
	var result = roster.type_character(character)
	if result == TlcSignInRoster.TypeResult.ROSTER_FULL:
		_show_message(Rr3Assets.UI_SIGN_IN_FULL)
	elif result == TlcSignInRoster.TypeResult.ACCEPTED:
		_refresh()

func _press(button: Rr3SignInView.SignInButton) -> void:
	var enabled = [roster.can_cancel(), roster.can_new(), roster.can_start()]
	if not enabled[button]:
		return
	_flash_button = button
	_flash_ticks = FLASH_STEPS
	view.show_pressed(button)
	match button:
		Rr3SignInView.SignInButton.CANCEL:
			roster.cancel_pending()
		Rr3SignInView.SignInButton.NEW:
			if roster.begin_new():
				_open_keyboard()
			else:
				_show_message(Rr3Assets.UI_SIGN_IN_FULL)
		Rr3SignInView.SignInButton.START:
			_confirm()
	_refresh()

func _confirm() -> void:
	var player = roster.selected_name()
	if roster.has_pending():
		player = player.rstrip(" ")
		if module.session.has_name_ignoring_case(player):
			_show_message(Rr3Assets.UI_SIGN_IN_DUPLICATE)
			return
		if not module.session.create_profile(player):
			return
	if not module.sign_in(player):
		return
	leaving = true
	_leave_ticks = ceili(float(Rr3Assets.SIGN_IN_LEAVE_MILLISECONDS) / TlcSequence.MILLISECONDS_PER_TICK)
	module.host.set_text_entry(false)

func _ask_to_remove() -> void:
	if roster.has_pending() or roster.is_empty():
		return
	module.host.set_text_entry(false)
	module.open_question(Rr3Assets.UI_SIGN_IN_REMOVE, _remove_selected)

func _remove_selected() -> void:
	if module.session.delete_profile(roster.delete_selected()):
		module.session.save()
	_refresh()

func _show_message(string_name: String) -> void:
	module.host.set_text_entry(false)
	module.open_message(string_name)

func _press_exit() -> void:
	if _is_busy():
		return
	_held_row = -1
	module.host.set_text_entry(false)
	view.show_exit_pressed(true)
	module.ask_to_exit(func(): view.show_exit_pressed(false))

func _toggle_sound() -> void:
	stop_sound()
	module.session.set_sound_enabled(not module.session.sound_enabled())
	module.session.save()
	module.apply_sound_settings()
	view.show_sound(module.session.sound_enabled())
	_lock_ticks = ceili(float(Rr3Assets.SIGN_IN_SOUND_LOCK_MILLISECONDS) / TlcSequence.MILLISECONDS_PER_TICK)

func _end_prompt() -> void:
	if _prompting:
		_prompting = false
		stop_sound()

func _play_key_effect() -> void:
	var key = module.bank_sound(Rr3Assets.SIGN_IN_BANK, Rr3Assets.SIGN_IN_KEY_BANK_INDEX)
	if key != "":
		sound_channel().play(key, LINE_PRIORITY, TlcSoundChannel.Category.EFFECT)

func _open_keyboard() -> void:
	module.host.set_text_entry(true)
	module.host.request_text_entry()

func _step_flash() -> void:
	if _flash_ticks == 0:
		return
	_flash_ticks -= 1
	var lit = _flash_ticks > 0 and _flash_ticks % 2 == 0
	view.show_pressed(_flash_button if lit else Rr3SignInView.SignInButton.NONE)

func _step_long_press() -> void:
	if _held_row < 0:
		return
	_held_ticks += 1
	if _held_ticks < ceili(float(Rr3Assets.SIGN_IN_LONG_PRESS_MILLISECONDS) / TlcSequence.MILLISECONDS_PER_TICK):
		return
	_held_row = -1
	_ask_to_remove()

func _on_scrolled(row: int) -> void:
	roster.top = row
	_refresh()

func _refresh() -> void:
	roster_view.show_roster(roster)
	scroll_bar.set_range(roster.count() - Rr3Assets.SIGN_IN_ROW_COUNT)
	scroll_bar.set_value(roster.top)
	view.show_buttons(roster.can_cancel(), roster.can_new(), roster.can_start())

func _roster_style() -> TlcRosterView.Style:
	var style = TlcRosterView.Style.new()
	style.bar = Rr3Assets.SIGN_IN_ROW_BAR_RECT
	style.bar_ink = Rr3Assets.SIGN_IN_ROW_BAR_INK
	style.text_origin = Rr3Assets.SIGN_IN_ROW_TEXT_ORIGIN + Vector2i(0, stage.pack.font(Rr3Assets.FONT).ascent())
	style.row_stride = Rr3Assets.SIGN_IN_ROW_STRIDE
	style.row_ink = Rr3Assets.SIGN_IN_ROW_INK
	style.typed_ink = Rr3Assets.SIGN_IN_TYPED_INK
	style.completion_ink = Rr3Assets.SIGN_IN_COMPLETION_INK
	return style
