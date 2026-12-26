class_name TlcActorStepper
extends RefCounted

const UNUSED_RETAIL_CODES = [
	TlcActor.AnimationCode.RESUME_LINKED, TlcActor.AnimationCode.HIDE_LINKED, TlcActor.AnimationCode.NO_OPERATION, TlcActor.AnimationCode.RESET_LINKED,
	TlcActor.AnimationCode.MOVE_LINKED, TlcActor.AnimationCode.SET_FLAG,
]

static var _warned_codes: Dictionary = {}

static func step(actor: TlcActor) -> void:
	if actor.sheet == null or actor.state == TlcActor.ActorState.STOPPED or actor.frozen:
		return
	if actor._ticks_left == 0:
		actor._end()
		return
	var track = actor.current_track()
	var composite_count = 1
	var rewind_index = actor.event_index
	var index = actor.event_index
	var commands_run = 0
	var draws_cel = true
	var picture_serial = actor.picture_serial
	while true:
		commands_run += 1
		if commands_run > TlcActor.MAX_COMMANDS_PER_TICK:
			push_error("TlcActor: more than " + str(TlcActor.MAX_COMMANDS_PER_TICK) + " commands in one tick in sheet " + actor.sheet.key + " track " + str(actor.track_index))
			actor.stop()
			return
		if index < 0 or index >= track.size():
			push_error("TlcActor: event " + str(index) + " is outside sheet " + actor.sheet.key + " track " + str(actor.track_index))
			actor.stop()
			return
		var event: TlcAnimationEvent = track[index]
		if event.is_cel():
			break
		if event.code in UNUSED_RETAIL_CODES:
			_warn_unused_code(event.code)
		match event.code:
			TlcActor.AnimationCode.END, TlcActor.AnimationCode.LOOP:
				if event.code == TlcActor.AnimationCode.END and actor.runs_left == 0:
					actor._end()
					return
				if actor.runs_left == 1:
					var last_cel_index = _last_cel_before(track, index)
					if last_cel_index < 0:
						actor._end()
						return
					_hold_after_last_run(actor, track, last_cel_index, picture_serial)
					return
				actor.runs_left = maxi(actor.runs_left - 1, 0)
				actor.loop_count += 1
				index = 0
				actor.looped.emit()
			TlcActor.AnimationCode.SET_COMPOSITE_COUNT:
				composite_count = event.offset_x
				index += 1
			TlcActor.AnimationCode.HOLD:
				if actor.runs_left == 0:
					if actor.state != TlcActor.ActorState.HELD:
						actor.state = TlcActor.ActorState.HELD
						actor.held.emit()
					rewind_index = index
				index += 1
			TlcActor.AnimationCode.JUMP_TO_LABEL:
				index = _label_jump_target(actor, track, event.offset_x, index)
			TlcActor.AnimationCode.SET_BASE_POSITION:
				if event.offset_x >= 0:
					actor.base_position.x = event.offset_x
				if event.offset_y >= 0:
					actor.base_position.y = event.offset_y
				index += 1
			TlcActor.AnimationCode.DEFINE_LABEL:
				actor.label = event.offset_x
				actor.label_start_index = index + 1
				index += 1
			TlcActor.AnimationCode.ADD_BASE_X:
				actor.base_position.x += event.offset_x
				index += 1
			TlcActor.AnimationCode.ADD_BASE_Y:
				actor.base_position.y += event.offset_x
				index += 1
			TlcActor.AnimationCode.SWITCH_TRACK:
				if event.offset_x == TlcActor.SwitchMode.NO_SWITCH:
					index += 1
				elif _switch_track(actor, event):
					track = actor.current_track()
					composite_count = 1
					index = 0
					rewind_index = 0
			TlcActor.AnimationCode.PLAY_ATTACHED_SOUND:
				if actor.state == TlcActor.ActorState.PLAYING:
					_play_attached_sound(actor)
					actor.reset_when_sound_idle = event.offset_x != 0
				index += 1
			TlcActor.AnimationCode.YIELD_TICK:
				index += 1
				draws_cel = false
				break
			TlcActor.AnimationCode.RESUME_LINKED:
				if actor.linked_actor != null:
					actor.linked_actor.resume()
				index += 1
			TlcActor.AnimationCode.HIDE_LINKED:
				if actor.linked_actor != null:
					actor.linked_actor.hide_actor()
				index += 1
			TlcActor.AnimationCode.NO_OPERATION:
				index += 1
			TlcActor.AnimationCode.RESET_LINKED:
				if actor.linked_actor != null:
					actor.linked_actor.reset()
				index += 1
			TlcActor.AnimationCode.MOVE_LINKED:
				if actor.linked_actor != null:
					actor.linked_actor.base_position = actor.base_position + Vector2i(event.offset_x, event.offset_y)
					if actor.linked_actor.state != TlcActor.ActorState.PLAYING:
						actor.linked_actor._erase_pending = true
				index += 1
			TlcActor.AnimationCode.SET_FLAG:
				actor.actor_flag = TlcActor.FLAG_SET_BY_OPCODE
				index += 1
			TlcActor.AnimationCode.SET_REPEAT_COUNT:
				actor.repeat_counter = event.offset_x
				index += 1
			TlcActor.AnimationCode.REPEAT:
				actor.repeat_counter -= 1
				index = index + 1 if actor.repeat_counter == 0 else actor.label_start_index
			TlcActor.AnimationCode.DEFINE_SECOND_LABEL:
				actor.second_label = event.offset_x
				actor.second_label_start_index = index + 1
				index += 1
			TlcActor.AnimationCode.SET_SECOND_REPEAT_COUNT:
				actor.second_repeat_counter = event.offset_x
				index += 1
			TlcActor.AnimationCode.REPEAT_SECOND:
				actor.second_repeat_counter -= 1
				index = index + 1 if actor.second_repeat_counter == 0 else actor.second_label_start_index
			TlcActor.AnimationCode.STOP_SOUND:
				if actor.stage != null and actor.stage.sound_channel != null:
					actor.stage.sound_channel.stop()
				index += 1
			_:
				if event.code <= TlcActor.SCREEN_CALLBACK_THRESHOLD:
					actor.screen_callback.emit(event.code, event)
				else:
					push_error("TlcActor: unknown animation code " + str(event.code) + " in sheet " + actor.sheet.key + " track " + str(actor.track_index))
				index += 1
		if _was_interrupted(actor, picture_serial):
			return
	if draws_cel:
		var first_index = index
		index = _draw_cels(actor, track, first_index, composite_count, picture_serial)
		if _was_interrupted(actor, picture_serial):
			return
		actor.held_cel_index = first_index
	elif actor.keeps_last_frame and actor.steps_on_ticks():
		actor._clear_cels()
	if actor._ticks_left > 0:
		actor._ticks_left -= 1
	_finish_tick(actor, index, rewind_index)

