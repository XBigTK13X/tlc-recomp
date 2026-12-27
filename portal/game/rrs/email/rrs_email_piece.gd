class_name RrsEmailPiece
extends RefCounted

signal gone
signal placed
signal refused(tray_side: String)

enum State { NONE, HELD, COVERING, WAITING, FLYING }

const COVER_MILLISECONDS = 1000
const WAIT_MILLISECONDS = 500
const MOVE_MILLISECONDS = 33
const MOVE_COUNT = 3
const TRAY_CORNERS = {RrsEmailLetter.LEFT: Vector2i(480, 360), RrsEmailLetter.RIGHT: Vector2i(587, 360)}
const KEY_CORNERS = {RrsEmailLetter.LEFT: Vector2i(457, 296), RrsEmailLetter.RIGHT: Vector2i(561, 296)}

var state = State.NONE
var actor: TlcActor = null
var side = ""
var event = RrsEmailLetter.EMPTY
var corner = Vector2i.ZERO
var home = Vector2i.ZERO
var press_point = Vector2i.ZERO
var returns_to_tray = false
var _screen: RrsScreen = null
var _board: RrsEmailBoard = null
var _letter: RrsEmailLetter = null
var _covered = -1
var _step = Vector2i.ZERO
var _moves = 0
var _remaining = 0

static func create(screen: RrsScreen, board: RrsEmailBoard, letter: RrsEmailLetter) -> RrsEmailPiece:
	var piece = RrsEmailPiece.new()
	piece._screen = screen
	piece._board = board
	piece._letter = letter
	return piece

func is_held() -> bool:
	return state == State.HELD

func is_flying() -> bool:
	return state == State.COVERING or state == State.WAITING or state == State.FLYING

func take(tray_side: String, point: Vector2i) -> void:
	press_point = point
	_begin(tray_side, _letter.event_of(tray_side), point - RrsEmailBoard.AIM_OFFSET)
	home = corner
	state = State.HELD

func lift(blank: int, point: Vector2i) -> void:
	press_point = point
	var lifted = _letter.lift(blank)
	_board.refresh_blank(blank)
	_begin(_letter.side_of(blank), lifted, point - RrsEmailBoard.AIM_OFFSET)
	home = TRAY_CORNERS[side]
	returns_to_tray = true
	state = State.HELD

func place_by_key(tray_side: String, blank: int) -> void:
	_begin(tray_side, _letter.event_of(tray_side), KEY_CORNERS[tray_side])
	home = corner
	_resolve(blank)

func follow(point: Vector2i) -> void:
	if is_held():
		_move_to(point - RrsEmailBoard.AIM_OFFSET)

func drop(point: Vector2i) -> void:
	if not is_held():
		return
	follow(point)
	if RrsEmailRules.is_on_letter(point):
		_resolve(_board.nearest_blank(point))
	else:
		_wait(WAIT_MILLISECONDS)

func advance(milliseconds: int) -> void:
	if not is_flying():
		return
	_remaining -= milliseconds
	while is_flying() and _remaining <= 0:
		if state == State.COVERING:
			_uncover()
			_wait(_remaining + WAIT_MILLISECONDS)
		elif state == State.WAITING:
			state = State.FLYING
			_step = RrsEmailRules.flight_step(corner, home)
			_moves = 0
			_fly()
		elif _moves < MOVE_COUNT:
			_fly()
		else:
			_arrive()

func discard() -> void:
	_uncover()
	if actor != null:
		_screen.release_actor(actor)
	actor = null
	state = State.NONE

func _begin(tray_side: String, word_event: int, start: Vector2i) -> void:
	discard()
	side = tray_side
	event = word_event
	returns_to_tray = false
	actor = _screen.create_actor(_board.tile_key(side), RrsAssets.EMAIL_PIECE_LAYER)
	actor.show_event(event)
	_move_to(start)

func _move_to(point: Vector2i) -> void:
	corner = point
	actor.place_corner(corner)

func _resolve(blank: int) -> void:
	var placing = _letter.place(blank, side, event)
	if placing == RrsEmailLetter.Placing.WRONG:
		_move_to(_board.blank_corner(blank))
		_covered = blank
		_board.set_blank_visible(blank, false)
		state = State.COVERING
		_remaining = COVER_MILLISECONDS
		refused.emit(side)
		return
	_screen.play_sound(RrsAssets.EMAIL_PLACED_SOUND)
	_board.refresh_blank(blank)
	placed.emit()
	if placing == RrsEmailLetter.Placing.SWAPPED:
		_send_back(blank, _letter.replaced)
	else:
		_finish()

func _send_back(blank: int, old_event: int) -> void:
	event = old_event
	actor.show_event(event)
	actor.layer = _screen.layer_base + RrsAssets.EMAIL_SWAPPED_LAYER
	_move_to(_board.blank_corner(blank))
	home = TRAY_CORNERS[side]
	returns_to_tray = true
	_wait(WAIT_MILLISECONDS)

func _wait(milliseconds: int) -> void:
	state = State.WAITING
	_remaining = milliseconds

func _fly() -> void:
	_move_to(corner + _step)
	_moves += 1
	_remaining += MOVE_MILLISECONDS

func _arrive() -> void:
	if returns_to_tray:
		_letter.return_to_tray(side, event)
		_board.refresh_tray(side)
	_finish()

func _uncover() -> void:
	if _covered >= 0:
		_board.set_blank_visible(_covered, true)
	_covered = -1

func _finish() -> void:
	discard()
	gone.emit()
