class_name RrsMirrorTalker
extends RefCounted

const IDLE_MILLISECONDS = 60000
const IDLE_TURNS = "mirror_idle"
const CUE_DEMO_STARTS = "demo_starts"
const CUE_DEMO_NEXT = "demo_next"
const CUE_DEMO_POINTS = "demo_points"
const CUE_DEMO_RESTS = "demo_rests"
const CUE_DEMO_ENDS = "demo_ends"
const CUE_EXPLAIN_LEFT = "explain_left"
const CUE_EXPLAIN_RIGHT = "explain_right"

var line_queue: RrsLineQueue = null
var explanations = RrsMirrorExplanations.new()
var demonstrating = false
var explaining = false
var idle_milliseconds = 0
var music_started = false
var _screen: RrsScreen = null
var _table: Dictionary = {}
var _board: RrsMirrorBoard = null
var _round: RrsMirrorRound = null
var _level = 0
var _finished = 0
var _music: TlcMusicPlayer = null
var _music_key = ""
var _opening_due = true
var _demo_event = 0
var _demo_points = 0

static func create(screen: RrsScreen, table: Dictionary, level: int, board: RrsMirrorBoard, round_state: RrsMirrorRound) -> RrsMirrorTalker:
	var talker = RrsMirrorTalker.new()
	talker._screen = screen
	talker._table = table
	talker._level = level
	talker._board = board
	talker._round = round_state
	talker._finished = int(screen.session().record().finished)
	talker._music_key = str(table.levels[level].music)
	talker.demonstrating = RrsMirrorRules.has_demonstration(level, talker._finished)
	talker.line_queue = RrsLineQueue.create(screen, talker._take_cue, talker._is_cue_busy, talker._talker)
	talker.line_queue.ended.connect(talker.restart_idle)
	talker._music = screen.module.host.use_music_player()
	talker._music.stop()
	talker._music.seamless_loops = true
	if talker.demonstrating:
		board.hide_for_demonstration()
	return talker

func start_opening() -> void:
	if not _opening_due:
		return
	_opening_due = false
	var lists: Array = _table.opening_lines if _finished == 0 else _table.returning_lines
	line_queue.start(lists[_level])

func advance(milliseconds: int) -> void:
	line_queue.advance(milliseconds)
	_check_music()

func count_idle(milliseconds: int) -> void:
	if _opening_due or line_queue.is_running() or line_queue.is_suspended():
		return
	idle_milliseconds += milliseconds
	if idle_milliseconds < IDLE_MILLISECONDS:
		return
	restart_idle()
	if explaining:
		line_queue.start(_table.explanation_waits)
	else:
		var lists: Array = _table.idle_lines
		line_queue.start(lists[_screen.session().next_turn(IDLE_TURNS, lists.size())])

func restart_idle() -> void:
	idle_milliseconds = 0

func interrupt() -> bool:
	_opening_due = false
	line_queue.stop()
	line_queue.drop_suspended()
	restart_idle()
	if demonstrating:
		_end_demonstration()
		return true
	if explaining:
		_close_explanation()
		return true
	return false

func explain() -> void:
	interrupt()
	explaining = true
	_board.open_helper()
	_board.dim()
	var chosen = explanations.next(RrsMirrorRules.is_left(_round.section(), _right_count()))
	var lists: Dictionary = _table.explain_left if chosen.left else _table.explain_right
	line_queue.start(lists["first" if chosen.first else "later"][_level])

func sentence_changed() -> void:
	explanations.sentence_changed()

func suspend() -> void:
	line_queue.suspend()

func resume() -> void:
	line_queue.resume()

func stop() -> void:
	line_queue.stop()
	line_queue.drop_suspended()
	_music.stop()

func _right_count() -> int:
	return int(_table.levels[_level].right_count)

func _end_demonstration() -> void:
	demonstrating = false
	_board.show_sentence(_round.section())
	_board.ready()

func _close_explanation() -> void:
	explaining = false
	_board.close_helper()
	_board.show_sentence(_round.section())
	_board.ready()

func _check_music() -> void:
	if music_started or _opening_due or line_queue.is_running() or line_queue.is_suspended():
		return
	music_started = true
	_music.play(_music_key, true)
	_screen.module.apply_music()

func _take_cue(cue: String) -> void:
	match cue:
		CUE_DEMO_STARTS:
			demonstrating = true
			_demo_event = RrsMirrorBoard.PICTURE_EVENT
			_demo_points = 0
			_board.dim()
			_board.show_demo(_demo_event)
		CUE_DEMO_NEXT:
			_demo_event += 1
			_board.show_demo(_demo_event)
		CUE_DEMO_POINTS:
			_board.point(_demo_points == 0)
			_board.buttons_on = false
			_demo_points += 1
		CUE_DEMO_RESTS:
			_board.dim()
		CUE_DEMO_ENDS:
			_end_demonstration()
		CUE_EXPLAIN_LEFT:
			_board.show_explanation(true)
		CUE_EXPLAIN_RIGHT:
			_board.show_explanation(false)

func _is_cue_busy() -> bool:
	return false

func _talker(_speaker: String) -> Dictionary:
	return {"actor": null}
