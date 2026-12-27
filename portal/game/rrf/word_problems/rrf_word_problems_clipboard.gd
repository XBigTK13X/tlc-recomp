class_name RrfWordProblemsClipboard
extends RefCounted

const FIRST_TRACK = 0
const HIDDEN = -1
const REST_FRAME = 0
const PRESSED_FRAME = 1
const QUESTION_FRAME = 10
const PLUS_FRAME = 0
const MINUS_FRAME = 1
const DIGITS_PER_NUMBER = 2
const NUMBER_COUNT = 4
const ANSWER_SLOT = 3
const THREE_AMOUNTS = 3
const BUTTON_TICKS = 2
const TEN = 10
const FIELD_TWO_PLACES = "two_places"
const FIELD_THREE_PLACES = "three_places"
const FIELD_ANSWER_PLACE = "answer_place"

var sheet_actor: TlcActor = null
var offset = 0
var sheet_key = ""
var sign_actor: TlcActor = null
var sign_frame = HIDDEN
var buttons: Dictionary = {}
var button_frames: Dictionary = {}
var digits: Array[TlcActor] = []
var digit_sheets: Array[String] = []
var digit_frames: Array[int] = []
var _sheets: Dictionary = {}
var _pressed: Dictionary = {}
var _problem: RrfWordProblemsProblem = null
var _screen: RrfScreen = null
var _table: Dictionary = {}

static func create(screen: RrfScreen, table: Dictionary) -> RrfWordProblemsClipboard:
	var clipboard = RrfWordProblemsClipboard.new()
	clipboard._screen = screen
	clipboard._table = table
	clipboard._build()
	return clipboard

func set_problem(problem: RrfWordProblemsProblem) -> void:
	_problem = problem
	var is_three = problem.amounts.size() == THREE_AMOUNTS
	_show_sheet(RrfAssets.WORD_PROBLEMS_THREE_SHEET if is_three else RrfAssets.WORD_PROBLEMS_TWO_SHEET)
	sign_frame = HIDDEN if is_three else (MINUS_FRAME if problem.takes_away else PLUS_FRAME)
	sign_actor.show_frame(FIRST_TRACK, sign_frame)
	hide_digits()

func amount_place(amount_index: int) -> int:
	var field = FIELD_THREE_PLACES if _problem.amounts.size() == THREE_AMOUNTS else FIELD_TWO_PLACES
	return int(_table[field][amount_index])

func show_amount(amount_index: int) -> void:
	_show_number(amount_index, _problem.amounts[amount_index], _problem.colors[amount_index], amount_place(amount_index))

func show_answer(value: int) -> void:
	_show_number(ANSWER_SLOT, value, _problem.answer_color, int(_table[FIELD_ANSWER_PLACE]))

func slide_down(play_sound: Callable) -> RrfQueueAction:
	var begin = func():
		hide_digits()
		play_sound.call(RrfAssets.WORD_PROBLEMS_CLIPBOARD_DOWN_SOUND)
	return RrfQueueAction.counted(RrfAssets.WORD_PROBLEMS_SHEET_STEPS, begin, _step_slide.bind(RrfAssets.WORD_PROBLEMS_SHEET_STEP))

func slide_up(play_sound: Callable) -> RrfQueueAction:
	var begin = play_sound.bind(RrfAssets.WORD_PROBLEMS_CLIPBOARD_UP_SOUND)
	return RrfQueueAction.counted(RrfAssets.WORD_PROBLEMS_SHEET_STEPS, begin, _step_slide.bind(-RrfAssets.WORD_PROBLEMS_SHEET_STEP))

func hide_digits() -> void:
	for ii in digits.size():
		_show_digit(ii, "", HIDDEN, Vector2i.ZERO)

func press(spot: String) -> void:
	if _pressed.has(spot):
		return
	_pressed[spot] = BUTTON_TICKS
	_show_button(spot, PRESSED_FRAME)

