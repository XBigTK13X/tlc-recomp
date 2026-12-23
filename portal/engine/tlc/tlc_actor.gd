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
const UNUSED_RETAIL_CODES = [
	AnimationCode.RESUME_LINKED, AnimationCode.HIDE_LINKED, AnimationCode.NO_OPERATION, AnimationCode.RESET_LINKED,
	AnimationCode.MOVE_LINKED, AnimationCode.SET_FLAG,
]

static var _warned_codes: Dictionary = {}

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
var keeps_last_frame = false
var left_edge = TlcCelSprites.NO_LEFT_EDGE:
	set(value):
		left_edge = value
		_cels.left_edge = value
var drawn_cels: Array[Dictionary] = []
var _erase_pending = false
var _ticks_left = NO_END_FRAME
var _cels = TlcCelSprites.new(self, drawn_cels)

func load_sheet(animation_sheet: TlcAnimationSheet) -> void:
	_deactivate()
	sheet = animation_sheet
	state = ActorState.STOPPED
	_select_track(0)
	_reset_counters()
	_clear_cels()

func play(play_track_index: int, first_frame: int = 0, end_frame: int = NO_END_FRAME) -> void:
	if not _select_track(play_track_index):
		return
	_reset_counters()
	if first_frame != 0 or end_frame != NO_END_FRAME:
		_seek_range(first_frame, end_frame)
	state = ActorState.PLAYING
	_erase_pending = true
	_activate()

func show_still(still_track_index: int) -> void:
	if not _select_track(still_track_index):
		return
	_reset_counters()
	state = ActorState.IDLE
	_activate()

func show_frame(frame_track_index: int, frame_index: int) -> void:
	if not _select_track(frame_track_index):
		return
	_reset_counters()
	state = ActorState.STOPPED
	_erase_pending = false
	_clear_cels()
	var event = sheet.frame_front_cel(track_index, frame_index)
	if event != null:
		_place_cel(event)
	_activate()

func select_track(new_track_index: int) -> void:
	if not _select_track(new_track_index):
		return
	_ticks_left = NO_END_FRAME
	_erase_pending = true

func resume() -> void:
	if not is_active():
		play(track_index)
		return
	if state == ActorState.HELD:
		event_index = resume_index
		_erase_pending = true
	state = ActorState.PLAYING
	loop_count = 0

func reset() -> void:
	_reset_counters()
	state = ActorState.IDLE

func stop() -> void:
	reset()
	hide_actor()

func hide_actor() -> void:
	state = ActorState.STOPPED
	_erase_pending = true
	_deactivate()

func set_base_position(position_value: Vector2i) -> void:
	base_position = position_value

func move_to(position_value: Vector2i) -> void:
	_cels.shift(position_value - base_position)
	base_position = position_value

func picture() -> Dictionary:
	return {"sheet": sheet, "cels": drawn_cels.duplicate(true), "base_position": base_position, "active": is_active()}

func restore_picture(saved_picture: Dictionary) -> void:
	sheet = saved_picture.sheet
	base_position = saved_picture.base_position
	state = ActorState.STOPPED
	_reset_counters()
	_erase_pending = false
	_clear_cels()
	for cel in saved_picture.cels:
		_cels.show(sheet, cel.cel, cel.position)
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

func current_track() -> Array:
	return sheet.track(track_index)

func apply_pending_erase() -> void:
	if _erase_pending and not frozen:
		_clear_cels()
		_erase_pending = false

