class_name TlcActor
extends Node2D

signal held
signal finished
signal looped
signal screen_callback(code: int, event: TlcAnimationEvent)
signal cel_drawing(event_index: int)

enum ActorState { STOPPED = 0, IDLE = 2, PLAYING = 3, HELD = 5 }
enum AnimationCode {
	END = -1, LOOP = -2, SET_COMPOSITE_COUNT = -3, HOLD = -4, JUMP_TO_LABEL = -5,
	SET_BASE_POSITION = -6, DEFINE_LABEL = -7, ADD_BASE_X = -8, ADD_BASE_Y = -9,
	SWITCH_TRACK = -10, PLAY_ATTACHED_SOUND = -11, YIELD_TICK = -12,
	RESUME_LINKED = -13, HIDE_LINKED = -14, NO_OPERATION = -15, RESET_LINKED = -16,
	MOVE_LINKED = -17, SET_FLAG = -18, SET_REPEAT_COUNT = -19, REPEAT = -20, STOP_SOUND = -21,
	DEFINE_SECOND_LABEL = -22, SET_SECOND_REPEAT_COUNT = -23, REPEAT_SECOND = -24,
}
enum SwitchMode { RANDOM_TRACK = 1, NO_SWITCH = 2, FIXED_TRACK = 3, RANDOM_TRACK_IN_RANGE = 4 }

const SCREEN_CALLBACK_THRESHOLD = -500
const MAX_COMMANDS_PER_TICK = 1000
const ATTACHED_SOUND_PRIORITY = 10
const FLAG_SET_BY_OPCODE = 2
const NO_END_FRAME = -1

var stage: TlcStage = null
var sheet: TlcAnimationSheet = null
var state = ActorState.STOPPED
var track_index = 0
var event_index = 0
var resume_index = 0
var loop_count = 0
var repeat_counter = 0
var label = 0
var label_start_index = 0
var second_repeat_counter = 0
var second_label = 0
var second_label_start_index = 0
var base_position = Vector2i.ZERO
var linked_actor: TlcActor = null
var attached_sound_key = ""
var reset_when_sound_idle = false
var actor_flag = 0
var frozen = false
var layer = 0:
	set(value):
		layer = value
		if stage != null:
			stage.change_actor_layer(self)
var layer_serial = 0
var keeps_last_frame = false
var frame_milliseconds = 0
var repeats_held_cel = false
var runs_left = 0
var held_cel_index = 0
var picture_serial = 0
var mirrored = false:
	set(value):
		if value != mirrored:
			_flip_in_place(value)
		mirrored = value
		_cels.mirrored = value
var left_edge = TlcCelSprites.NO_LEFT_EDGE:
	set(value):
		left_edge = value
		_cels.left_edge = value
var drawn_cels: Array[Dictionary] = []
var _erase_pending = false
var _ticks_left = NO_END_FRAME
var _due_milliseconds = 0
var _shown_event: TlcAnimationEvent = null
var _cels = TlcCelSprites.new(self, drawn_cels)

func load_sheet(animation_sheet: TlcAnimationSheet) -> void:
	_deactivate()
	picture_serial += 1
	sheet = animation_sheet
	_shown_event = null
	if sheet != null and sheet.frame_milliseconds > 0:
		frame_milliseconds = sheet.frame_milliseconds
	state = ActorState.STOPPED
	_select_track(0)
	_reset_counters()
	_clear_cels()

func play(play_track_index: int, first_frame: int = 0, end_frame: int = NO_END_FRAME, run_count: int = 0) -> void:
	if not _select_track(play_track_index):
		return
	picture_serial += 1
	_reset_counters()
	if first_frame != 0 or end_frame != NO_END_FRAME:
		_seek_range(first_frame, end_frame)
	runs_left = maxi(run_count, 0)
	state = ActorState.PLAYING
	_erase_pending = true
	_activate()
	_show_first_cel()

func show_still(still_track_index: int) -> void:
	if not _select_track(still_track_index):
		return
	picture_serial += 1
	_reset_counters()
	state = ActorState.IDLE
	_activate()
	_show_first_cel()

func show_frame(frame_track_index: int, frame_index: int) -> void:
	if not _select_track(frame_track_index):
		return
	picture_serial += 1
	_reset_counters()
	state = ActorState.STOPPED
	_erase_pending = false
	_clear_cels()
	var event = sheet.frame_front_cel(track_index, frame_index)
	if event != null:
		_place_cel(event)
	_activate()

func show_event(new_event_index: int) -> void:
	if sheet == null:
		return
	picture_serial += 1
	event_index = clampi(new_event_index, 0, sheet.end_event_index(track_index))
	resume_index = event_index
	held_cel_index = event_index
	_activate()
	var event: TlcAnimationEvent = current_track()[event_index]
	if event.is_cel():
		_clear_cels()
		_place_cel(event)
		_erase_pending = steps_on_ticks() and state == ActorState.PLAYING

func select_track(new_track_index: int) -> void:
	if not _select_track(new_track_index):
		return
	picture_serial += 1
	_ticks_left = NO_END_FRAME
	_erase_pending = true

func resume() -> void:
	if not is_active():
		play(track_index)
		return
	if state == ActorState.HELD:
		event_index = held_cel_index if repeats_held_cel else resume_index
		_erase_pending = true
	if state != ActorState.PLAYING:
		_due_milliseconds = _stage_milliseconds()
	state = ActorState.PLAYING
	loop_count = 0

func reset() -> void:
	_reset_counters()
	state = ActorState.IDLE

func stop() -> void:
	reset()
	hide_actor()

