class_name RrfPicturePaintingScreen
extends RrfScreen

enum State { GREETING, WAITING, SPEAKING, CHANGING, FAREWELL, PARTING, LEAVING }

const ACTIVITY = "picture_painting"
const PLACE_SCREEN = "studio"
const OPTIONS_SCREEN = "options"
const PICTURE_SCREEN = "progress_picture"
const PRESS_BUTTONS = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
const EFFECT_PRIORITY = 5
const FIRST_PRINTABLE = 0x20
const CHATTER_TICKS = 15
const PARTING_POSE = 0

var state = State.WAITING
var rules: RrfPicturePaintingRules = null
var speeches: RrfPicturePaintingSpeeches = null
var board: RrfPicturePaintingBoard = null
var canvas: RrfPicturePaintingCanvas = null
var hand: RrfPicturePaintingHand = null
var talk: RrfPicturePaintingTalk = null
var reward: RrfPicturePaintingReward = null
var effects: Array[String] = []
var is_first_greeting = false
var _chatter_ticks = 0
var _table: Dictionary = {}
var _pool: TlcSoundPool = null
var _brush_handle = TlcSoundPool.NO_HANDLE
var _rub_handle = TlcSoundPool.NO_HANDLE

func enter() -> void:
	show_scene(RrfAssets.PICTURE_PAINTING_PALETTE, RrfAssets.PICTURE_PAINTING_BACKGROUND)
	_table = words().table(RrfAssets.TABLE_PICTURE_PAINTING)
	module.host.sound.stop()
	_pool = module.host.use_sound_pool()
	_pool.stop_all()
	_pool.set_voice_count(RrfAssets.HUB_VOICE_COUNT)
	_pool.priority_interrupts = true
	rules = RrfPicturePaintingRules.create(module.random_pick, module.saw_empty_painting)
	_open_slot(module.painting_slot)
	speeches = RrfPicturePaintingSpeeches.create(_table, module.random_pick)
	board = RrfPicturePaintingBoard.create(self, rules)
	board.add_regions(hotspots)
	board.show_all()
	canvas = RrfPicturePaintingCanvas.create(self, rules)
	canvas.load_picture(session().painting(rules.slot()))
	hand = RrfPicturePaintingHand.create(self, rules, canvas)
	var shows = RrfPicturePaintingShows.create(board, _table, _play_effect)
	talk = RrfPicturePaintingTalk.create(self, _pool, str(_table["rest_track"]), shows)
	reward = RrfPicturePaintingReward.create(self, ACTIVITY, rules, canvas)
	module.cursors.show_cursor()
	restart_idle()
	_greet()
	refresh_cursor()

func exit() -> void:
	talk.clear()
	hand.drop()
	canvas.release()
	_pool.stop_all()

func on_tick() -> void:
	if state == State.PARTING:
		_depart()
	if state == State.LEAVING:
		return
	super()
	canvas.tick()
	board.step_arrows()
	talk.tick()
	if not talk.is_speaking():
		_finish_speech()
	_step_chatter()

func on_idle() -> void:
	if state == State.WAITING:
		talk.say(speeches.idle())

func plays_hour_on_leaving() -> bool:
	return true

func set_frozen(frozen: bool) -> void:
	super(frozen)
	if canvas == null or state == State.LEAVING:
		return
	if frozen:
		_end_stroke()
		_stop_rub()
		talk.suspend()
		hand.set_shown(false)
		if state != State.CHANGING:
			module.cursors.show_cursor()
	else:
		hand.refresh(pointer_position)

func resumed_from_overlay() -> void:
	restart_idle()
	_light_slot()
	refresh_cursor()

func picture_closed() -> void:
	resumed_from_overlay()

func cursor_at(point: Vector2i) -> int:
	if state != State.WAITING:
		return RrfAssets.CursorNumber.ARROW
	return board.cursor_of(hotspots.spot_at(Vector2(point)))

func is_waiting() -> bool:
	return state == State.WAITING

func on_pointer(event: InputEventMouse) -> bool:
	super(event)
	if state == State.LEAVING:
		return true
	var button = event as InputEventMouseButton
	if button == null:
		_move(event)
	elif not button.pressed:
		if button.button_index == MOUSE_BUTTON_LEFT:
			_end_stroke()
		return true
	elif PRESS_BUTTONS.has(button.button_index):
		_press(button.button_index)
	if state != State.LEAVING:
		hand.carry_to(pointer_position)
		refresh_cursor()
	return true

func can_toggle_options() -> bool:
	return super() and (state == State.WAITING or state == State.SPEAKING or (state == State.GREETING and not is_first_greeting))

