class_name RrfWeekDaysBoard
extends RefCounted

const NO_DAY = RrfWeekDaysRules.NO_DAY
const FIELD_PLACES = "places"
const FIELD_SPOTS = "waiting_spots"
const FIELD_SHEET = "sheet"
const FIELD_FRAME = "frame"
const FIELD_POSITION = "position"
const TURN_FRAME_COUNT = 5

var actors: Array[TlcActor] = []
var shown: Array[Dictionary] = []
var swimmer = NO_DAY
var _screen: RrfScreen = null
var _rules: RrfWeekDaysRules = null
var _table: Dictionary = {}
var _moves: Dictionary = {}

static func create(screen: RrfScreen, rules: RrfWeekDaysRules, table: Dictionary) -> RrfWeekDaysBoard:
	var board = RrfWeekDaysBoard.new()
	board._screen = screen
	board._rules = rules
	board._table = table
	board._build()
	return board

func place_position(day: int) -> Vector2i:
	return _point(_table[FIELD_PLACES][day])

func spot_position(day: int) -> Vector2i:
	return _point(_table[FIELD_SPOTS][_rules.spot_of(day)])

func hit_box(day: int) -> Rect2i:
	var sheet = _screen.stage.pack.sheet(RrfAssets.WEEK_DAYS_RESTING_SHEETS[day])
	var cel = sheet.frame_front_cel(0, 0)
	return Rect2i(spot_position(day) + Vector2i(cel.offset_x, cel.offset_y), sheet.cel_size(cel.code))

func turtle_at(point: Vector2i) -> int:
	for day in RrfWeekDaysRules.DAY_COUNT:
		if _rules.can_press(day) and hit_box(day).has_point(point):
			return day
	return NO_DAY

func is_moving(day: int) -> bool:
	return _moves.has(day)

func dive(day: int) -> void:
	_start(day, _sheet_steps(RrfAssets.WEEK_DAYS_DIVING_SHEETS[day], spot_position(day)))

func rise(day: int) -> void:
	var steps = _sheet_steps(RrfAssets.WEEK_DAYS_RISING_SHEETS[day], spot_position(day))
	steps.append(_step(RrfAssets.WEEK_DAYS_RESTING_SHEETS[day], 0, spot_position(day)))
	_start(day, steps)

func swim(day: int) -> void:
	var swimming: String = RrfAssets.WEEK_DAYS_SWIMMING_SHEETS[day]
	var resting: String = RrfAssets.WEEK_DAYS_RESTING_SHEETS[day]
	var start = spot_position(day)
	var goal = place_position(day)
	var steps: Array = []
	for frame in TURN_FRAME_COUNT:
		steps.append(_step(swimming, frame, start))
	for swim_step in RrfWeekDaysRules.swim_steps(start, goal):
		steps.append(_step(swimming, swim_step.frame, swim_step.position))
	for frame in _frame_count(resting):
		steps.append(_step(resting, frame, goal))
	swimmer = day
	_start(day, steps)

func tick() -> int:
	var arrived = NO_DAY
	for day in _moves.keys():
		var steps: Array = _moves[day]
		if not steps.is_empty():
			_show(day, steps.pop_front())
			continue
		_moves.erase(day)
		if day == swimmer:
			swimmer = NO_DAY
			arrived = day
	return arrived

func _build() -> void:
	shown.resize(RrfWeekDaysRules.DAY_COUNT)
	for day in RrfWeekDaysRules.DAY_COUNT:
		var sheet_key: String = RrfAssets.WEEK_DAYS_RESTING_SHEETS[day]
		actors.append(_screen.create_actor(sheet_key, RrfAssets.WEEK_DAYS_DAY_LAYER))
		if _rules.is_placed(day):
			_show(day, _step(sheet_key, _frame_count(sheet_key) - 1, place_position(day)))
		else:
			_show(day, _step(sheet_key, 0, spot_position(day)))

func _start(day: int, steps: Array) -> void:
	_show(day, steps.pop_front())
	_moves[day] = steps

func _show(day: int, step: Dictionary) -> void:
	var actor = actors[day]
	if actor.sheet.key != step[FIELD_SHEET]:
		actor.load_sheet(_screen.stage.pack.sheet(step[FIELD_SHEET]))
	actor.base_position = step[FIELD_POSITION]
	actor.show_frame(0, step[FIELD_FRAME])
	shown[day] = step

func _sheet_steps(sheet_key: String, position: Vector2i) -> Array:
	return range(_frame_count(sheet_key)).map(func(frame): return _step(sheet_key, frame, position))

func _step(sheet_key: String, frame: int, position: Vector2i) -> Dictionary:
	return {FIELD_SHEET: sheet_key, FIELD_FRAME: frame, FIELD_POSITION: position}

func _frame_count(sheet_key: String) -> int:
	var sheet = _screen.stage.pack.sheet(sheet_key)
	var count = 0
	while sheet.frame_start(0, count) >= 0:
		count += 1
	return count

func _point(pair: Array) -> Vector2i:
	return Vector2i(int(pair[0]), int(pair[1]))
