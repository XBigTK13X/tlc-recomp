class_name RrsScienceScreen
extends RrsScreen

enum State { WAITING, PRESSING, SOUNDING, LEFT }

const STEP_MILLISECONDS = 125

var table: Dictionary = {}
var level = 0
var level_row: Dictionary = {}
var round_state: RrsScienceRound = null
var board: RrsScienceBoard = null
var state = State.WAITING
var result_handle = TlcSoundPool.NO_HANDLE
var talker: RrsScienceTalker = null
var step_timer: TlcStepTimer = null

func enter() -> void:
	table = words().table(RrsAssets.TABLE_SCIENCE)
	var levels: Array = table[RrsAssets.SCIENCE_FIELD_LEVELS]
	level = clampi(int(session().record().activity), 0, levels.size() - 1)
	level_row = levels[level]
	round_state = RrsScienceReward.deal(session(), level_row)
	board = RrsScienceBoard.create(self, level_row)
	board.press_finished.connect(_on_press_finished)
	board.show_passage(round_state.section())
	board.dim()
	talker = RrsScienceTalker.create(self, table, level, board)
	step_timer = TlcStepTimer.create(STEP_MILLISECONDS)

func exit() -> void:
	state = State.LEFT
	if talker != null:
		talker.stop()
	for sound_key in module.sound_handles.keys():
		stop_sound_key(sound_key)

func on_advance(milliseconds: int) -> void:
	if state == State.LEFT or not is_top_screen():
		return
	talker.resume()
	if step_timer.advance(milliseconds):
		talker.start_due()
	talker.advance(milliseconds)
	if state == State.WAITING:
		talker.count_idle(milliseconds)
	if state != State.SOUNDING:
		return
	if module.host.sound_pool.is_active(result_handle):
		return
	if not round_state.move_on():
		_leave_to_room()
		return
	state = State.WAITING
	board.show_passage(round_state.section())
	board.ready()
	talker.restart_idle()
	play_sound(RrsAssets.SCIENCE_NEXT_SOUND)

func set_frozen(frozen: bool) -> void:
	super(frozen)
	if frozen and talker != null:
		talker.suspend()

func is_locked() -> bool:
	return state == State.PRESSING or state == State.SOUNDING

func allows_options() -> bool:
	return state != State.LEFT and session().has_active()

func allows_quit_question() -> bool:
	return allows_options()

func handle_back() -> void:
	if state == State.WAITING:
		talker.interrupt()
		super()

func on_key_event(event: InputEventKey) -> bool:
	if not event.pressed or event.echo or state != State.WAITING:
		return true
	talker.interrupt()
	if shell_key(event):
		return true
	if event.keycode == KEY_F1:
		talker.request_help()
	elif event.keycode == KEY_LEFT or event.keycode == KEY_RIGHT:
		_press(event.keycode == KEY_LEFT)
	return true

func zone_at(point: Vector2i) -> String:
	if board.read_rect.has_point(point):
		return "read"
	var answer = board.button_at(point)
	if answer != "":
		return answer
	if board.helper_rect.has_point(point):
		return "helper"
	return "" if board.covers(point) else ANYWHERE_ZONE

func on_pointer(event: InputEventMouse) -> bool:
	var button = event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT or state == State.LEFT:
		return true
	var location = Vector2i(button.position)
	if state == State.WAITING:
		_click(location)
	elif not board.covers(location):
		_leave_to_room()
	return true

func _click(location: Vector2i) -> void:
	talker.restart_idle()
	if board.read_rect.has_point(location):
		board.press_read_button()
		talker.read_passage(round_state.section())
		return
	if talker.help_due and board.helper_rect.has_point(location):
		return
	if talker.is_listing():
		talker.interrupt()
		return
	var answer = board.button_at(location)
	if answer != "":
		_press(answer == "left")
	elif board.helper_rect.has_point(location):
		talker.request_help()
	elif board.book_rect.has_point(location):
		if not talker.is_reading():
			talker.read_passage(round_state.section())
	elif not board.covers(location):
		_leave_to_room()

func _press(left: bool) -> void:
	talker.interrupt()
	state = State.PRESSING
	board.press(left)

func _on_press_finished(left: bool) -> void:
	if state != State.PRESSING:
		return
	state = State.SOUNDING
	var right = round_state.answer(left)
	board.rest(left)
	result_handle = play_sound(RrsAssets.SCIENCE_RIGHT_SOUND if right else RrsAssets.SCIENCE_WRONG_SOUND)

func _leave_to_room() -> void:
	state = State.LEFT
	RrsScienceReward.leave(session(), round_state)
	module.replace_screen(RrsProgress.ENTRY_ACTIVITY_ROOM)