func on_key_event(event: InputEventKey) -> bool:
	restart_idle()
	if event.echo or _ignores_input():
		return true
	if state == State.FAREWELL or state == State.PARTING:
		if event.keycode == KEY_ESCAPE or _is_printable(event) or (event.ctrl_pressed and event.keycode == KEY_P):
			_depart()
		return true
	if event.ctrl_pressed:
		if event.keycode == KEY_P:
			_ask_for_board()
	elif event.keycode == KEY_ESCAPE:
		handle_back()
	elif _is_printable(event):
		_cut()
		refresh_cursor()
	return true

func handle_back() -> void:
	if _ignores_input():
		return
	if state == State.FAREWELL or state == State.PARTING:
		_depart()
		return
	_cut()
	_leave()

func finish_leaving(_quitting: bool) -> void:
	if not session().has_active():
		return
	reward.save_picture()
	reward.count_round()
	session().save()

func _open_slot(slot: int) -> void:
	rules.open_slot(slot, not session().painting(slot).is_empty())
	_remember()

func _remember() -> void:
	module.painting_slot = rules.slot()
	module.saw_empty_painting = rules.saw_empty_slot()

func _ignores_input() -> bool:
	return state == State.LEAVING or state == State.CHANGING or (state == State.GREETING and is_first_greeting)

func _is_printable(event: InputEventKey) -> bool:
	return event.unicode >= FIRST_PRINTABLE or (event.keycode >= KEY_SPACE and event.keycode <= KEY_ASCIITILDE)

func _greet() -> void:
	state = State.GREETING
	is_first_greeting = session().has_active() and session().is_first_visit(ACTIVITY)
	talk.say(speeches.greeting(is_first_greeting))

func _end_greeting() -> void:
	is_first_greeting = false
	session().clear_first_visit(ACTIVITY)
	_wait()

func _finish_speech() -> void:
	match state:
		State.GREETING:
			_end_greeting()
		State.SPEAKING:
			_wait()
		State.FAREWELL:
			state = State.PARTING
			talk.pierre.rest(PARTING_POSE)

func _step_chatter() -> void:
	if state == State.WAITING and talk.is_speaking():
		_chatter_ticks = CHATTER_TICKS
	elif _chatter_ticks > 0:
		_chatter_ticks -= 1
	elif state == State.WAITING:
		talk.say(speeches.chatter())
		_chatter_ticks = CHATTER_TICKS

func _move(event: InputEventMouse) -> void:
	_light_slot()
	if not canvas.is_stroking:
		return
	if event.button_mask & MOUSE_BUTTON_MASK_LEFT == 0:
		_end_stroke()
		return
	canvas.stroke_to(pointer_position)
	if rules.held() == RrfPicturePaintingRules.ERASER:
		_play_rub(rules.rub(pointer_position.x))

func _light_slot() -> void:
	if state == State.WAITING:
		board.light(RrfPicturePaintingBoard.number_of(hotspots.spot_at(Vector2(pointer_position)), RrfPicturePaintingBoard.SLOT_SPOT))

func _press(button_index: MouseButton) -> void:
	if state == State.FAREWELL or state == State.PARTING:
		_depart()
		return
	if _ignores_input():
		return
	_end_stroke()
	_cut()
	var spot = hotspots.spot_at(Vector2(pointer_position))
	if spot == RrfPicturePaintingBoard.EXIT_SPOT:
		_leave()
		return
	if spot == RrfPicturePaintingBoard.CANVAS_SPOT:
		_use_canvas(button_index == MOUSE_BUTTON_LEFT)
	else:
		_act(spot)

func _act(spot: String) -> void:
	var tool_number = RrfPicturePaintingBoard.number_of(spot, RrfPicturePaintingBoard.TOOL_SPOT)
	var color = RrfPicturePaintingBoard.number_of(spot, RrfPicturePaintingBoard.COLOR_SPOT)
	var slot = RrfPicturePaintingBoard.number_of(spot, RrfPicturePaintingBoard.SLOT_SPOT)
	var arrow = RrfPicturePaintingBoard.number_of(spot, RrfPicturePaintingBoard.ARROW_SPOT)
	if tool_number >= 0:
		_hold(tool_number)
	elif color >= 0:
		_choose_color(color)
	elif slot >= 0:
		_choose_slot(slot)
	elif arrow >= 0:
		if board.press_arrow(arrow):
			_play_effect(str(_table["arrow_sounds"][arrow]))
	elif spot == RrfPicturePaintingBoard.WINDOW_SPOT:
		_hold(RrfPicturePaintingRules.STAMP)
	elif spot == RrfPicturePaintingBoard.RACK_SPOT:
		_put_down(rules.put_back())
	elif spot == RrfPicturePaintingBoard.PIERRE_SPOT:
		state = State.SPEAKING
		talk.say(speeches.help(rules.held() != RrfPicturePaintingRules.NOTHING))
		refresh_cursor()
	elif spot == RrfPicturePaintingBoard.PROGRESS_SPOT:
		module.show_screen(PICTURE_SCREEN)

