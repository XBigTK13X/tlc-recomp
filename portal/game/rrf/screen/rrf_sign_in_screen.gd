class_name RrfSignInScreen
extends RrfScreen

const HUB_SCREEN = "hub"
const FINALE_SCREEN = "finale"
const QUIT_SCREEN = "yes_no"
const REMOVE_SCREEN = "remove_name"
const NOTICE_SCREEN = "sign_in_notice"
const REPEATING_KEYS = [KEY_UP, KEY_DOWN, KEY_BACKSPACE, KEY_DELETE]
const NO_ROW = -1

var roster: RrfSignInRoster = null
var rows: RrfSignInRows = null
var buttons = RrfSignInButtons.new()
var table: Dictionary = {}
var welcome_handle = TlcSoundPool.NO_HANDLE
var _welcome_queue: Array = []
var _pool: TlcSoundPool = null
var _busy = false
var _held_row = NO_ROW
var _held_ticks = 0

func enter() -> void:
	session().active_profile = ""
	table = words().table(RrfAssets.TABLE_SIGN_IN)
	show_scene(RrfAssets.SIGN_IN_PALETTE, RrfAssets.SIGN_IN_BACKGROUND)
	roster = RrfSignInRoster.for_names(session().profile_names())
	roster.visible_rows = int(table[RrfAssets.SIGN_IN_FIELD_VISIBLE_NAMES])
	roster.max_names = int(table[RrfAssets.SIGN_IN_FIELD_PLAYER_LIMIT])
	roster.max_name_length = int(table[RrfAssets.SIGN_IN_FIELD_NAME_LIMIT])
	rows = RrfSignInRows.create(stage.pack.font(RrfAssets.SIGN_IN_NAME_FONT), roster.visible_rows)
	add_widget(rows)
	buttons.build(self)
	rows.show_roster(roster)
	_pool = module.host.use_sound_pool()
	_pool.set_voice_count(RrfAssets.SIGN_IN_VOICE_COUNT)
	_pool.priority_interrupts = true
	_welcome_queue = table[RrfAssets.SIGN_IN_FIELD_WELCOME_SOUNDS].duplicate()
	_play_welcome()
	refresh_cursor()

func exit() -> void:
	_stop_sounds()

func handle_back() -> void:
	_stop_welcome()
	if not _busy:
		_ask_to_quit()

func on_tick() -> void:
	super()
	buttons.on_tick()
	if welcome_handle != TlcSoundPool.NO_HANDLE and not _pool.is_active(welcome_handle):
		_play_welcome()
	_step_hold()

func cursor_at(point: Vector2i) -> int:
	if _row_at(point) != NO_ROW or hotspots.spot_at(Vector2(point)) != "":
		return RrfAssets.CursorNumber.POINTING
	return RrfAssets.CursorNumber.ARROW

func on_pointer(event: InputEventMouse) -> bool:
	super(event)
	var button = event as InputEventMouseButton
	if button == null:
		if _held_row != NO_ROW and _row_at(pointer_position) != _held_row:
			_held_row = NO_ROW
		return false
	if button.pressed:
		_stop_welcome()
	if button.button_index != MOUSE_BUTTON_LEFT:
		return false
	var row = _row_at(pointer_position)
	if not button.pressed:
		var released = _held_row
		_held_row = NO_ROW
		if released != NO_ROW and released == row:
			_click_row(row)
		return false
	_held_row = NO_ROW
	if row == NO_ROW or _busy:
		return false
	if button.device == InputEvent.DEVICE_ID_EMULATION:
		_held_row = row
		_held_ticks = 0
	else:
		_click_row(row)
	return true

func on_hotspot(spot_name: String) -> void:
	if _busy:
		return
	if spot_name.begins_with(RrfSignInButtons.LETTER_PREFIX):
		_type_letter(int(spot_name.trim_prefix(RrfSignInButtons.LETTER_PREFIX)))
		return
	buttons.press(spot_name, spot_name == RrfSignInButtons.QUIT)
	match spot_name:
		RrfSignInButtons.PREVIOUS:
			_refresh_if(roster.scroll_up())
		RrfSignInButtons.NEXT:
			_refresh_if(roster.scroll_down())
		RrfSignInButtons.ERASE:
			_refresh_if(roster.delete_letter())
		RrfSignInButtons.NEW:
			_new_player()
		RrfSignInButtons.ENTER:
			_enter_player()
		RrfSignInButtons.QUIT:
			_ask_to_quit()

