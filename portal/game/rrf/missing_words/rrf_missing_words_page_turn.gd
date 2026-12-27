class_name RrfMissingWordsPageTurn
extends RefCounted

const STEP_COUNT = 7
const FIELD_TURN_RECTS = "turn_rects"

var step_number = 0
var flap: TlcActor = null
var _screen: RrfScreen = null
var _page: RrfMissingWordsPage = null
var _board: RrfMissingWordsBoard = null
var _rows: Array = []
var _shown: Image = null
var _next: Image = null

static func start(screen: RrfScreen, page: RrfMissingWordsPage, board: RrfMissingWordsBoard, rows: Array, old_image: Image) -> RrfMissingWordsPageTurn:
	var turn = RrfMissingWordsPageTurn.new()
	turn._screen = screen
	turn._page = page
	turn._board = board
	turn._rows = rows
	turn._shown = old_image
	turn._next = page.render(RrfMissingWordsRules.NOTHING)
	page.highlighted = RrfMissingWordsRules.NOTHING
	page.set_image(turn._shown)
	turn.flap = screen.create_actor(RrfAssets.MISSING_WORDS_PAGE_TURN_SHEET, RrfAssets.MISSING_WORDS_PAGE_TURN_LAYER)
	turn._apply()
	return turn

func step() -> bool:
	step_number += 1
	if step_number < STEP_COUNT:
		_apply()
		return false
	_screen.release_actor(flap)
	flap = null
	_page.set_image(_next)
	return true

func _apply() -> void:
	if step_number >= 1 and step_number <= _rows.size():
		for values in _rows[step_number - 1]:
			_copy(Rect2i(int(values[0]), int(values[1]), int(values[2]), int(values[3])))
		_page.set_image(_shown)
	if step_number == _rows.size() - 1:
		_board.deal()
	if step_number < STEP_COUNT - 1:
		flap.show_frame(0, step_number)
	else:
		flap.hide_actor()

func _copy(screen_rect: Rect2i) -> void:
	var part = screen_rect.intersection(_page.rect())
	if part.has_area():
		_shown.blit_rect(_next, Rect2i(part.position - _page.origin, part.size), part.position - _page.origin)