func _hold(thing: int) -> void:
	var returned = rules.press_holder(thing)
	if returned != RrfPicturePaintingRules.NOTHING:
		_put_down(returned)
		return
	if thing == RrfPicturePaintingRules.STAMP:
		_play_effect(str(_table["stamp_take_sound"]))
	else:
		_play_effect(str(_table["tool_take_sounds"][thing]))
	_show_hand()

func _put_down(returned: int) -> void:
	if returned == RrfPicturePaintingRules.NOTHING:
		return
	if returned == RrfPicturePaintingRules.STAMP:
		_play_effect(str(_table["stamp_put_sound"]))
	else:
		_play_effect(str(_table["tool_put_sounds"][returned]))
	_show_hand()

func _show_hand() -> void:
	board.show_tools()
	hand.refresh(pointer_position)

func _choose_color(color: int) -> void:
	if not rules.choose_color(color):
		return
	_play_effect(str(_table["color_sounds"][color]))
	board.show_colors()
	hand.refresh(pointer_position)

func _choose_slot(slot: int) -> void:
	if slot == rules.slot():
		_name_slot(slot, false)
		return
	reward.save_picture()
	if not reward.count_round():
		_open_other_slot(slot, false)
		return
	state = State.CHANGING
	module.play_hour_movie(_open_other_slot.bind(slot, true))

func _open_other_slot(slot: int, counted: bool) -> void:
	_change_slot(slot)
	if counted:
		talk.say_sounds(reward.completion_sounds())
	_name_slot(slot, true)

func _name_slot(slot: int, is_new: bool) -> void:
	state = State.SPEAKING
	talk.say(speeches.slot_name(slot, is_new))
	refresh_cursor()

func _change_slot(slot: int) -> void:
	var pixels = session().painting(slot)
	rules.change_slot(slot, not pixels.is_empty())
	_remember()
	canvas.load_picture(pixels)
	board.show_mark()
	board.light(RrfPicturePaintingBoard.NO_SLOT)

func _use_canvas(is_held: bool) -> void:
	if not rules.use_on_canvas():
		return
	var held = rules.held()
	if held == RrfPicturePaintingRules.STAMP:
		canvas.print_stamp(hand.corner(pointer_position))
		_put_down(rules.put_back())
	elif held == RrfPicturePaintingRules.BUCKET:
		canvas.start_fill(pointer_position)
		_play_effect(str(_table["fill_sound"]))
	elif held == RrfPicturePaintingRules.ERASER:
		var direction = rules.begin_rub(pointer_position.x)
		if is_held:
			canvas.begin_stroke(pointer_position)
			_play_rub(direction)
	else:
		_brush_handle = _play_effect(str(_table["brush_sounds"][held]))
		if is_held:
			canvas.begin_stroke(pointer_position)

func _end_stroke() -> void:
	canvas.end_stroke()
	if _brush_handle != TlcSoundPool.NO_HANDLE:
		_pool.stop(_brush_handle)
		_brush_handle = TlcSoundPool.NO_HANDLE

func _play_rub(direction: int) -> void:
	if direction == RrfPicturePaintingRules.NOTHING:
		return
	if _rub_handle != TlcSoundPool.NO_HANDLE:
		_pool.stop(_rub_handle)
	_rub_handle = _play_effect(str(_table["erase_sounds"][direction]))

func _stop_rub() -> void:
	if _rub_handle != TlcSoundPool.NO_HANDLE:
		_pool.stop(_rub_handle)
		_rub_handle = TlcSoundPool.NO_HANDLE

func _play_effect(sound_key: String) -> int:
	effects.append(sound_key)
	return _pool.play(sound_key, TlcSoundChannel.Category.EFFECT, 0.0, false, EFFECT_PRIORITY)

func _cut() -> void:
	if state == State.GREETING:
		talk.cut()
		_end_greeting()
	elif state == State.SPEAKING:
		talk.cut()
		_wait()

func _wait() -> void:
	state = State.WAITING
	_light_slot()
	refresh_cursor()

func _ask_for_board() -> void:
	_cut()
	if state == State.WAITING:
		module.cursors.show_cursor()
		module.show_screen(OPTIONS_SCREEN)

func _leave() -> void:
	_end_stroke()
	reward.save_picture()
	state = State.FAREWELL
	talk.say(speeches.farewell(rules.changed_slot(), rules.counts_round(), rules.slot()))
	refresh_cursor()

func _depart() -> void:
	state = State.LEAVING
	talk.clear()
	finish_leaving(false)
	_pool.stop_all()
	hand.drop()
	module.cursors.hide_cursor()
	module.play_hour_movie(func(): module.show_screen(PLACE_SCREEN))
