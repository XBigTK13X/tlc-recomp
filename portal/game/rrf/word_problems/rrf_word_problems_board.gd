class_name RrfWordProblemsBoard
extends RefCounted

const BOARD_COUNT = 3
const THING_COUNT = 20
const COLOR_COUNT = 4
const FIRST_RING_FRAME = 24
const HIDDEN = -1
const FIRST_TRACK = 0
const OWN_PLACE = -1
const NO_MOVE = 0
const CUB_HIDDEN_STEP = 8
const FIELD_KINDS = "kinds"
const FIELD_RING = "ring"
const FIELD_ROLL_IN = "roll_in_edges"
const FIELD_ROLL_OUT = "roll_out_edges"
const EFFECT_PRIORITY = 5
const RABBIT_PUSH_FRAMES = 3

var parked: Array[TlcActor] = []
var boards: Array[TlcActor] = []
var things: Array[TlcActor] = []
var rings: Array[TlcActor] = []
var index = 0
var shift = 0
var things_shown = false
var parked_frames: Array[int] = []
var rolled_in = false
var picture_actor: TlcActor = null
var picture = HIDDEN
var picture_shown = false
var _count = 0
var _thing_frames: Array[int] = []
var _thing_groups: Array[int] = []
var _ringed: Array[int] = []
var _ring_frame = FIRST_RING_FRAME
var _screen: RrfScreen = null
var _table: Dictionary = {}
var _talk: RrfWordProblemsTalk = null
var _sounds: TlcSoundPool = null

static func create(screen: RrfScreen, table: Dictionary, talk: RrfWordProblemsTalk, sounds: TlcSoundPool) -> RrfWordProblemsBoard:
	var board = RrfWordProblemsBoard.new()
	board._screen = screen
	board._table = table
	board._talk = talk
	board._sounds = sounds
	board._build()
	return board

func lay(problem: RrfWordProblemsProblem, groups: Array[Dictionary]) -> void:
	index = problem.board
	_ring_frame = FIRST_RING_FRAME + int(_table[FIELD_KINDS][problem.kind][FIELD_RING])
	_thing_frames.clear()
	_thing_groups.clear()
	for group_index in groups.size():
		for ii in int(groups[group_index].count):
			_thing_frames.append(problem.kind * COLOR_COUNT + int(groups[group_index].color))
			_thing_groups.append(group_index)
	_ringed.clear()
	things_shown = false
	rolled_in = false
	picture = HIDDEN
	picture_shown = false
	_show_things()

func ring(groups: Array[int]) -> void:
	_ringed.assign(groups)
	_show_things()

func thing_count() -> int:
	return _thing_frames.size()

func thing_frame(thing: int) -> int:
	return _thing_frames[thing]

func is_ringed(thing: int) -> bool:
	return things_shown and thing < thing_count() and _ringed.has(_thing_groups[thing])

func thing_position(thing: int) -> Vector2i:
	var cell = Vector2i(thing % RrfAssets.WORD_PROBLEMS_THINGS_PER_ROW, thing / RrfAssets.WORD_PROBLEMS_THINGS_PER_ROW)
	return RrfAssets.WORD_PROBLEMS_THING_ORIGIN + RrfAssets.WORD_PROBLEMS_BOARD_STEP * index + cell * RrfAssets.WORD_PROBLEMS_THING_STEP

func roll_in(round_picture: int = HIDDEN) -> RrfQueueAction:
	return RrfQueueAction.counted(_table[FIELD_ROLL_IN].size(), _begin_roll_in.bind(round_picture), _step_roll_in)

func roll_out() -> RrfQueueAction:
	return RrfQueueAction.counted(_table[FIELD_ROLL_OUT].size(), _begin_roll_out, _step_roll_out)

func push() -> RrfQueueAction:
	var event = boards[index].sheet.frame_front_cel(FIRST_TRACK, index)
	var total = ceili(float(RrfAssets.NATIVE_SIZE.x - event.offset_x) / RrfAssets.WORD_PROBLEMS_PUSH_STEP)
	return RrfQueueAction.counted(total, _begin_push, _step_push.bind(total))

func _begin_roll_in(round_picture: int) -> void:
	picture = round_picture
	var sound_key: String = RrfAssets.WORD_PROBLEMS_BOARD_IN_SOUND
	if picture != HIDDEN:
		sound_key = RrfAssets.WORD_PROBLEMS_PICTURE_IN_SOUNDS[picture % RrfAssets.WORD_PROBLEMS_PICTURE_IN_SOUNDS.size()]
	_talk.requested.append(sound_key)
	_sounds.play(sound_key, TlcSoundChannel.Category.EFFECT, 0.0, false, EFFECT_PRIORITY)

