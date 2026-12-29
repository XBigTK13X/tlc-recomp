class_name RrsJournalScreen
extends RrsScreen

enum State { WORKING, LEAVING, LEFT }

var table: Dictionary = {}
var level = 0
var board: RrsJournalBoard = null
var talker: RrsJournalTalker = null
var print_due = false
var state = State.WORKING
var leave_handle = TlcSoundPool.NO_HANDLE

func enter() -> void:
	table = words().table(RrsAssets.TABLE_JOURNAL)
	level = RrsJournalRules.level_for(int(session().record().activity))
	board = RrsJournalBoard.create(self, table[RrsAssets.JOURNAL_FIELD_LEVELS][level], table[RrsAssets.JOURNAL_FIELD_REGION_MARKERS])
	var is_kept = RrsJournalReward.open_story(session(), board.story.editor, board.beginning)
	talker = RrsJournalTalker.create(self, table, level, board, is_kept)
	board.button_rested.connect(_on_button_rested)
	board.place_caret()
	board.story.open_keyboard(module.host)

func exit() -> void:
	state = State.LEFT
	if talker != null:
		talker.stop()
	if board != null:
		board.release()
	for sound_key in module.sound_handles.keys():
		stop_sound_key(sound_key)

func on_advance(milliseconds: int) -> void:
	if state == State.LEAVING and is_top_screen() and not module.host.sound_pool.is_active(leave_handle):
		_leave_to_room()
	elif state == State.WORKING and is_top_screen():
		if print_due:
			_open_print()
		else:
			talker.advance(milliseconds)

func set_frozen(frozen: bool) -> void:
	super(frozen)
	if board == null or board.story == null:
		return
	if frozen:
		talker.interrupt()
		board.story.close_keyboard()
	elif state == State.WORKING:
		board.story.open_keyboard(module.host)

func allows_options() -> bool:
	return state == State.WORKING and session().has_active()

func allows_quit_question() -> bool:
	return allows_options()

func handle_back() -> void:
	if state == State.LEAVING:
		_cut_leaving()
	elif state == State.WORKING:
		super()

func on_key_event(event: InputEventKey) -> bool:
	if not event.pressed:
		return true
	if state == State.LEAVING:
		_cut_leaving()
	elif state == State.WORKING:
		talker.interrupt()
		if not shell_key(event) and not _shortcut(event):
			board.story.handle_key_event(event)
	return true

func zone_at(point: Vector2i) -> String:
	var button = board.button_at(point)
	if button != "":
		return button
	var region = board.region_at(point)
	return "region_%d" % region if region != RrsJournalBoard.NO_REGION else super(point)

func on_pointer(event: InputEventMouse) -> bool:
	var button = event as InputEventMouseButton
	var is_press = button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT
	if is_press and _is_gated(Vector2i(button.position)):
		return true
	if state == State.LEAVING and is_press:
		_cut_leaving()
	elif state == State.WORKING:
		if is_press:
			talker.interrupt()
		if not board.story.handle_pointer(event) and is_press:
			_click(Vector2i(button.position))
	return true

func _is_gated(location: Vector2i) -> bool:
	return board.region_at(location) != RrsJournalBoard.NO_REGION and not talker.is_region_ready()

func _shortcut(event: InputEventKey) -> bool:
	var is_done = event.keycode == KEY_D and event.ctrl_pressed
	var is_print = event.keycode == KEY_T and event.ctrl_pressed
	if not is_done and not is_print and event.keycode != KEY_F1:
		return false
	if not event.echo:
		if is_done:
			_finish()
		else:
			_press_button(RrsJournalBoard.PRINT if is_print else RrsJournalBoard.HELPER)
	return true

func _click(location: Vector2i) -> void:
	var button = board.button_at(location)
	if button == RrsJournalBoard.DONE:
		_finish()
	elif button != "":
		_press_button(button)
	elif board.region_at(location) != RrsJournalBoard.NO_REGION:
		talker.say_region(board.region_at(location))

func _press_button(button: String) -> void:
	board.press(button)
	if button == RrsJournalBoard.HELPER:
		talker.request_help()

func _on_button_rested(button: String) -> void:
	if button == RrsJournalBoard.PRINT and state == State.WORKING:
		print_due = true

func _open_print() -> void:
	print_due = false
	var page = TlcPrintPage.capture_stage(stage, module.host.pack.palette_bytes(stage.palette_key))
	module.flow.push_overlay(RrsJournalPrint.create(module, page, board.story.editor.text))

func _finish() -> void:
	state = State.LEAVING
	print_due = false
	board.story.close_keyboard()
	board.press(RrsJournalBoard.DONE)
	leave_handle = play_sound(RrsAssets.JOURNAL_LEAVE_SOUND)

func _cut_leaving() -> void:
	stop_sound_key(RrsAssets.JOURNAL_LEAVE_SOUND)
	_leave_to_room()

func _leave_to_room() -> void:
	state = State.LEFT
	var entries: Array = module.text_layout(str(table[RrsAssets.JOURNAL_FIELD_WORD_LIST])).lines
	RrsJournalReward.leave(session(), board.story.editor, entries)
	module.replace_screen(RrsProgress.ENTRY_ACTIVITY_ROOM)
