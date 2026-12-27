class_name RrkSignInScreen
extends RrkScreen

const ROW_PREFIX = "row_"
const LEAVE_SPOT = RrkSignInView.EXIT_BUTTON
const REPLAY_SCREEN = "sign_in_replay"
const REMOVE_SCREEN = "sign_in_remove"
const QUIT_SCREEN = "quit_box"
const PRACTICE_SCREEN = "practice"
const CAMPSITE_SCREEN = "campsite"
const CAMPSITE_RETURN_MODE = 12
const FIRST_TOUR_STAGE = 9
const REPEATING_KEYS = [KEY_UP, KEY_DOWN, KEY_BACKSPACE]

var roster: TlcSignInRoster = null
var view: RrkSignInView = null
var new_mode = false
var last_letter_handle = -1
var prompt_index = 0
var _pool: TlcSoundPool = null

func enter() -> void:
	module.session.practice = false
	module.session.pop_allowed = true
	show_scene(RrkAssets.SIGN_IN_PALETTE, RrkAssets.SIGN_IN_BACKGROUND)
	roster = TlcSignInRoster.create(module.session.profile_names())
	roster.visible_rows = RrkAssets.SIGN_IN_ROW_COUNT
	roster.max_name_length = RrkSession.NAME_LIMIT
	roster.replaces_last_at_limit = true
	view = RrkSignInView.new()
	view.build(self)
	_add_hotspots()
	hotspots.bind_key(KEY_ESCAPE, LEAVE_SPOT)
	_refresh()
	_pool = module.host.use_sound_pool()
	_pool.finished.connect(_on_sound_finished)
	_play_prompt()

func exit() -> void:
	if _pool != null:
		if _pool.finished.is_connected(_on_sound_finished):
			_pool.finished.disconnect(_on_sound_finished)
		_pool.stop_all()
	view.release()
	module.host.set_text_entry(false)

func handle_back() -> void:
	leave()

func on_tick() -> void:
	view.release_press()

func on_hotspot(spot_name: String) -> void:
	view.press(spot_name)
	if spot_name.begins_with(ROW_PREFIX):
		_click_row(int(spot_name.trim_prefix(ROW_PREFIX)))
	elif spot_name.begins_with(RrkSignInView.LETTER_PREFIX):
		_type(char(ord("a") + int(spot_name.trim_prefix(RrkSignInView.LETTER_PREFIX))))
	else:
		_press_named(spot_name)

func on_key_event(event: InputEventKey) -> bool:
	var keycode = event.keycode
	if event.echo and not REPEATING_KEYS.has(keycode):
		return true
	if event.ctrl_pressed:
		if keycode == KEY_R:
			ask_to_remove()
		return true
	match keycode:
		KEY_ESCAPE:
			return false
		KEY_ENTER, KEY_KP_ENTER:
			start(false)
		KEY_BACKSPACE:
			delete_letter()
		KEY_UP:
			move_selection(-1)
		KEY_DOWN:
			move_selection(1)
		KEY_SPACE:
			_type(TlcSignInRoster.SPACE)
		_:
			var character = String.chr(event.unicode) if event.unicode > 0 else ""
			if TlcSignInRoster.is_letter(character):
				_type(character)
	return true

func leave() -> void:
	module.show_screen(QUIT_SCREEN)

func ask_to_remove() -> void:
	if new_mode or roster.has_pending() or roster.selected_name() == "":
		return
	module.show_screen(REMOVE_SCREEN)

func remove_selected() -> void:
	var removed = roster.selected_name()
	if removed == "" or roster.has_pending():
		return
	roster.delete_selected()
	module.session.delete_profile(removed)
	module.session.save()
	_refresh()

func new_player() -> void:
	if roster.has_pending():
		roster.delete_selected()
	roster.typed = ""
	roster.selected = 0
	roster.top = 0
	new_mode = true
	_refresh()

func delete_letter() -> void:
	if roster.delete_letter():
		_refresh()

func move_selection(step: int) -> void:
	if new_mode:
		return
	var moved = roster.scroll_up() if step < 0 else roster.scroll_down()
	if moved:
		_refresh()

func scroll_with_arrow(step: int) -> void:
	if arrows_enabled():
		move_selection(step)

func arrows_enabled() -> bool:
	return not new_mode and not roster.has_pending() and roster.count() > RrkAssets.SIGN_IN_ROW_COUNT

