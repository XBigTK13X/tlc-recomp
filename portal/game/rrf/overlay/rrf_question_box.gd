class_name RrfQuestionBox
extends RrfScreen

signal answered(accepted: bool)

class Choice:
	extends RefCounted

	var spot_name = ""
	var sheet_key = ""
	var region = Rect2i()
	var keys: Array = []
	var accepted = false
	var actor: TlcActor = null

const YES_SPOT = "yes"
const NO_SPOT = "no"
const OK_SPOT = "ok"
const LEFT_TIMER = "left_figure"
const RIGHT_TIMER = "right_figure"
const PRESS_BUTTONS = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
const FIRST_PRINTABLE = 0x20

var box_sheet = ""
var message = ""
var message_rect = Rect2i()
var has_figures = true
var back_accepts = false
var asks_to_leave = false
var choices: Array[Choice] = []
var label: TlcTextBlock = null
var figures: Dictionary = {}
var figure_frames: Dictionary = {}
var answer = false
var is_answered = false
var _sent = false
var _wait_ticks = 0
var _click_handle = TlcSoundPool.NO_HANDLE
var _former_cursor = ""
var _pool: TlcSoundPool = null

static func yes_no() -> RrfQuestionBox:
	var box = RrfQuestionBox.new()
	box.box_sheet = RrfAssets.QUESTION_BOX_SHEET
	box.asks_to_leave = true
	box._add_answers()
	return box

static func remove_name(question: String, player_name: String) -> RrfQuestionBox:
	var box = RrfQuestionBox.new()
	box.box_sheet = RrfAssets.REMOVE_NAME_BOX_SHEET
	box.message = question.replace("%s", player_name)
	box.message_rect = RrfAssets.REMOVE_NAME_TEXT_RECT
	box._add_answers()
	return box

static func roster_full(notice: String) -> RrfQuestionBox:
	var box = RrfQuestionBox.new()
	box.box_sheet = RrfAssets.ROSTER_FULL_BOX_SHEET
	box.message = notice
	box.message_rect = RrfAssets.ROSTER_FULL_TEXT_RECT
	box.has_figures = false
	box.back_accepts = true
	box._add_choice(OK_SPOT, RrfAssets.ROSTER_FULL_BUTTON_SHEET, RrfAssets.ROSTER_FULL_BUTTON_REGION, [KEY_O, KEY_ENTER, KEY_KP_ENTER], true)
	return box

func enter() -> void:
	freezes_screens_below = true
	_former_cursor = module.cursors.current_name
	set_cursor(RrfAssets.CursorNumber.ARROW)
	_pool = module.host.use_sound_pool()
	_pool.priority_interrupts = true
	_pool.stop_all()
	stop_sound()
	create_still_actor(box_sheet, RrfAssets.QUESTION_BOX_LAYER, Vector2i.ZERO).show_frame(0, 0)
	for choice in choices:
		choice.actor = create_placed_actor(choice.sheet_key, RrfAssets.QUESTION_BUTTON_LAYER, Vector2i.ZERO)
		choice.actor.show_frame(0, RrfAssets.QuestionButtonFrame.REST)
		hotspots.add_rect(choice.spot_name, choice.region)
	if has_figures:
		_add_figure(LEFT_TIMER, RrfAssets.QUESTION_LEFT_FIGURE_SHEET, RrfAssets.QUESTION_LEFT_FIGURE_MILLISECONDS)
		_add_figure(RIGHT_TIMER, RrfAssets.QUESTION_RIGHT_FIGURE_SHEET, RrfAssets.QUESTION_RIGHT_FIGURE_MILLISECONDS)
	if message != "":
		_add_message()
	_show_pointed_choice()

func exit() -> void:
	_pool.stop_all()
	if _former_cursor != "":
		module.cursors.set_cursor(_former_cursor)

func handle_back() -> void:
	if is_answered:
		_send()
	else:
		_answer(back_accepts)

func on_tick() -> void:
	super()
	if not is_answered or _sent:
		return
	_wait_ticks += 1
	if not _pool.is_active(_click_handle) or _wait_ticks >= RrfAssets.QUESTION_CLOSE_MILLISECONDS / TICK_MILLISECONDS:
		_send()