func on_key_event(event: InputEventKey) -> bool:
	_stop_welcome()
	var keycode = event.keycode
	if _busy or (event.echo and not REPEATING_KEYS.has(keycode)):
		return true
	if event.ctrl_pressed:
		if keycode == KEY_R:
			_ask_to_remove()
		return true
	match keycode:
		KEY_UP:
			on_hotspot(RrfSignInButtons.PREVIOUS)
		KEY_DOWN:
			on_hotspot(RrfSignInButtons.NEXT)
		KEY_BACKSPACE, KEY_DELETE:
			on_hotspot(RrfSignInButtons.ERASE)
		KEY_ENTER, KEY_KP_ENTER:
			on_hotspot(RrfSignInButtons.ENTER)
		KEY_ESCAPE:
			on_hotspot(RrfSignInButtons.QUIT)
		KEY_SPACE:
			_type_letter(RrfSignInButtons.SPACE_INDEX)
		_:
			var character = String.chr(event.unicode) if event.unicode > 0 else OS.get_keycode_string(keycode)
			if TlcSignInRoster.is_letter(character):
				_type_letter(character.to_upper().unicode_at(0) - "A".unicode_at(0))
	return true

func box_answered(screen_name: String, accepted: bool) -> void:
	_resume()
	if screen_name != REMOVE_SCREEN or not accepted:
		return
	var removed = roster.delete_selected()
	if session().delete_profile(removed):
		session().save()
	rows.show_roster(roster)

func resumed_from_overlay() -> void:
	_resume()

func _resume() -> void:
	_busy = false
	buttons.release()
	refresh_cursor()

func _click_row(row: int) -> void:
	if _busy or roster.has_pending() or roster.top + row >= roster.count():
		return
	if row == roster.highlighted_row():
		_sign_in(roster.selected_name())
	else:
		_refresh_if(roster.select_row(row))

func _step_hold() -> void:
	if _held_row == NO_ROW:
		return
	_held_ticks += 1
	if _held_ticks < RrfAssets.SIGN_IN_HOLD_MILLISECONDS / TICK_MILLISECONDS:
		return
	var row = _held_row
	_held_row = NO_ROW
	if roster.select_row(row):
		rows.show_roster(roster)
		_ask_to_remove()

func _type_letter(index: int) -> void:
	if _busy:
		return
	buttons.press(RrfSignInButtons.letter_name(index))
	match roster.type_character(RrfSignInButtons.letter_character(index)):
		TlcSignInRoster.TypeResult.ACCEPTED:
			_pool.play(str(table[RrfAssets.SIGN_IN_FIELD_LETTER_SOUNDS][index]), TlcSoundChannel.Category.SPEECH, 0.0, false, RrfAssets.SIGN_IN_SOUND_PRIORITY)
			rows.show_roster(roster)
		TlcSignInRoster.TypeResult.ROSTER_FULL:
			_open_box(NOTICE_SCREEN)

func _new_player() -> void:
	if roster.begin_new():
		rows.show_roster(roster)
	elif not roster.has_pending():
		_open_box(NOTICE_SCREEN)

func _enter_player() -> void:
	var player_name = roster.entry_name()
	if player_name == "":
		return
	if roster.is_new_entry() and not session().create_profile(player_name):
		return
	_sign_in(player_name)

func _sign_in(player_name: String) -> void:
	if not session().sign_in(player_name):
		return
	_busy = true
	_stop_sounds()
	module.replace_screen(FINALE_SCREEN if session().is_finished() else HUB_SCREEN)

func _ask_to_remove() -> void:
	if not roster.has_pending() and not roster.is_empty():
		_open_box(REMOVE_SCREEN)

func _ask_to_quit() -> void:
	buttons.press(RrfSignInButtons.QUIT, true)
	_open_box(QUIT_SCREEN)

func _open_box(screen_name: String) -> void:
	_busy = true
	_held_row = NO_ROW
	_stop_sounds()
	module.show_screen(screen_name)

func _refresh_if(changed: bool) -> void:
	if changed:
		rows.show_roster(roster)

func _row_at(point: Vector2i) -> int:
	for row in roster.visible_rows:
		if RrfSignInRows.row_rect(row).has_point(point):
			return row
	return NO_ROW

func _play_welcome() -> void:
	welcome_handle = TlcSoundPool.NO_HANDLE
	if not _welcome_queue.is_empty():
		welcome_handle = _pool.play(str(_welcome_queue.pop_front()), TlcSoundChannel.Category.SPEECH, 0.0, false, RrfAssets.SIGN_IN_SOUND_PRIORITY)

func _stop_welcome() -> void:
	_welcome_queue.clear()
	if welcome_handle == TlcSoundPool.NO_HANDLE:
		return
	var handle = welcome_handle
	welcome_handle = TlcSoundPool.NO_HANDLE
	_pool.stop(handle)

func _stop_sounds() -> void:
	_stop_welcome()
	_pool.stop_all()
