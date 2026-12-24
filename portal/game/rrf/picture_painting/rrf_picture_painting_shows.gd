class_name RrfPicturePaintingShows
extends RefCounted

const TOOL_ORDER = [0, 1, 3, 2]
const SLOT_BEAT = 5
const TOOL_BEAT = 5
const COLOR_BEAT = 3

var _board: RrfPicturePaintingBoard = null
var _table: Dictionary = {}
var _play_effect = Callable()

static func create(board: RrfPicturePaintingBoard, table: Dictionary, play_effect: Callable) -> RrfPicturePaintingShows:
	var shows = RrfPicturePaintingShows.new()
	shows._board = board
	shows._table = table
	shows._play_effect = play_effect
	return shows

func action(show: String) -> RrfQueueAction:
	match show:
		RrfPicturePaintingSpeeches.SHOW_SLOTS:
			return _timed(20, _step_slots, _end_slots)
		RrfPicturePaintingSpeeches.SHOW_TOOLS:
			return _timed(20, _step_tools, _board.show_tools)
		RrfPicturePaintingSpeeches.SHOW_COLORS:
			return _timed(24, _step_colors, _board.show_colors)
	return _timed(12, _step_arrows, _board.rest_arrows)

func _timed(total: int, step_call: Callable, finish_call: Callable) -> RrfQueueAction:
	var progress = {"step": total + 1}
	var begin = func(): progress.step = 0
	var advance = func():
		if progress.step < total:
			step_call.call(progress.step)
		progress.step += 1
	var busy = func(): return progress.step <= total
	return RrfQueueAction.create(begin, advance, busy, finish_call)

func _step_slots(step: int) -> void:
	if step % SLOT_BEAT == 0:
		var slot = step / SLOT_BEAT
		_play_effect.call(str(_table["slot_sound"]))
		_board.show_slot(slot)

func _end_slots() -> void:
	_board.light(RrfPicturePaintingBoard.NO_SLOT)
	_board.show_mark()

func _step_tools(step: int) -> void:
	if step % TOOL_BEAT == 0:
		var tool_number: int = TOOL_ORDER[step / TOOL_BEAT]
		_play_effect.call(str(_table["tool_take_sounds"][tool_number]))
		_board.show_tool(tool_number)

func _step_colors(step: int) -> void:
	if step % COLOR_BEAT == 0:
		var color = step / COLOR_BEAT
		_play_effect.call(str(_table["color_sounds"][color]))
		_board.show_raised(color)

func _step_arrows(step: int) -> void:
	_board.show_arrow_frames(step % 2, (step + 1) % 2)
	var arrow = 0 if step % 2 == 1 else 1
	_play_effect.call(str(_table["arrow_sounds"][arrow]))