func chosen_name() -> String:
	if new_mode and roster.typed == "":
		return ""
	return roster.selected_name()

func start(practice: bool) -> void:
	var player_name = chosen_name()
	if player_name == "":
		return
	var session = module.session
	session.practice = practice
	if not session.has_profile(player_name):
		if not session.create_profile(player_name):
			return
		module.sign_in(player_name)
		if practice:
			module.replace_screen(PRACTICE_SCREEN, 0)
		else:
			module.show_intro(FIRST_TOUR_STAGE)
		return
	module.sign_in(player_name)
	if practice:
		module.replace_screen(PRACTICE_SCREEN, 0)
	elif session.is_complete():
		module.show_screen(REPLAY_SCREEN)
	else:
		module.replace_screen(CAMPSITE_SCREEN, CAMPSITE_RETURN_MODE)

func _press_named(spot_name: String) -> void:
	match spot_name:
		RrkSignInView.UP_ARROW:
			scroll_with_arrow(-1)
		RrkSignInView.DOWN_ARROW:
			scroll_with_arrow(1)
		RrkSignInView.PRACTICE_BUTTON:
			start(true)
		RrkSignInView.NEW_BUTTON:
			new_player()
		RrkSignInView.START_BUTTON:
			start(false)
		RrkSignInView.EXIT_BUTTON:
			leave()
		RrkSignInView.DELETE_BUTTON:
			delete_letter()
		RrkSignInView.SPACE_BUTTON:
			_type(TlcSignInRoster.SPACE)

func _click_row(row: int) -> void:
	if new_mode:
		return
	if roster.has_pending():
		roster.delete_selected()
	if roster.select_row(row):
		_refresh()

func _type(character: String) -> void:
	if character == TlcSignInRoster.SPACE:
		_play_letter_sound(RrkAssets.SIGN_IN_SPACE_SOUND)
	var result = roster.type_character(character)
	if result != TlcSignInRoster.TypeResult.ACCEPTED:
		return
	new_mode = false
	if character != TlcSignInRoster.SPACE:
		_play_letter_sound(RrkAssets.sign_in_letter_sound(character.to_upper().unicode_at(0) - ord("A")))
	_refresh()

func _play_letter_sound(key: String) -> void:
	if last_letter_handle >= 0:
		_pool.stop(last_letter_handle)
	last_letter_handle = _pool.play(key, TlcSoundChannel.Category.SPEECH)

func _play_prompt() -> void:
	if prompt_index < RrkAssets.SIGN_IN_PROMPT_SOUNDS.size():
		_pool.play(RrkAssets.SIGN_IN_PROMPT_SOUNDS[prompt_index], TlcSoundChannel.Category.SPEECH)

func _on_sound_finished(_handle: int, key: String) -> void:
	if prompt_index < RrkAssets.SIGN_IN_PROMPT_SOUNDS.size() and key == RrkAssets.SIGN_IN_PROMPT_SOUNDS[prompt_index]:
		prompt_index += 1
		_play_prompt()

func _refresh() -> void:
	if new_mode and roster.typed == "":
		var shifted = roster.names.slice(0, RrkAssets.SIGN_IN_ROW_COUNT - 1)
		view.show_rows([""] + shifted, 0, "")
	else:
		view.show_rows(roster.visible_names(), roster.highlighted_row(), roster.typed)
	view.show_arrows(arrows_enabled(), arrows_enabled())

func _add_hotspots() -> void:
	for row in RrkAssets.SIGN_IN_ROW_COUNT:
		hotspots.add_rect(ROW_PREFIX + str(row), RrkAssets.SIGN_IN_ROW_RECTS[row])
		spot_cursors[ROW_PREFIX + str(row)] = RrkAssets.CURSOR_ARROW
	var names: Array = [RrkSignInView.UP_ARROW, RrkSignInView.DOWN_ARROW, RrkSignInView.DELETE_BUTTON, RrkSignInView.SPACE_BUTTON]
	names.append_array(RrkSignInView.button_names())
	for ii in RrkAssets.SIGN_IN_LETTER_COUNT:
		names.append(RrkSignInView.letter_name(ii))
	for spot_name in names:
		hotspots.add_rect(spot_name, view.button_rect(spot_name))