static func _finish_tick(actor: TlcActor, index: int, rewind_index: int) -> void:
	actor.event_index = index
	if actor.state == TlcActor.ActorState.IDLE or actor.state == TlcActor.ActorState.HELD:
		actor.resume_index = index
		actor.event_index = rewind_index
	if actor.reset_when_sound_idle and not _sound_is_playing(actor):
		actor.reset()

static func _was_interrupted(actor: TlcActor, picture_serial: int) -> bool:
	return actor.picture_serial != picture_serial and not actor.steps_on_ticks()

static func _last_cel_before(track: Array, command_index: int) -> int:
	for ii in range(command_index - 1, -1, -1):
		if track[ii].is_cel():
			return ii
	return -1

static func _hold_after_last_run(actor: TlcActor, track: Array, last_cel_index: int, picture_serial: int) -> void:
	actor.runs_left = 0
	actor.state = TlcActor.ActorState.HELD
	actor.event_index = last_cel_index
	actor.resume_index = last_cel_index + 1
	actor.held_cel_index = last_cel_index
	if actor.steps_on_ticks():
		_draw_cels(actor, track, last_cel_index, 1, picture_serial)
	actor.held.emit()

static func _draw_cels(actor: TlcActor, track: Array, first_index: int, composite_count: int, picture_serial: int) -> int:
	if actor.state != TlcActor.ActorState.HELD or not actor.repeats_held_cel:
		actor.cel_drawing.emit(first_index)
		if _was_interrupted(actor, picture_serial):
			return first_index
	actor._clear_cels()
	actor._erase_pending = actor.steps_on_ticks() and actor.state == TlcActor.ActorState.PLAYING and not actor.keeps_last_frame
	var index = first_index
	for composite_index in composite_count:
		if index >= track.size():
			break
		actor._place_cel(track[index])
		index += 1
	return index

static func apply_skipped_event(actor: TlcActor, skipped_index: int) -> void:
	var event: TlcAnimationEvent = actor.current_track()[skipped_index]
	match event.code:
		TlcActor.AnimationCode.DEFINE_LABEL:
			actor.label = event.offset_x
			actor.label_start_index = skipped_index + 1
		TlcActor.AnimationCode.SET_REPEAT_COUNT:
			actor.repeat_counter = event.offset_x
		TlcActor.AnimationCode.DEFINE_SECOND_LABEL:
			actor.second_label = event.offset_x
			actor.second_label_start_index = skipped_index + 1
		TlcActor.AnimationCode.SET_SECOND_REPEAT_COUNT:
			actor.second_repeat_counter = event.offset_x

static func _label_jump_target(actor: TlcActor, track: Array, target_label: int, current_index: int) -> int:
	if target_label == actor.label:
		return actor.label_start_index
	var target_index = current_index
	for ii in track.size():
		var event: TlcAnimationEvent = track[ii]
		if event.code == TlcActor.AnimationCode.END:
			break
		if event.code == TlcActor.AnimationCode.DEFINE_LABEL or event.offset_x == target_label:
			target_index = ii
	return target_index

static func _switch_track(actor: TlcActor, event: TlcAnimationEvent) -> bool:
	var target_track = -1
	match event.offset_x:
		TlcActor.SwitchMode.RANDOM_TRACK:
			target_track = _random_below(actor, actor.sheet.track_count)
		TlcActor.SwitchMode.FIXED_TRACK:
			target_track = event.offset_y
		TlcActor.SwitchMode.RANDOM_TRACK_IN_RANGE:
			target_track = event.offset_y + _random_below(actor, event.signed_flags())
	return actor._select_track(target_track)

static func _random_below(actor: TlcActor, limit: int) -> int:
	if limit == 0:
		return 0
	var random_value = actor.stage.random.randi() if actor.stage != null else randi()
	return int(random_value & 0x7fff) % limit

static func _play_attached_sound(actor: TlcActor) -> void:
	if actor.stage != null and actor.stage.sound_channel != null and actor.attached_sound_key != "":
		actor.stage.sound_channel.play(actor.attached_sound_key, TlcActor.ATTACHED_SOUND_PRIORITY)

static func _sound_is_playing(actor: TlcActor) -> bool:
	return actor.stage != null and actor.stage.sound_channel != null and actor.stage.sound_channel.is_playing()

static func _warn_unused_code(code: int) -> void:
	if _warned_codes.has(code):
		return
	_warned_codes[code] = true
	push_warning("TlcActor: animation code " + str(code) + " has no retail uses and is running")
