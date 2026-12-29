class_name RrfBoardMeasureScreen
extends RrfScreen

enum State { ORDERING, WAITING, SPEAKING, BUSY, BUILDING, LEAVING, GREETING }

const ACTIVITY = "board_measure"
const PLACE_SCREEN = "workshop"
const OPTIONS_SCREEN = "options"
const PICTURE_SCREEN = "progress_picture"
const PROGRESS_SPOT = "progress"
const RABBIT_SPOT = "rabbit"
const EXIT_SPOT = "exit"
const BUILDING_SPOT = "building"
const RACK_SPOT = "rack_"
const BLOCK_SPOT = "block_"
const PRESS_BUTTONS = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
const FIRST_PRINTABLE = 0x20
const EFFECT_PRIORITY = 5
const MUSIC_PRIORITY = 6
const MUSIC_SITE = "board_measure_music"

var state = State.ORDERING
var rules: RrfBoardMeasureRules = null
var speeches: RrfBoardMeasureSpeeches = null
var scene: RrfBoardMeasureScene = null
var rack: RrfBoardMeasureRack = null
var hand: RrfBoardMeasureHand = null
var talk: RrfBoardMeasureTalk = null
var reward: RrfBoardMeasureReward = null
var effects: Array[String] = []
var music_key = ""
var music_handle = TlcSoundPool.NO_HANDLE
var _pool: TlcSoundPool = null

func enter() -> void:
	show_scene(RrfAssets.BOARD_MEASURE_PALETTE, RrfAssets.BOARD_MEASURE_BACKGROUND)
	var table = words().table(RrfAssets.TABLE_BOARD_MEASURE)
	_pool = module.host.use_sound_pool()
	_pool.set_voice_count(RrfAssets.HUB_VOICE_COUNT)
	_pool.priority_interrupts = true
	for ii in range(RrfAssets.BOARD_MEASURE_REGIONS.size() - 1, -1, -1):
		hotspots.add_rect(RrfAssets.BOARD_MEASURE_REGIONS[ii].spot, RrfAssets.BOARD_MEASURE_REGIONS[ii].rect)
	rules = RrfBoardMeasureRules.create(table, module.random_pick)
	speeches = RrfBoardMeasureSpeeches.create(table, module.random_pick)
	scene = RrfBoardMeasureScene.create(self, _pool, _project())
	talk = RrfBoardMeasureTalk.create(self, _pool)
	rack = RrfBoardMeasureRack.create(self, rules)
	hand = RrfBoardMeasureHand.create(self, rules, rack)
	reward = RrfBoardMeasureReward.create(self, table, scene, rack, rules, talk, _play_effect, _project)
	talk.add_step = reward.add_step
	_choose_music()
	_start_music()
	module.cursors.show_cursor()
	_deal()
	_greet()

func exit() -> void:
	talk.clear()
	scene.clear()
	_pool.stop_all()

func on_tick() -> void:
	if state == State.LEAVING:
		return
	super()
	scene.tick()
	talk.tick()
	if not talk.is_speaking():
		_finish_speech()

func on_idle() -> void:
	if state == State.WAITING:
		_speak(speeches.idle())

func set_frozen(frozen: bool) -> void:
	super(frozen)
	if frozen and hand != null and state != State.LEAVING:
		RrfBoardMeasureSuspend.suspend(talk, hand, _pool)
		music_handle = TlcSoundPool.NO_HANDLE

func resumed_from_overlay() -> void:
	RrfBoardMeasureSuspend.resume(talk, hand)
	_start_music()
	if hand.is_holding():
		module.cursors.hide_cursor()
	restart_idle()
	refresh_cursor()

func picture_closed() -> void:
	resumed_from_overlay()

func refresh_cursor() -> void:
	super()
	_refresh_wall()

func cursor_at(point: Vector2i) -> int:
	var spot = hotspots.spot_at(Vector2(point))
	if spot == EXIT_SPOT:
		return RrfAssets.CLOCK_EXIT_CURSOR
	if state != State.WAITING or not _is_offered(spot):
		return RrfAssets.CursorNumber.ARROW
	for region in RrfAssets.BOARD_MEASURE_REGIONS:
		if region.spot == spot:
			return region.cursor
	return RrfAssets.CursorNumber.ARROW

func is_waiting() -> bool:
	return state == State.WAITING

func on_pointer(event: InputEventMouse) -> bool:
	super(event)
	if state == State.LEAVING:
		return true
	hand.carry_to(pointer_position)
	var button = event as InputEventMouseButton
	if button == null or not PRESS_BUTTONS.has(button.button_index):
		return true
	var is_touch = button.device == InputEvent.DEVICE_ID_EMULATION
	if not button.pressed:
		if is_touch and hand.is_dragged_to(pointer_position):
			_lift()
		return true
	hand.forget_touch()
	var was_empty = not hand.is_holding()
	_press()
	if is_touch and was_empty and hand.is_holding():
		hand.remember_touch(pointer_position)
	return true