func hide_actor() -> void:
	picture_serial += 1
	state = ActorState.STOPPED
	_erase_pending = true
	if not steps_on_ticks():
		_clear_cels()
	_deactivate()

func set_base_position(position_value: Vector2i) -> void:
	base_position = position_value

func move_to(position_value: Vector2i) -> void:
	_cels.shift(position_value - base_position)
	base_position = position_value

func place_corner(point: Vector2i) -> void:
	var event = _reference_event()
	if event == null:
		return
	if not drawn_cels.is_empty():
		_cels.shift(point - drawn_cels.back().position)
	base_position += point - _cel_position(event)

func is_opaque_at(point: Vector2i) -> bool:
	return sheet != null and not drawn_cels.is_empty() and _cels.is_opaque_at(sheet.atlas_image(), point)

func picture() -> Dictionary:
	return {"mirrored": mirrored, "shown_event": _shown_event, "sheet": sheet, "cels": drawn_cels.duplicate(true), "base_position": base_position, "active": is_active()}

func restore_picture(saved_picture: Dictionary) -> void:
	picture_serial += 1
	mirrored = saved_picture.mirrored
	sheet = saved_picture.sheet
	base_position = saved_picture.base_position
	state = ActorState.STOPPED
	_reset_counters()
	_erase_pending = false
	_clear_cels()
	for cel in saved_picture.cels:
		_cels.show(sheet, cel.cel, cel.position)
	_shown_event = saved_picture.shown_event
	if saved_picture.active:
		_activate()
	else:
		_deactivate()

func link_to(other_actor: TlcActor) -> void:
	linked_actor = other_actor

func attach_sound(key: String) -> void:
	attached_sound_key = key

func is_active() -> bool:
	return stage != null and stage.is_actor_active(self)

func is_finished() -> bool:
	return state == ActorState.STOPPED and (keeps_last_frame or not is_active())

func current_track() -> Array:
	return sheet.track(track_index)

func apply_pending_erase() -> void:
	if _erase_pending and not frozen and steps_on_ticks():
		_clear_cels()
		_erase_pending = false

func _place_cel(event: TlcAnimationEvent) -> void:
	var cel_position = _cel_position(event)
	_shown_event = event
	if not _is_drawable(cel_position.x, sheet.cel_size(event.code).x):
		return
	if sheet.is_persistent(event) and stage != null:
		stage.stamp_cel(sheet, event.code, cel_position)
	else:
		_cels.show(sheet, event.code, cel_position)

func _cel_position(event: TlcAnimationEvent) -> Vector2i:
	if mirrored:
		return base_position + Vector2i(-event.offset_x - sheet.cel_size(event.code).x, event.offset_y)
	return base_position + Vector2i(event.offset_x, event.offset_y)

func _reference_event() -> TlcAnimationEvent:
	if _shown_event != null or sheet == null:
		return _shown_event
	for event in current_track():
		if event.is_cel():
			return event
	return null

func _flip_in_place(flipped: bool) -> void:
	var event = _reference_event()
	if event != null:
		var left = _cel_position(event).x
		base_position.x = left + sheet.cel_size(event.code).x + event.offset_x if flipped else left - event.offset_x

func step() -> void:
	TlcActorStepper.step(self)

func steps_on_ticks() -> bool:
	return frame_milliseconds <= 0

func advance(milliseconds: int) -> void:
	if frozen:
		_due_milliseconds += milliseconds
	elif state == ActorState.PLAYING:
		_step_when_due()

func _step_when_due() -> void:
	var now = _stage_milliseconds()
	if now < _due_milliseconds:
		return
	_due_milliseconds += frame_milliseconds
	if now > _due_milliseconds + frame_milliseconds / 2:
		_due_milliseconds = now + frame_milliseconds
	step()

func _show_first_cel() -> void:
	if steps_on_ticks():
		return
	_due_milliseconds = _stage_milliseconds()
	if frozen:
		return
	if state == ActorState.PLAYING:
		_step_when_due()
	else:
		step()

func _stage_milliseconds() -> int:
	return stage.elapsed_milliseconds if stage != null else 0

func _is_drawable(left: int, width: int) -> bool:
	if left_edge != TlcCelSprites.NO_LEFT_EDGE:
		return true
	if stage == null:
		return left >= 0 and left + width <= TlcStage.NATIVE_SIZE.x
	return stage.draws_cels_past_edges or (left >= 0 and left + width <= stage.native_size.x)

func _clear_cels() -> void:
	_cels.clear()

func _seek_range(first_frame: int, end_frame: int) -> void:
	var start_index = sheet.frame_start(track_index, first_frame)
	if start_index < 0:
		_ticks_left = 0
		return
	for ii in start_index:
		TlcActorStepper.apply_skipped_event(self, ii)
	event_index = start_index
	if end_frame != NO_END_FRAME:
		_ticks_left = maxi(end_frame - first_frame, 0)

func _end() -> void:
	_reset_counters()
	state = ActorState.STOPPED
	_erase_pending = false
	if not keeps_last_frame:
		_clear_cels()
		_deactivate()
	finished.emit()

func _select_track(new_track_index: int) -> bool:
	if sheet == null or new_track_index < 0 or new_track_index >= sheet.track_count:
		return false
	if new_track_index != track_index:
		_shown_event = null
	track_index = new_track_index
	event_index = 0
	return true

func _reset_counters() -> void:
	event_index = 0
	resume_index = 0
	loop_count = 0
	repeat_counter = 0
	runs_left = 0
	second_repeat_counter = 0
	_ticks_left = NO_END_FRAME

func _activate() -> void:
	if stage != null:
		stage.activate_actor(self)

func _deactivate() -> void:
	if stage != null:
		stage.deactivate_actor(self)