func on_pointer(event: InputEventMouse) -> bool:
	pointer_position = Vector2i(event.position)
	refresh_cursor()
	var button = event as InputEventMouseButton
	var pressed = button != null and button.pressed and PRESS_BUTTONS.has(button.button_index)
	if is_answered:
		if pressed:
			_send()
		return true
	_show_pointed_choice()
	if pressed:
		for choice in choices:
			if choice.region.has_point(pointer_position):
				_answer(choice.accepted)
				break
	return true

func on_key_event(event: InputEventKey) -> bool:
	if event.echo:
		return true
	if is_answered:
		var printable = event.unicode >= FIRST_PRINTABLE or (event.keycode >= KEY_SPACE and event.keycode <= KEY_ASCIITILDE)
		if printable or event.keycode == KEY_ESCAPE:
			_send()
		return true
	if event.keycode == KEY_ESCAPE:
		handle_back()
		return true
	var character = String.chr(event.unicode).to_upper() if event.unicode > 0 else ""
	for choice in choices:
		if choice.keys.has(event.keycode) or choice.keys.any(func(key): return character == String.chr(key)):
			_show_keyed(choice)
			_answer(choice.accepted)
			break
	return true

func choice_named(spot_name: String) -> Choice:
	for choice in choices:
		if choice.spot_name == spot_name:
			return choice
	return null

func _add_answers() -> void:
	_add_choice(YES_SPOT, RrfAssets.QUESTION_LEFT_BUTTON_SHEET, RrfAssets.QUESTION_LEFT_REGION, [KEY_Y], true)
	_add_choice(NO_SPOT, RrfAssets.QUESTION_RIGHT_BUTTON_SHEET, RrfAssets.QUESTION_RIGHT_REGION, [KEY_N], false)

func _add_choice(spot_name: String, sheet_key: String, region: Rect2i, keys: Array, accepted: bool) -> void:
	var choice = Choice.new()
	choice.spot_name = spot_name
	choice.sheet_key = sheet_key
	choice.region = region
	choice.keys = keys
	choice.accepted = accepted
	choices.append(choice)

func _add_figure(timer_name: String, sheet_key: String, milliseconds: int) -> void:
	figures[timer_name] = create_placed_actor(sheet_key, RrfAssets.QUESTION_FIGURE_LAYER, Vector2i.ZERO)
	figure_frames[timer_name] = 0
	figures[timer_name].show_frame(0, 0)
	start_repeating(timer_name, milliseconds, _step_figure.bind(timer_name))

func _step_figure(timer_name: String) -> void:
	figure_frames[timer_name] = (figure_frames[timer_name] + 1) % RrfAssets.QUESTION_FIGURE_FRAMES
	figures[timer_name].show_frame(0, figure_frames[timer_name])

func _add_message() -> void:
	var font = stage.pack.font(RrfAssets.NOTICE_FONT)
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run(message, RrfAssets.QUESTION_TEXT_INK, false, true)]
	label = TlcTextBlock.create(font, runs, message_rect.size.x, message_rect.position, 0)
	label.place(message_rect.position + Vector2i(0, (message_rect.size.y - label.text_size().y) / 2))
	add_widget(label)

func _show_pointed_choice() -> void:
	for choice in choices:
		var is_pointed = choice.region.has_point(pointer_position)
		choice.actor.show_frame(0, RrfAssets.QuestionButtonFrame.PRESSED if is_pointed else RrfAssets.QuestionButtonFrame.REST)

func _show_keyed(keyed: Choice) -> void:
	for choice in choices:
		choice.actor.show_frame(0, RrfAssets.QuestionButtonFrame.PRESSED)
		choice.actor.visible = choice == keyed

func _answer(accepted: bool) -> void:
	answer = accepted
	is_answered = true
	stop_repeating(LEFT_TIMER)
	stop_repeating(RIGHT_TIMER)
	_click_handle = _pool.play(RrfAssets.QUESTION_CLICK_SOUND, TlcSoundChannel.Category.EFFECT, 0.0, false, RrfAssets.QUESTION_CLICK_PRIORITY)

func _send() -> void:
	if _sent:
		return
	_sent = true
	answered.emit(answer)
