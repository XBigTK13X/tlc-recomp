class_name RrfAnimalRiddlesBoard
extends RefCounted

const LINE_PIECES = 5
const FLAP_FRAMES = 4
const NEXT_LOG_DISTANCE = 502
const NONE = -1
const FIRST_TRACK = 0
const REST_FRAME = 0
const SHOW_TICKS = 1
const CLICK_TICKS = 2

var log_actor: TlcActor = null
var next_log_actor: TlcActor = null
var line_actors: Array[TlcActor] = []
var flap_actors: Array[TlcActor] = []
var tunnel_actors: Array[TlcActor] = []
var tunnel_front_actors: Array[TlcActor] = []
var animal_actors: Array[TlcActor] = []
var claw_back_actors: Array[TlcActor] = []
var claw_front_actors: Array[TlcActor] = []
var button_actors: Array[TlcActor] = []
var pressed_actors: Array[TlcActor] = []
var pressed_button = NONE
var _pressed_ticks = 0
var _blocks_presses = false
var flap_frames: Array[int] = []
var animal_layers: Array[int] = []
var boxes: Array[Rect2i] = []
var text_block: TlcTextBlock = null
var _screen: RrfScreen = null

static func create(screen: RrfScreen) -> RrfAnimalRiddlesBoard:
	var board = RrfAnimalRiddlesBoard.new()
	board._screen = screen
	board._build()
	return board

static func grid_offset(line: int, column: int) -> Vector2i:
	var step = RrfAssets.ANIMAL_RIDDLES_GRID_STEP
	return Vector2i(step.x * column - RrfAssets.ANIMAL_RIDDLES_GRID_SLANT * line, step.y * line)

func is_button_down() -> bool:
	return _blocks_presses

func press_button(column: int, ticks: int = SHOW_TICKS) -> void:
	pressed_button = column
	_pressed_ticks = ticks
	_blocks_presses = true
	_show_buttons()

func open_flaps(column: int, lines: Array[int]) -> void:
	for line in lines:
		_show_flap(line * RrfAnimalRiddlesMachine.COLUMN_COUNT + column, REST_FRAME)

func step_fixtures() -> void:
	_blocks_presses = false
	_pressed_ticks -= 1
	if _pressed_ticks <= 0:
		release_button()
	for flap in flap_frames.size():
		if flap_frames[flap] == NONE:
			continue
		var frame = flap_frames[flap] + 1
		if frame < FLAP_FRAMES:
			_show_flap(flap, frame)
		else:
			_show_flap(flap, REST_FRAME)
			flap_frames[flap] = NONE

func release_button() -> void:
	_blocks_presses = false
	if pressed_button != NONE:
		pressed_button = NONE
		_show_buttons()

func log_left() -> int:
	return log_actor.drawn_cels[0].position.x

func show_next_log() -> void:
	next_log_actor.base_position = Vector2i(-NEXT_LOG_DISTANCE, 0)
	next_log_actor.show_frame(FIRST_TRACK, REST_FRAME)

func shift_logs(amount: int) -> void:
	for actor in [log_actor, next_log_actor]:
		actor.base_position += Vector2i(amount, 0)
		actor.show_frame(FIRST_TRACK, REST_FRAME)

func reset_logs() -> void:
	log_actor.base_position = Vector2i.ZERO
	log_actor.show_frame(FIRST_TRACK, REST_FRAME)
	next_log_actor.show_frame(FIRST_TRACK, NONE)

func hide_text() -> void:
	if text_block != null:
		_screen.release_widget(text_block)
		text_block = null

func reset_animals() -> void:
	animal_layers.fill(RrfAssets.ANIMAL_RIDDLES_ANIMAL_LAYER)

func apply(event: Dictionary, moved: RrfAnimalRiddlesAnimal) -> void:
	match event.event:
		"launched", "landed", "found":
			animal_layers[event.place] = RrfAssets.ANIMAL_RIDDLES_ANIMAL_LAYER + moved.line
		"refused":
			animal_layers[event.place] = RrfAssets.ANIMAL_RIDDLES_CLAWED_LAYER

func draw(machine: RrfAnimalRiddlesMachine) -> void:
	for line in RrfAnimalRiddlesMachine.LINE_COUNT:
		for piece in LINE_PIECES:
			line_actors[line * LINE_PIECES + piece].show_frame(FIRST_TRACK, machine.line_frame(line))
	var animals = machine.animals()
	for place in animal_actors.size():
		var actor = animal_actors[place]
		if place >= animals.size() or not animals[place].is_shown():
			actor.show_frame(FIRST_TRACK, NONE)
			continue
		var shown = animals[place]
		actor.base_position = shown.position - boxes[shown.animal].position
		actor.layer = _screen.layer_base + animal_layers[place]
		actor.show_frame(FIRST_TRACK, shown.animal)
	for column in RrfAnimalRiddlesMachine.COLUMN_COUNT:
		var claw = machine.claw(column)
		var offset = Vector2i(RrfAssets.ANIMAL_RIDDLES_GRID_STEP.x * column + RrfAssets.ANIMAL_RIDDLES_CLAW_OFFSET, int(claw.get("drop", 0)))
		for actor in [claw_back_actors[column], claw_front_actors[column]]:
			actor.base_position = offset
			actor.show_frame(FIRST_TRACK, int(claw.get("frame", NONE)))

