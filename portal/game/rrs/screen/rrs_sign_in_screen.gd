class_name RrsSignInScreen
extends RrsScreen

const QUIT_SCREEN = "quit_question"
const REMOVE_SCREEN = "sign_in_remove"
const FULL_NOTICE_SCREEN = "sign_in_full"
const UP_SPOT = "up"
const DOWN_SPOT = "down"
const NEW_SPOT = "new"
const ENTER_SPOT = "enter"
const QUIT_SPOT = "quit"
const REPEATING_KEYS = [KEY_UP, KEY_DOWN, KEY_BACKSPACE]
const NO_ROW = -1

var table: Dictionary = {}
var roster: RrsSignInRoster = null
var rows: RrsSignInRows = null
var sheet_composition: RrsComposition = null
var controls: Dictionary = {}
var instruction_key = ""
var instruction_handle = TlcSoundPool.NO_HANDLE
var welcome_handle = TlcSoundPool.NO_HANDLE
var welcome_key = ""
var music_pending = true
var locked = false
var curtain: TlcInkRect = null
var _music: TlcMusicPlayer = null
var _held_row = NO_ROW
var _held_ticks = 0

func enter() -> void:
	table = words().table(RrsAssets.TABLE_SIGN_IN)
	sheet_composition = composition(RrsAssets.SIGN_IN_COMPOSITION)
	sheet_composition.build(self, RrsAssets.SIGN_IN_SEQUENCE_LAYER)
	_music = module.host.use_music_player()
	_start_sheets()
	_build_roster()
	_build_rows()
	_add_hotspots()
	var had_names = roster.saved_count() > 0
	roster.choose_last_player(session().active_profile)
	refresh()
	if not had_names:
		_open_keyboard()
	var field = RrsAssets.SIGN_IN_FIELD_RETURNING_LIST if had_names else RrsAssets.SIGN_IN_FIELD_EMPTY_LIST
	instruction_key = str(table[field][RrsAssets.SIGN_IN_FIELD_SOUND])
	instruction_handle = play_sound(instruction_key, TlcSoundChannel.Category.SPEECH)

func exit() -> void:
	music_pending = false
	_music.stop()
	stop_sound_key(instruction_key)
	stop_sound_key(welcome_key)
	module.host.set_text_entry(false)
	if rows != null:
		rows.free()
		rows = null
	if curtain != null:
		curtain.free()
		curtain = null

func on_tick() -> void:
	var pool = module.host.sound_pool
	if locked:
		if welcome_handle != TlcSoundPool.NO_HANDLE and not pool.is_active(welcome_handle):
			welcome_handle = TlcSoundPool.NO_HANDLE
			module.open_stop()
		return
	if music_pending and is_top_screen() and not pool.is_active(instruction_handle):
		_start_music()
	_step_hold()

func handle_back() -> void:
	if not locked:
		ask_to_quit()

func refresh() -> void:
	rows.show_roster(roster, _details)

func row_rect(row: int) -> Rect2i:
	return rows.row_rects[row]

func row_at(point: Vector2i) -> int:
	for row in rows.row_rects.size():
		if rows.row_rects[row].has_point(point) and roster.top + row < roster.count():
			return row
	return NO_ROW

func zone_at(point: Vector2i) -> String:
	var row = row_at(point)
	return "row_%d" % row if row != NO_ROW else super(point)

func on_pointer(event: InputEventMouse) -> bool:
	if event is InputEventMouseMotion:
		if module.cursors != null:
			module.cursors.show_cursor()
		if _held_row != NO_ROW and row_at(Vector2i(event.position.floor())) != _held_row:
			_held_row = NO_ROW
		return locked
	if locked:
		return true
	var button = event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return false
	var row = row_at(Vector2i(button.position.floor()))
	if not button.pressed:
		var released = _held_row
		_held_row = NO_ROW
		if released != NO_ROW and released == row:
			_choose_row(row)
		return false
	_held_row = NO_ROW
	if row == NO_ROW:
		return false
	var touched = button.device == InputEvent.DEVICE_ID_EMULATION
	if button.double_click and (not touched or roster.top + row == roster.selected):
		accept()
	elif touched:
		_held_row = row
		_held_ticks = 0
	else:
		_choose_row(row)
	return true