func _step_roll_in(step: int) -> void:
	var push = _screen.module.clips().clip(RrfAssets.WORD_PROBLEMS_PUSH_IN_TRACK).track
	if step < CUB_HIDDEN_STEP:
		_talk.cub.show_track_frame(push, step)
	elif step == CUB_HIDDEN_STEP:
		_talk.cub.hide()
	var edge = int(_table[FIELD_ROLL_IN][step])
	if edge == NO_MOVE:
		return
	_show_parked(index, false)
	_move_board(edge)
	things_shown = picture == HIDDEN
	picture_shown = picture != HIDDEN
	rolled_in = edge == OWN_PLACE
	_show_things()

func _begin_roll_out() -> void:
	_talk.stand_behind()
	_ringed.clear()
	rolled_in = false
	_show_things()

func _step_roll_out(step: int) -> void:
	_move_board(int(_table[FIELD_ROLL_OUT][step]))
	_show_things()
	if step == _table[FIELD_ROLL_OUT].size() - 1:
		_park()

func _begin_push() -> void:
	rolled_in = false

func _step_push(step: int, total: int) -> void:
	if step < RABBIT_PUSH_FRAMES:
		_talk.rabbit.show_track_frame(_screen.module.clips().clip(RrfAssets.WORD_PROBLEMS_RABBIT_PUSH_TRACK).track, step)
	else:
		_talk.rabbit.hide()
	shift += RrfAssets.WORD_PROBLEMS_PUSH_STEP
	boards[index].base_position = Vector2i(shift, 0)
	boards[index].show_frame(FIRST_TRACK, index)
	_show_things()
	if step == total - 1:
		_talk.rabbit.hide()
		_park()

func _park() -> void:
	things_shown = false
	picture_shown = false
	_show_things()
	boards[index].show_frame(FIRST_TRACK, HIDDEN)
	_show_parked(index, true)
	_talk.stand_in_front()

func _move_board(edge: int) -> void:
	var board = boards[index]
	shift = 0
	if edge != OWN_PLACE:
		var event = board.sheet.frame_front_cel(FIRST_TRACK, index)
		shift = edge - board.sheet.cel_size(event.code).x - event.offset_x
	board.base_position = Vector2i(shift, 0)
	board.show_frame(FIRST_TRACK, index)

func _show_parked(board_index: int, is_shown: bool) -> void:
	parked_frames[board_index] = board_index if is_shown else HIDDEN
	parked[board_index].show_frame(FIRST_TRACK, parked_frames[board_index])

func _show_things() -> void:
	for thing in THING_COUNT:
		var is_shown = things_shown and thing < thing_count()
		var position = thing_position(thing) + Vector2i(shift, 0)
		things[thing].base_position = position
		things[thing].layer = _screen.layer_base + RrfAssets.WORD_PROBLEMS_THING_LAYER - 2 * index
		things[thing].show_frame(FIRST_TRACK, _thing_frames[thing] if is_shown else HIDDEN)
		rings[thing].base_position = position
		rings[thing].show_frame(FIRST_TRACK, _ring_frame if is_ringed(thing) else HIDDEN)
	picture_actor.base_position = RrfAssets.WORD_PROBLEMS_PICTURE_SHIFT + RrfAssets.WORD_PROBLEMS_BOARD_STEP * index + Vector2i(shift, 0)
	picture_actor.show_frame(FIRST_TRACK, picture if picture_shown else HIDDEN)

func _build() -> void:
	parked_frames.resize(BOARD_COUNT)
	for board_index in BOARD_COUNT:
		var layer = RrfAssets.WORD_PROBLEMS_BOARD_LAYER - 2 * board_index
		parked.append(_screen.create_actor(RrfAssets.WORD_PROBLEMS_PARKED_SHEET, layer))
		boards.append(_clipped(RrfAssets.WORD_PROBLEMS_BOARD_SHEET, layer))
		_show_parked(board_index, true)
	for thing in THING_COUNT:
		things.append(_clipped(RrfAssets.WORD_PROBLEMS_THING_SHEET, RrfAssets.WORD_PROBLEMS_THING_LAYER))
		rings.append(_clipped(RrfAssets.WORD_PROBLEMS_THING_SHEET, RrfAssets.WORD_PROBLEMS_RING_LAYER))
	picture_actor = _clipped(RrfAssets.WORD_PROBLEMS_PICTURE_SHEET, RrfAssets.WORD_PROBLEMS_PICTURE_LAYER)
	picture_actor.show_frame(FIRST_TRACK, HIDDEN)

func _clipped(sheet_key: String, layer: int) -> TlcActor:
	var actor = _screen.create_actor(sheet_key, layer)
	actor.left_edge = RrfAssets.WORD_PROBLEMS_CLIP_LEFT
	return actor
