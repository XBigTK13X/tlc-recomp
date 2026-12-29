class_name RrsEmailScreen
extends RrsScreen

enum State { WORKING, LEAVING, LEFT }

var table: Dictionary = {}
var level = 0
var letter: RrsEmailLetter = null
var board: RrsEmailBoard = null
var piece: RrsEmailPiece = null
var keys: RrsEmailKeys = null
var talker: RrsEmailTalker = null
var print_due = false
var is_returning = false
var state = State.WORKING
var send_handle = TlcSoundPool.NO_HANDLE
var leave_handle = TlcSoundPool.NO_HANDLE

func enter() -> void:
	table = words().table(RrsAssets.TABLE_EMAIL)
	level = RrsEmailRules.level_for(int(session().record().activity))
	var level_row: Dictionary = table[RrsAssets.EMAIL_FIELD_LEVELS][level]
	is_returning = RrsEmailReward.is_kept(session())
	letter = RrsEmailReward.open_letter(session(), level_row)
	board = RrsEmailBoard.create(self, level_row, letter)
	piece = RrsEmailPiece.create(self, board, letter)
	keys = RrsEmailKeys.create(board, letter, piece)
	talker = RrsEmailTalker.create(self, table, level, board, is_returning)
	board.button_rested.connect(_on_button_rested)
	piece.placed.connect(_on_word_placed)
	piece.refused.connect(talker.say_wrong)

func exit() -> void:
	state = State.LEFT
	if talker != null:
		talker.stop()
	for sound_key in module.sound_handles.keys():
		stop_sound_key(sound_key)

func on_advance(milliseconds: int) -> void:
	if not is_top_screen():
		return
	if state == State.LEAVING and not module.host.sound_pool.is_active(leave_handle):
		_leave_to_room()
	elif state == State.WORKING:
		if print_due:
			_open_print()
			return
		piece.advance(milliseconds)
		if send_handle != TlcSoundPool.NO_HANDLE and not module.host.sound_pool.is_active(send_handle):
			_judge(false)
		talker.advance(milliseconds)

func set_frozen(frozen: bool) -> void:
	super(frozen)
	if frozen and talker != null:
		talker.cut()

func allows_options() -> bool:
	return state == State.WORKING and not piece.is_flying() and session().has_active()

func allows_quit_question() -> bool:
	return allows_options()

func handle_back() -> void:
	if state == State.LEAVING:
		_cut_leaving()
	elif state == State.WORKING and not piece.is_flying():
		_interrupt()
		super()

func on_key_event(event: InputEventKey) -> bool:
	if not event.pressed:
		return true
	if state == State.LEAVING:
		_cut_leaving()
	elif state == State.WORKING and not piece.is_flying():
		_interrupt()
		if not shell_key(event) and not _shortcut(event) and not event.echo:
			keys.handle(event.keycode)
	return true

func zone_at(point: Vector2i) -> String:
	var target = board.target_at(point)
	if target.kind == RrsEmailBoard.TARGET_NONE:
		return super(point)
	if target.kind == RrsEmailBoard.TARGET_BLANK and letter.blanks[target.value] == RrsEmailLetter.EMPTY and not piece.is_held():
		return ""
	return "%s_%s" % [target.kind, target.value]

func on_pointer(event: InputEventMouse) -> bool:
	if event is InputEventMouseMotion:
		if state == State.WORKING:
			piece.follow(Vector2i(event.position))
		return true
	var button = event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return true
	var point = Vector2i(button.position)
	if not button.pressed:
		if state == State.WORKING and piece.is_held() and point != piece.press_point:
			piece.drop(point)
	elif state == State.LEAVING:
		_cut_leaving()
	elif state == State.WORKING and not piece.is_flying():
		_interrupt()
		keys.clear()
		if piece.is_held():
			piece.drop(point)
		else:
			_press(point)
	return true

func _interrupt() -> void:
	talker.interrupt()
	if send_handle != TlcSoundPool.NO_HANDLE:
		stop_sound_key(RrsAssets.EMAIL_SEND_SOUND)
		_judge(true)

func _press(point: Vector2i) -> void:
	var target = board.target_at(point)
	if target.kind == RrsEmailBoard.TARGET_BUTTON:
		_press_button(target.value)
	elif target.kind == RrsEmailBoard.TARGET_TRAY:
		piece.take(target.value, point)
	elif target.kind == RrsEmailBoard.TARGET_BLANK and letter.blanks[target.value] != RrsEmailLetter.EMPTY:
		piece.lift(target.value, point)
	elif target.kind == RrsEmailBoard.TARGET_HELPER:
		talker.say_helper()

func _press_button(button: String) -> void:
	board.press(button)
	if button == RrsEmailBoard.LEFT_TURN:
		_turn(RrsEmailLetter.LEFT)
	elif button == RrsEmailBoard.RIGHT_TURN:
		_turn(RrsEmailLetter.RIGHT)
	elif button == RrsEmailBoard.SEND:
		_send()
	elif button == RrsEmailBoard.LEAVE:
		_leave()
	elif button == RrsEmailBoard.HELP:
		_help()

func _turn(side: String) -> void:
	letter.turn(side)
	board.refresh_tray(side)

func _shortcut(event: InputEventKey) -> bool:
	var is_print = event.keycode == KEY_T and event.ctrl_pressed
	var is_send = event.keycode == KEY_S and event.ctrl_pressed
	var is_leave = event.keycode == KEY_D and event.ctrl_pressed
	var is_help = event.keycode == KEY_F1
	if not is_print and not is_send and not is_leave and not is_help:
		return false
	if not event.echo:
		if is_print:
			board.press(RrsEmailBoard.PRINT)
		elif is_send:
			_send()
		elif is_help:
			_help()
		else:
			_leave()
	return true

func _send() -> void:
	talker.interrupt()
	send_handle = play_sound(RrsAssets.EMAIL_SEND_SOUND)

func _judge(was_cut: bool) -> void:
	send_handle = TlcSoundPool.NO_HANDLE
	var verdict = letter.send()
	if verdict != RrsEmailLetter.Verdict.INCOMPLETE:
		talker.say_verdict(verdict == RrsEmailLetter.Verdict.SENSIBLE)
	elif not was_cut:
		talker.say_incomplete(session().random.randi_range(0, 1))

func _help() -> void:
	if letter.is_full():
		talker.say_reminder()
	else:
		talker.say_help()

func _on_word_placed() -> void:
	if letter.is_full():
		talker.say_reminder()

func _on_button_rested(button: String) -> void:
	if button == RrsEmailBoard.PRINT and state == State.WORKING:
		print_due = true

func _open_print() -> void:
	print_due = false
	var page = TlcPrintPage.capture_stage(stage, module.host.pack.palette_bytes(stage.palette_key))
	module.flow.push_overlay(RrsJournalPrint.create(module, page, "", RrsAssets.EMAIL_PRINT_IMAGE_FILE, ""))

func _leave() -> void:
	if letter.asks_before_leaving():
		talker.say_reminder()
		return
	talker.interrupt()
	print_due = false
	piece.discard()
	state = State.LEAVING
	leave_handle = play_sound(RrsAssets.EMAIL_LEAVE_SOUND)

func _cut_leaving() -> void:
	stop_sound_key(RrsAssets.EMAIL_LEAVE_SOUND)
	_leave_to_room()

func _leave_to_room() -> void:
	state = State.LEFT
	RrsEmailReward.leave(session(), letter)
	module.replace_screen(RrsProgress.ENTRY_ACTIVITY_ROOM)