func on_hotspot(spot_name: String) -> void:
	if locked:
		return
	if controls.has(spot_name):
		controls[spot_name].resume()
	match spot_name:
		UP_SPOT:
			_refresh_if(roster.scroll_up())
		DOWN_SPOT:
			_refresh_if(roster.scroll_down())
		NEW_SPOT:
			_begin_new()
		ENTER_SPOT:
			accept()
		QUIT_SPOT:
			ask_to_quit()

func on_key_event(event: InputEventKey) -> bool:
	if locked or (event.echo and not REPEATING_KEYS.has(event.keycode)):
		return true
	if event.ctrl_pressed:
		if event.keycode == KEY_R:
			ask_to_remove()
		elif event.keycode == KEY_M:
			_toggle_music()
		return true
	match event.keycode:
		KEY_ESCAPE:
			ask_to_quit()
		KEY_ENTER, KEY_KP_ENTER:
			accept()
		KEY_UP:
			_refresh_if(roster.scroll_up())
		KEY_DOWN:
			_refresh_if(roster.scroll_down())
		KEY_BACKSPACE:
			_refresh_if(roster.delete_letter())
		_:
			if event.unicode > 0:
				_type(String.chr(event.unicode))
	return true

func accept() -> void:
	if locked:
		return
	var player_name = roster.confirm()
	if player_name == "":
		return
	var signed_in = session().choose_player(player_name) if session().has_profile(player_name) else session().add_player(player_name)
	if not signed_in:
		push_error("RrsSignInScreen: the player cannot be signed in")
		return
	_lock()
	refresh()
	stop_sound_key(instruction_key)
	if int(session().record().activity) == RrsProgress.NEW_PLAYER_ACTIVITY:
		welcome_key = str(table[RrsAssets.SIGN_IN_FIELD_NEW_PLAYER][RrsAssets.SIGN_IN_FIELD_SOUND])
	else:
		curtain = TlcInkRect.create(full_screen(), RrsAssets.SIGN_IN_BLACK_INK, true)
		stage.add_overlay_node(curtain, layer_base)
		var choices: Array = table[RrsAssets.SIGN_IN_FIELD_WELCOME_BACK][RrsAssets.SIGN_IN_FIELD_SOUNDS]
		welcome_key = str(choices[session().random.randi_range(0, choices.size() - 1)])
	welcome_handle = play_sound(welcome_key, TlcSoundChannel.Category.SPEECH)

func ask_to_remove() -> void:
	if roster.is_empty() or roster.is_lone_blank():
		return
	_open_dialog(REMOVE_SCREEN)

func ask_to_quit() -> void:
	stop_sound_key(instruction_key)
	_open_dialog(QUIT_SCREEN)

func remove_chosen() -> void:
	var pending = roster.has_pending()
	var removed = roster.delete_selected()
	if not pending:
		session().remove_player(removed)
	refresh()

func _lock() -> void:
	locked = true
	hotspots.input_locked = true
	music_pending = false
	_held_row = NO_ROW
	module.host.set_text_entry(false)

func _start_sheets() -> void:
	for lookup_key in [RrsAssets.SIGN_IN_TALL_PART_SHEET, RrsAssets.SIGN_IN_LIST_SIDE_SHEET]:
		_sheet_actor(lookup_key).play(FIRST_TRACK)
	var control_keys = {NEW_SPOT: RrsAssets.SIGN_IN_NEW_SHEET, ENTER_SPOT: RrsAssets.SIGN_IN_ENTER_SHEET, QUIT_SPOT: RrsAssets.SIGN_IN_QUIT_SHEET}
	for spot_name in control_keys:
		controls[spot_name] = _sheet_actor(control_keys[spot_name])
		controls[spot_name].play(FIRST_TRACK)

func _sheet_actor(sheet_key: String) -> TlcActor:
	for row_index in sheet_composition.rows.size():
		if str(sheet_composition.rows[row_index].get("key", "")) == sheet_key:
			return sheet_composition.row_actor(row_index)
	return null