func can_toggle_options() -> bool:
	return super() and (state == State.WAITING or state == State.SPEAKING or (state == State.GREETING and not talk.is_first_greeting))

func on_key_event(event: InputEventKey) -> bool:
	restart_idle()
	if event.echo or state == State.LEAVING:
		return true
	if event.ctrl_pressed:
		if event.keycode == KEY_P:
			_ask_for_board()
	elif event.keycode == KEY_ESCAPE:
		handle_back()
	elif event.unicode >= FIRST_PRINTABLE or (event.keycode >= KEY_SPACE and event.keycode <= KEY_ASCIITILDE):
		_cut()
		refresh_cursor()
	return true

func handle_back() -> void:
	if state != State.LEAVING:
		_leave()

func finish_leaving(_quitting: bool) -> void:
	if session().has_active():
		session().save()

func _project() -> int:
	return RrfBoardMeasureRules.project_for(session().rounds(ACTIVITY), session().finished_projects())

func _deal() -> void:
	rules.deal(session().level(ACTIVITY))
	rack.show_boards(scene.project)

func _greet() -> void:
	state = State.GREETING
	talk.greet(speeches, session().has_active() and session().is_first_visit(ACTIVITY))
	refresh_cursor()

func _end_greeting() -> void:
	session().clear_first_visit(ACTIVITY)
	talk.end_greeting()
	_order()

func _order(completion: Array = []) -> void:
	state = State.ORDERING
	talk.say_sounds(completion)
	talk.say(speeches.order(rules.level(), rules.unit(), rules.whole(), rules.has_half(), rules.is_one()))
	refresh_cursor()

func _wait() -> void:
	state = State.WAITING
	refresh_cursor()

func _finish_speech() -> void:
	match state:
		State.GREETING:
			_end_greeting()
		State.ORDERING, State.SPEAKING, State.BUSY:
			talk.rest()
			_wait()
		State.BUILDING:
			reward.finish(_deal, _after_board)

func _after_board() -> void:
	_start_music()
	_order(RrfHourMovie.completion_sounds(session(), ACTIVITY))

func _press() -> void:
	var spot = hotspots.spot_at(Vector2(pointer_position))
	if spot == EXIT_SPOT:
		_leave()
		return
	_cut()
	if state == State.WAITING:
		_act(spot)
	refresh_cursor()

func _lift() -> void:
	var spot = hotspots.spot_at(Vector2(pointer_position))
	if state != State.WAITING and state != State.SPEAKING:
		return
	if spot == BUILDING_SPOT or spot.begins_with(RACK_SPOT) or spot.begins_with(BLOCK_SPOT):
		_cut()
		_act(spot)
		refresh_cursor()

func _cut() -> void:
	var is_later_greeting = state == State.GREETING and not talk.is_first_greeting
	if not is_later_greeting and state != State.SPEAKING:
		return
	talk.clear()
	talk.rest()
	if is_later_greeting:
		_end_greeting()
	else:
		_wait()

func _ask_for_board() -> void:
	_cut()
	if state == State.WAITING:
		module.cursors.show_cursor()
		module.show_screen(OPTIONS_SCREEN)
	refresh_cursor()

func _act(spot: String) -> void:
	if spot == RABBIT_SPOT:
		_speak(speeches.rabbit_line())
	elif spot == PROGRESS_SPOT:
		module.cursors.show_cursor()
		module.show_screen(PICTURE_SCREEN)
	elif rules.carried_board() != RrfBoardMeasureRules.NOTHING:
		_act_with_board(spot)
	elif spot == BUILDING_SPOT:
		_help()
	elif rules.has_block():
		_act_with_block(spot)
	elif spot.begins_with(BLOCK_SPOT):
		_use_wall(_number_of(spot))
	elif spot.begins_with(RACK_SPOT):
		_take_board(_number_of(spot))

func _act_with_block(spot: String) -> void:
	if spot.begins_with(RACK_SPOT):
		var slot = _number_of(spot)
		if rules.stack(slot):
			_play_effect(RrfAssets.BOARD_MEASURE_STACK_SOUND)
			rack.add_block(slot)
			var due = [RrfBoardMeasureTalk.STACKED_TIP]
			if rules.is_covered(slot):
				due.append(RrfBoardMeasureTalk.COVERED_TIP)
			_explain([], talk.due_tips(speeches, due))
	elif spot.begins_with(BLOCK_SPOT) and rules.put_block_back():
		_play_effect(RrfAssets.BOARD_MEASURE_BLOCK_BACK_SOUND)
		hand.release()