func tick() -> void:
	for spot in _pressed.keys():
		if _pressed[spot] > 0:
			_pressed[spot] -= 1
		if _pressed[spot] == 0:
			_pressed.erase(spot)
			_show_button(spot, REST_FRAME)

func _step_slide(_step: int, distance: int) -> void:
	offset += distance
	for actor in [sheet_actor, sign_actor] + buttons.values():
		actor.base_position = Vector2i(0, offset)

func _show_number(slot: int, value: int, color: int, center: int) -> void:
	var key: String = RrfAssets.WORD_PROBLEMS_DIGIT_SHEETS[color]
	var frames: Array[int] = [QUESTION_FRAME]
	if value >= TEN:
		frames.assign([value / TEN, value % TEN])
	elif value > 0:
		frames.assign([value])
	var sizes: Array = frames.map(func(frame): return _digit_size(key, frame))
	var total = 0
	for size in sizes:
		total += size.x
	var left = center - total / 2
	for ii in DIGITS_PER_NUMBER:
		var digit = slot * DIGITS_PER_NUMBER + ii
		if ii >= frames.size():
			_show_digit(digit, "", HIDDEN, Vector2i.ZERO)
			continue
		_show_digit(digit, key, frames[ii], Vector2i(left, RrfAssets.WORD_PROBLEMS_DIGIT_Y - sizes[ii].y / 2))
		left += sizes[ii].x + 1

func _digit_size(key: String, frame: int) -> Vector2i:
	var sheet: TlcAnimationSheet = _sheets[key]
	return sheet.cel_size(sheet.frame_front_cel(FIRST_TRACK, frame).code)

func _show_digit(digit: int, key: String, frame: int, position: Vector2i) -> void:
	digit_sheets[digit] = key
	digit_frames[digit] = frame
	var actor = digits[digit]
	if key != "":
		actor.load_sheet(_sheets[key])
		actor.base_position = position
	actor.show_frame(FIRST_TRACK, frame)

func _show_sheet(key: String) -> void:
	sheet_key = key
	sheet_actor.load_sheet(_sheets[key])
	sheet_actor.show_frame(FIRST_TRACK, REST_FRAME)

func _show_button(spot: String, frame: int) -> void:
	button_frames[spot] = frame
	buttons[spot].show_frame(FIRST_TRACK, frame)

func _build() -> void:
	for key in RrfAssets.WORD_PROBLEMS_DIGIT_SHEETS + [RrfAssets.WORD_PROBLEMS_TWO_SHEET, RrfAssets.WORD_PROBLEMS_THREE_SHEET]:
		_sheets[key] = _screen.stage.pack.sheet(key)
	sheet_actor = _screen.create_actor(RrfAssets.WORD_PROBLEMS_TWO_SHEET, RrfAssets.WORD_PROBLEMS_SHEET_LAYER)
	_show_sheet(RrfAssets.WORD_PROBLEMS_TWO_SHEET)
	sign_actor = _screen.create_actor(RrfAssets.WORD_PROBLEMS_SIGN_SHEET, RrfAssets.WORD_PROBLEMS_DIGIT_LAYER)
	sign_actor.show_frame(FIRST_TRACK, HIDDEN)
	for ii in NUMBER_COUNT * DIGITS_PER_NUMBER:
		digits.append(_screen.create_actor(RrfAssets.WORD_PROBLEMS_DIGIT_SHEETS[0], RrfAssets.WORD_PROBLEMS_DIGIT_LAYER))
	digit_sheets.resize(digits.size())
	digit_frames.resize(digits.size())
	digit_frames.fill(HIDDEN)
	var sheets = {"done": RrfAssets.WORD_PROBLEMS_DONE_SHEET, "down": RrfAssets.WORD_PROBLEMS_DOWN_SHEET, "up": RrfAssets.WORD_PROBLEMS_UP_SHEET}
	for spot in sheets:
		buttons[spot] = _screen.create_actor(sheets[spot], RrfAssets.WORD_PROBLEMS_BUTTON_LAYER)
		_show_button(spot, REST_FRAME)