func step() -> void:
	if sheet == null or state == ActorState.STOPPED or frozen:
		return
	if _ticks_left == 0:
		_end()
		return
	var track = current_track()
	var composite_count = 1
	var rewind_index = event_index
	var index = event_index
	var commands_run = 0
	var draws_cel = true
	while true:
		commands_run += 1
		if commands_run > MAX_COMMANDS_PER_TICK:
			push_error("TlcActor: more than " + str(MAX_COMMANDS_PER_TICK) + " commands in one tick in sheet " + sheet.key + " track " + str(track_index))
			stop()
			return
		if index < 0 or index >= track.size():
			push_error("TlcActor: event " + str(index) + " is outside sheet " + sheet.key + " track " + str(track_index))
			stop()
			return
		var event: TlcAnimationEvent = track[index]
		if event.is_cel():
			break
		if event.code in UNUSED_RETAIL_CODES:
			_warn_unused_code(event.code)
		match event.code:
			AnimationCode.END:
				_end()
				return
			AnimationCode.LOOP:
				loop_count += 1
				index = 0
				looped.emit()
			AnimationCode.SET_COMPOSITE_COUNT:
				composite_count = event.offset_x
				index += 1
			AnimationCode.HOLD:
				if state != ActorState.HELD:
					state = ActorState.HELD
					held.emit()
				rewind_index = index
				index += 1
			AnimationCode.JUMP_TO_LABEL:
				index = _label_jump_target(track, event.offset_x, index)
			AnimationCode.SET_BASE_POSITION:
				if event.offset_x >= 0:
					base_position.x = event.offset_x
				if event.offset_y >= 0:
					base_position.y = event.offset_y
				index += 1
			AnimationCode.DEFINE_LABEL:
				label = event.offset_x
				label_start_index = index + 1
				index += 1
			AnimationCode.ADD_BASE_X:
				base_position.x += event.offset_x
				index += 1
			AnimationCode.ADD_BASE_Y:
				base_position.y += event.offset_x
				index += 1
			AnimationCode.SWITCH_TRACK:
				if event.offset_x == SwitchMode.NO_SWITCH:
					index += 1
				elif _switch_track(event):
					track = current_track()
					composite_count = 1
					index = 0
					rewind_index = 0
			AnimationCode.PLAY_ATTACHED_SOUND:
				if state == ActorState.PLAYING:
					_play_attached_sound()
					reset_when_sound_idle = event.offset_x != 0
				index += 1
			AnimationCode.YIELD_TICK:
				index += 1
				draws_cel = false
				break
			AnimationCode.RESUME_LINKED:
				if linked_actor != null:
					linked_actor.resume()
				index += 1
			AnimationCode.HIDE_LINKED:
				if linked_actor != null:
					linked_actor.hide_actor()
				index += 1
			AnimationCode.NO_OPERATION:
				index += 1
			AnimationCode.RESET_LINKED:
				if linked_actor != null:
					linked_actor.reset()
				index += 1
			AnimationCode.MOVE_LINKED:
				if linked_actor != null:
					linked_actor.base_position = base_position + Vector2i(event.offset_x, event.offset_y)
					if linked_actor.state != ActorState.PLAYING:
						linked_actor._erase_pending = true
				index += 1
			AnimationCode.SET_FLAG:
				actor_flag = FLAG_SET_BY_OPCODE
				index += 1
			AnimationCode.SET_REPEAT_COUNT:
				repeat_counter = event.offset_x
				index += 1
			AnimationCode.REPEAT:
				repeat_counter -= 1
				index = index + 1 if repeat_counter == 0 else label_start_index
			AnimationCode.DEFINE_SECOND_LABEL:
				second_label = event.offset_x
				second_label_start_index = index + 1
				index += 1
			AnimationCode.SET_SECOND_REPEAT_COUNT:
				second_repeat_counter = event.offset_x
				index += 1
			AnimationCode.REPEAT_SECOND:
				second_repeat_counter -= 1
				index = index + 1 if second_repeat_counter == 0 else second_label_start_index
			AnimationCode.STOP_SOUND:
				if stage != null and stage.sound_channel != null:
					stage.sound_channel.stop()
				index += 1
			_:
				if event.code <= SCREEN_CALLBACK_THRESHOLD:
					screen_callback.emit(event.code, event)
				else:
					push_error("TlcActor: unknown animation code " + str(event.code) + " in sheet " + sheet.key + " track " + str(track_index))
				index += 1
	if draws_cel:
		index = _draw_cels(track, index, composite_count)
	elif keeps_last_frame:
		_clear_cels()
	if _ticks_left > 0:
		_ticks_left -= 1
	_finish_tick(index, rewind_index)