func _act_with_board(spot: String) -> void:
	if spot.begins_with(RACK_SPOT):
		rack.put_back(rules.put_board_back())
		_play_effect(RrfAssets.BOARD_MEASURE_BOARD_DOWN_SOUND)
		hand.release()
	elif spot == BUILDING_SPOT:
		_deliver()

func _use_wall(unit: int) -> void:
	var tips: Array[Dictionary] = []
	if rules.take_block(unit):
		_play_effect(RrfAssets.BOARD_MEASURE_BLOCK_TAKEN_SOUND)
		hand.take(pointer_position)
		tips = talk.due_tips(speeches, [RrfBoardMeasureTalk.TAKEN_TIP])
	if tips.is_empty():
		_speak(speeches.block_name(unit))
	else:
		_explain(speeches.block_name(unit), tips)

func _explain(lead: Array[Dictionary], tips: Array[Dictionary]) -> void:
	if tips.is_empty():
		return
	state = State.BUSY
	talk.say(lead + tips)

func _help() -> void:
	if talk.takes_explanation():
		_speak(speeches.help(rules.level(), rules.was_stacked(), rules.has_block()))
	else:
		_order()

func _take_board(slot: int) -> void:
	if rules.take_board(slot):
		_play_effect(RrfAssets.BOARD_MEASURE_BOARD_TAKEN_SOUND)
		hand.take(pointer_position)

func _deliver() -> void:
	match rules.deliver():
		RrfBoardMeasureRules.Delivery.NOT_MEASURED:
			_speak(speeches.not_measured())
		RrfBoardMeasureRules.Delivery.WRONG:
			_put_down(RrfAssets.BOARD_MEASURE_RACK_LAYER)
			state = State.BUSY
			talk.say(speeches.wrong(rules.is_too_long()))
		RrfBoardMeasureRules.Delivery.RIGHT:
			_put_down(RrfAssets.BOARD_MEASURE_BUILT_LAYER)
			_count_board()
			state = State.BUILDING
			var speech = speeches.praise() + speeches.build()
			if scene.built == RrfBoardMeasureRules.BOARDS_PER_PROJECT:
				speech.append_array(speeches.project_done(scene.project))
			talk.say(speech)

func _put_down(layer: int) -> void:
	rack.deliver(rules.delivered(), layer)
	_play_effect(RrfAssets.BOARD_MEASURE_BOARD_DOWN_SOUND)
	hand.release()

func _count_board() -> void:
	scene.built += 1
	if scene.built == RrfBoardMeasureRules.BOARDS_PER_PROJECT:
		session().finish_project()

func _speak(speech: Array[Dictionary]) -> void:
	state = State.SPEAKING
	talk.say(speech)
	refresh_cursor()

func _is_offered(spot: String) -> bool:
	if spot.begins_with(BLOCK_SPOT):
		return _number_of(spot) == rules.unit()
	if spot.begins_with(RACK_SPOT):
		return not rules.boards()[_number_of(spot)].is_gone
	return true

func _refresh_wall() -> void:
	if scene == null or hand == null:
		return
	var carried_unit = rules.unit() if rules.has_block() else RrfBoardMeasureRules.NOTHING
	var lit_unit = RrfBoardMeasureRules.NOTHING
	if state == State.WAITING and not hand.is_holding() and hotspots.spot_at(Vector2(pointer_position)) == BLOCK_SPOT + str(rules.unit()):
		lit_unit = rules.unit()
	scene.show_wall(carried_unit, lit_unit)

func _number_of(spot: String) -> int:
	return int(spot.get_slice("_", 1))

func _choose_music() -> void:
	var choice = 0
	if pick(MUSIC_SITE, RrfAssets.BOARD_MEASURE_MUSIC.size()) == 0:
		choice = pick(MUSIC_SITE + "_other", RrfAssets.BOARD_MEASURE_MUSIC.size())
	music_key = RrfAssets.BOARD_MEASURE_MUSIC[choice]

func _start_music() -> void:
	if not _pool.is_active(music_handle):
		music_handle = _pool.play(music_key, TlcSoundChannel.Category.EFFECT, 0.0, true, MUSIC_PRIORITY)

func _play_effect(sound_key: String) -> void:
	effects.append(sound_key)
	_pool.play(sound_key, TlcSoundChannel.Category.EFFECT, 0.0, false, EFFECT_PRIORITY)

func _leave() -> void:
	state = State.LEAVING
	talk.clear()
	scene.clear()
	_pool.stop_all()
	hand.drop_block()
	finish_leaving(false)
	module.cursors.hide_cursor()
	module.show_screen(PLACE_SCREEN)
