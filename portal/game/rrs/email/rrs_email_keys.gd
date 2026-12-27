class_name RrsEmailKeys
extends RefCounted

const TRAY_MARKER_CORNERS = {RrsEmailLetter.LEFT: Vector2i(436, 247), RrsEmailLetter.RIGHT: Vector2i(540, 247)}
const BLANK_MARKER_OFFSET = Vector2i(-3, -3)
const ARROW_SIDES = {KEY_LEFT: RrsEmailLetter.LEFT, KEY_RIGHT: RrsEmailLetter.RIGHT}

var marked_side = ""
var marked_blank = -1
var tray_marker: TlcActor = null
var blank_marker: TlcActor = null
var _board: RrsEmailBoard = null
var _letter: RrsEmailLetter = null
var _piece: RrsEmailPiece = null

static func create(board: RrsEmailBoard, letter: RrsEmailLetter, piece: RrsEmailPiece) -> RrsEmailKeys:
	var keys = RrsEmailKeys.new()
	keys._board = board
	keys._letter = letter
	keys._piece = piece
	keys.tray_marker = board.composition.actor(RrsAssets.EMAIL_TRAY_MARKER)
	keys.blank_marker = board.composition.actor(RrsAssets.EMAIL_BLANK_MARKER)
	return keys

func handle(keycode: Key) -> void:
	if ARROW_SIDES.has(keycode):
		_arrow(ARROW_SIDES[keycode])
	elif keycode == KEY_SPACE:
		_mark_next_blank()
	elif keycode == KEY_ENTER or keycode == KEY_KP_ENTER:
		_enter()

func clear() -> void:
	marked_side = ""
	marked_blank = -1
	tray_marker.hide_actor()
	blank_marker.hide_actor()

func _arrow(side: String) -> void:
	if marked_side != side:
		marked_side = side
		_show(tray_marker, TRAY_MARKER_CORNERS[side])
		return
	_piece.discard()
	_letter.turn(side)
	_board.refresh_tray(side)

func _mark_next_blank() -> void:
	marked_blank = (marked_blank + 1) % RrsEmailLetter.BLANK_COUNT
	_show(blank_marker, _board.blank_corner(marked_blank) + BLANK_MARKER_OFFSET)

func _enter() -> void:
	if marked_side != "" and marked_blank >= 0:
		_piece.place_by_key(marked_side, marked_blank)

func _show(marker: TlcActor, corner: Vector2i) -> void:
	marker.show_event(RrsEmailBoard.SHOWN_EVENT)
	marker.place_corner(corner)