func _finish_tick(index: int, rewind_index: int) -> void:
	event_index = index
	if state == ActorState.IDLE or state == ActorState.HELD:
		resume_index = index
		event_index = rewind_index
	if reset_when_sound_idle and not _sound_is_playing():
		reset()

func _draw_cels(track: Array, first_index: int, composite_count: int) -> int:
	cel_drawing.emit(first_index)
	_clear_cels()
	_erase_pending = state == ActorState.PLAYING and not keeps_last_frame
	var index = first_index
	for composite_index in composite_count:
		if index >= track.size():
			break
		_place_cel(track[index])
		index += 1
	return index

func _place_cel(event: TlcAnimationEvent) -> void:
	var cel_position = base_position + Vector2i(event.offset_x, event.offset_y)
	if not _is_drawable(cel_position.x, sheet.cel_size(event.code).x):
		return
	if sheet.is_persistent(event) and stage != null:
		stage.stamp_cel(sheet, event.code, cel_position)
	else:
		_cels.show(sheet, event.code, cel_position)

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
		_apply_skipped_event(ii)
	event_index = start_index
	if end_frame != NO_END_FRAME:
		_ticks_left = maxi(end_frame - first_frame, 0)

func _apply_skipped_event(skipped_index: int) -> void:
	var event: TlcAnimationEvent = current_track()[skipped_index]
	match event.code:
		AnimationCode.DEFINE_LABEL:
			label = event.offset_x
			label_start_index = skipped_index + 1
		AnimationCode.SET_REPEAT_COUNT:
			repeat_counter = event.offset_x
		AnimationCode.DEFINE_SECOND_LABEL:
			second_label = event.offset_x
			second_label_start_index = skipped_index + 1
		AnimationCode.SET_SECOND_REPEAT_COUNT:
			second_repeat_counter = event.offset_x

func _end() -> void:
	_reset_counters()
	state = ActorState.STOPPED
	_erase_pending = false
	if not keeps_last_frame:
		_clear_cels()
		_deactivate()
	finished.emit()

func _label_jump_target(track: Array, target_label: int, current_index: int) -> int:
	if target_label == label:
		return label_start_index
	var target_index = current_index
	for ii in track.size():
		var event: TlcAnimationEvent = track[ii]
		if event.code == AnimationCode.END:
			break
		if event.code == AnimationCode.DEFINE_LABEL or event.offset_x == target_label:
			target_index = ii
	return target_index

func _switch_track(event: TlcAnimationEvent) -> bool:
	var target_track = -1
	match event.offset_x:
		SwitchMode.RANDOM_TRACK:
			target_track = _random_below(sheet.track_count)
		SwitchMode.FIXED_TRACK:
			target_track = event.offset_y
		SwitchMode.RANDOM_TRACK_IN_RANGE:
			target_track = event.offset_y + _random_below(event.signed_flags())
	return _select_track(target_track)

func _random_below(limit: int) -> int:
	if limit == 0:
		return 0
	var random_value = stage.random.randi() if stage != null else randi()
	return int(random_value & 0x7fff) % limit

func _select_track(new_track_index: int) -> bool:
	if sheet == null or new_track_index < 0 or new_track_index >= sheet.track_count:
		return false
	track_index = new_track_index
	event_index = 0
	return true

func _reset_counters() -> void:
	event_index = 0
	resume_index = 0
	loop_count = 0
	repeat_counter = 0
	second_repeat_counter = 0
	_ticks_left = NO_END_FRAME

func _play_attached_sound() -> void:
	if stage != null and stage.sound_channel != null and attached_sound_key != "":
		stage.sound_channel.play(attached_sound_key, ATTACHED_SOUND_PRIORITY)

func _sound_is_playing() -> bool:
	return stage != null and stage.sound_channel != null and stage.sound_channel.is_playing()

func _activate() -> void:
	if stage != null:
		stage.activate_actor(self)

func _deactivate() -> void:
	if stage != null:
		stage.deactivate_actor(self)

static func _warn_unused_code(code: int) -> void:
	if _warned_codes.has(code):
		return
	_warned_codes[code] = true
	push_warning("TlcActor: animation code " + str(code) + " has no retail uses and is running")