func _build_roster() -> void:
	var font = stage.pack.font(RrsAssets.SHELL_FONT)
	roster = RrsSignInRoster.for_names(session().profile_names())
	roster.visible_rows = RrsAssets.SIGN_IN_ROW_REGIONS.size()
	roster.max_names = int(table[RrsAssets.SIGN_IN_FIELD_PLAYER_LIMIT])
	roster.max_name_length = int(table[RrsAssets.SIGN_IN_FIELD_NAME_LIMIT])
	roster.max_width = sheet_composition.region(RrsAssets.SIGN_IN_NAME_COLUMN_ROW).size.x
	roster.measure = font.measure

func _build_rows() -> void:
	var rects: Array[Rect2i] = []
	for region in RrsAssets.SIGN_IN_ROW_REGIONS:
		rects.append(sheet_composition.region(region))
	var ranks: Array[TlcActor] = []
	for row_index in sheet_composition.rows.size():
		if str(sheet_composition.rows[row_index].get("key", "")) == RrsAssets.SIGN_IN_RANK_SHEET:
			ranks.append(sheet_composition.row_actor(row_index))
	var names_left = sheet_composition.region(RrsAssets.SIGN_IN_NAME_COLUMN_ROW).position.x
	rows = RrsSignInRows.create(stage.pack.font(RrsAssets.SHELL_FONT), rects, names_left, ranks)
	stage.stamp_layer.add_child(rows)

func _add_hotspots() -> void:
	hotspots.add_rect(UP_SPOT, sheet_composition.region(RrsAssets.SIGN_IN_UP_REGION))
	hotspots.add_rect(DOWN_SPOT, sheet_composition.region(RrsAssets.SIGN_IN_DOWN_REGION))
	for spot_name in controls:
		var actor: TlcActor = controls[spot_name]
		var row_index = sheet_composition.find_row(int(actor.sheet.key.get_slice(":", 1)))
		hotspots.add_predicate(spot_name, sheet_composition.row_rect(row_index), actor.is_opaque_at)

func _details(player_name: String) -> Dictionary:
	var record: Dictionary = session().profiles.get(player_name, {})
	if record.is_empty():
		return {}
	var rank = int(record.rank)
	var points = RrsSignInRows.points_text(int(record.total_points), int(table[RrsAssets.SIGN_IN_FIELD_POINTS_LIMIT]))
	return {"rank": rank, "points": points, "rank_name": words().ui_string(RrsAssets.UI_RANK_PREFIX + str(rank))}

func _choose_row(row: int) -> void:
	if roster.top + row == roster.selected:
		_open_keyboard()
	else:
		_refresh_if(roster.select_row(row))

func _step_hold() -> void:
	if _held_row == NO_ROW:
		return
	_held_ticks += 1
	if _held_ticks < RrsAssets.SIGN_IN_HOLD_MILLISECONDS / TlcSequence.MILLISECONDS_PER_TICK:
		return
	var row = _held_row
	_held_row = NO_ROW
	if roster.select_row(row):
		refresh()
		ask_to_remove()

func _type(character: String) -> void:
	if module.cursors != null:
		module.cursors.hide_cursor()
	match roster.type_character(character):
		TlcSignInRoster.TypeResult.ACCEPTED:
			refresh()
		TlcSignInRoster.TypeResult.ROSTER_FULL:
			_open_dialog(FULL_NOTICE_SCREEN)

func _begin_new() -> void:
	if not roster.begin_new():
		_open_dialog(FULL_NOTICE_SCREEN)
		return
	refresh()
	_open_keyboard()

func _open_keyboard() -> void:
	module.host.set_text_entry(true)
	module.host.request_text_entry()

func _open_dialog(screen_name: String) -> void:
	_held_row = NO_ROW
	module.host.set_text_entry(false)
	if module.cursors != null:
		module.cursors.show_cursor()
	module.show_screen(screen_name)

func _start_music() -> void:
	music_pending = false
	_music.play(str(table[RrsAssets.SIGN_IN_FIELD_MUSIC]), true)
	module.apply_music()

func _toggle_music() -> void:
	module.toggle_music()

func _refresh_if(changed: bool) -> void:
	if changed:
		refresh()