func show_text(text: String) -> void:
	hide_text()
	var rect = RrfAssets.ANIMAL_RIDDLES_TEXT_RECT
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run(text, RrfAssets.ANIMAL_RIDDLES_TEXT_INK, false, true)]
	var font = _screen.stage.pack.font(RrfAssets.ANIMAL_RIDDLES_FONT)
	text_block = TlcTextBlock.create(font, runs, rect.size.x, rect.position, 0)
	text_block.place(rect.position + Vector2i(0, (rect.size.y - text_block.text_size().y) / 2))
	_screen.add_widget(text_block)

func _show_buttons() -> void:
	for column in button_actors.size():
		var is_down = column == pressed_button
		button_actors[column].show_frame(FIRST_TRACK, NONE if is_down else column)
		pressed_actors[column].show_frame(FIRST_TRACK, column if is_down else NONE)

func _show_flap(flap: int, frame: int) -> void:
	flap_frames[flap] = frame
	flap_actors[flap].show_frame(FIRST_TRACK, frame)

func _build() -> void:
	log_actor = _still(RrfAssets.ANIMAL_RIDDLES_LOG_SHEET, RrfAssets.ANIMAL_RIDDLES_LOG_LAYER, REST_FRAME)
	next_log_actor = _still(RrfAssets.ANIMAL_RIDDLES_LOG_SHEET, RrfAssets.ANIMAL_RIDDLES_LOG_LAYER, NONE)
	for line in RrfAnimalRiddlesMachine.LINE_COUNT:
		for piece in LINE_PIECES:
			var layer = RrfAssets.ANIMAL_RIDDLES_LINE_LAYER + 8 * line + 2 * piece
			line_actors.append(_still(RrfAssets.ANIMAL_RIDDLES_LINE_SHEET, layer, REST_FRAME, grid_offset(line, piece)))
		for column in RrfAnimalRiddlesMachine.COLUMN_COUNT:
			var layer = RrfAssets.ANIMAL_RIDDLES_FLAP_LAYER + 8 * line + 2 * column
			flap_actors.append(_still(RrfAssets.ANIMAL_RIDDLES_FLAP_SHEET, layer, REST_FRAME, grid_offset(line, column)))
			flap_frames.append(NONE)
	for frame in RrfAssets.ANIMAL_RIDDLES_TUNNEL_LAYERS.size():
		tunnel_actors.append(_still(RrfAssets.ANIMAL_RIDDLES_TUNNEL_SHEET, RrfAssets.ANIMAL_RIDDLES_TUNNEL_LAYERS[frame], frame))
	for frame in RrfAnimalRiddlesMachine.LINE_COUNT:
		tunnel_front_actors.append(_still(RrfAssets.ANIMAL_RIDDLES_TUNNEL_FRONT_SHEET, RrfAssets.ANIMAL_RIDDLES_TUNNEL_FRONT_LAYER, frame))
	for place in RrfAnimalRiddlesRules.RIGHT_ON_BOARD + RrfAnimalRiddlesRules.WRONG_ON_BOARD:
		animal_actors.append(_still(RrfAssets.ANIMAL_RIDDLES_ANIMAL_SHEET, RrfAssets.ANIMAL_RIDDLES_ANIMAL_LAYER, NONE))
		animal_layers.append(RrfAssets.ANIMAL_RIDDLES_ANIMAL_LAYER)
	for column in RrfAnimalRiddlesMachine.COLUMN_COUNT:
		claw_back_actors.append(_still(RrfAssets.ANIMAL_RIDDLES_CLAW_BACK_SHEET, RrfAssets.ANIMAL_RIDDLES_CLAW_BACK_LAYER, NONE))
		claw_front_actors.append(_still(RrfAssets.ANIMAL_RIDDLES_CLAW_FRONT_SHEET, RrfAssets.ANIMAL_RIDDLES_CLAW_FRONT_LAYER, NONE))
		button_actors.append(_still(RrfAssets.ANIMAL_RIDDLES_BUTTON_SHEET, RrfAssets.ANIMAL_RIDDLES_BUTTON_LAYER, column))
		pressed_actors.append(_still(RrfAssets.ANIMAL_RIDDLES_PRESSED_SHEET, RrfAssets.ANIMAL_RIDDLES_BUTTON_LAYER, NONE))
	_measure_animals()

func _measure_animals() -> void:
	var sheet = animal_actors[0].sheet
	var frame = 0
	var event = sheet.frame_front_cel(FIRST_TRACK, frame)
	while event != null and event.code >= 0:
		boxes.append(Rect2i(Vector2i(event.offset_x, event.offset_y), sheet.cel_size(event.code)))
		frame += 1
		event = sheet.frame_front_cel(FIRST_TRACK, frame)

func _still(sheet_key: String, layer: int, frame: int, position: Vector2i = Vector2i.ZERO) -> TlcActor:
	var actor = _screen.create_placed_actor(sheet_key, layer, position)
	actor.show_frame(FIRST_TRACK, frame)
	return actor
