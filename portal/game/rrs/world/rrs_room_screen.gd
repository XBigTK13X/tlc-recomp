class_name RrsRoomScreen
extends RrsScreen

const STEP_MILLISECONDS = 83
const FRONT_LAYER = 105

var room_composition: RrsComposition = null
var step_timer: TlcStepTimer = null
var has_stepped = false
var is_locked = false
var has_left = false
var _music: TlcMusicPlayer = null
var _music_key = ""
var _music_started = false

func open_room(composition_key: String, music_key: String, step_milliseconds: int = STEP_MILLISECONDS) -> void:
	stage.draws_cels_past_edges = true
	room_composition = composition(composition_key)
	room_composition.build(self)
	_music_key = music_key
	_music = module.host.use_music_player()
	_music.stop()
	_music.seamless_loops = true
	step_timer = TlcStepTimer.create(step_milliseconds)

func exit() -> void:
	has_left = true
	for sound_key in module.sound_handles.keys():
		stop_sound_key(sound_key)
	_music.stop()
	stage.draws_cels_past_edges = false

func on_advance(milliseconds: int) -> void:
	if has_left:
		return
	_update(milliseconds)
	if has_left or not step_timer.advance(milliseconds):
		return
	_step()
	has_stepped = true

func allows_bezel() -> bool:
	return not is_locked and session().has_active()

func allows_options() -> bool:
	return allows_bezel()

func allows_quit_question() -> bool:
	return not is_locked

func on_pointer(event: InputEventMouse) -> bool:
	var button = event as InputEventMouseButton
	if is_locked or button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return true
	if shell_pointer(event):
		_drop_line()
	else:
		click(Vector2i(button.position))
	return true

func on_key_event(event: InputEventKey) -> bool:
	if not event.pressed or event.echo or is_locked:
		return true
	if event.keycode == KEY_TAB:
		_drop_line()
	else:
		_interrupt()
	if not shell_key(event) and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_press_enter()
	return true

func handle_back() -> void:
	if is_locked:
		return
	_interrupt()
	open_quit_question()

func click(_point: Vector2i) -> void:
	pass

func start_music() -> void:
	if _music_started:
		return
	_music_started = true
	_music.play(_music_key, true)
	module.apply_music()

func region_has(number: int, point: Vector2i) -> bool:
	return room_composition.find_row(number) >= 0 and covers(room_composition.region(number), point)

func covers(edges: Rect2i, point: Vector2i) -> bool:
	return Rect2i(edges.position, edges.size + Vector2i.ONE).has_point(point)

func sheet_actor(sheet_key: String) -> TlcActor:
	for row_index in room_composition.rows.size():
		if room_composition.rows[row_index].get("key", "") == sheet_key and room_composition.row_actor(row_index) != null:
			return room_composition.row_actor(row_index)
	return null

func leave_by_door() -> void:
	is_locked = true
	has_left = true
	session().advance()

func _update(_milliseconds: int) -> void:
	pass

func _step() -> void:
	pass

func _press_enter() -> void:
	pass

func _drop_line() -> void:
	pass

func _interrupt() -> void:
	_drop_line()
