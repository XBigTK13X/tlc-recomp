class_name RrfPictureSpellingBoard
extends RefCounted

const PLATE_COUNT = 3
const PRESSED_FIRST_FRAME = 1
const PRESSED_LAST_FRAME = 2

var word_picture: TlcActor = null
var word_actor: TlcActor = null
var plates: Array[TlcActor] = []
var letter_actors: Array[TlcActor] = []
var plate_frames: Array[int] = [0, 0, 0]
var word_text = ""
var word_ink = 0
var box_size = Vector2i.ZERO
var _screen: RrfScreen = null
var _font: TlcBitmapFont = null
var _targets: Array[int] = [0, 0, 0]

static func create(screen: RrfScreen, word_number: int, word: String, letters: Array[String]) -> RrfPictureSpellingBoard:
	var board = RrfPictureSpellingBoard.new()
	board._screen = screen
	board._font = screen.stage.pack.font(RrfAssets.PICTURE_SPELLING_FONT)
	board.word_picture = screen.create_actor(RrfAssets.PICTURE_SPELLING_WORD_SHEET, RrfAssets.PICTURE_SPELLING_BOARD_LAYER)
	board.word_picture.show_frame(0, word_number)
	var whole = board._block(word, 0)
	board.box_size = board._box_of(whole)
	whole.free()
	for ii in PLATE_COUNT:
		var plate = screen.create_actor(RrfAssets.PICTURE_SPELLING_PLATE_SHEETS[ii], RrfAssets.PICTURE_SPELLING_BOARD_LAYER)
		plate.show_frame(0, 0)
		board.plates.append(plate)
		var block = board._block(letters[ii], RrfAssets.PICTURE_SPELLING_LETTER_INK)
		var rect = board.plate_rect(ii)
		var size = board._box_of(block)
		board.letter_actors.append(board._text_actor(block, rect.position + (rect.size - size) / 2, size))
	return board

func plate_rect(plate: int) -> Rect2i:
	var actor = plates[plate]
	var event = actor.sheet.frame_front_cel(0, 0)
	return Rect2i(Vector2i(event.offset_x, event.offset_y), actor.sheet.cel_size(event.code))

func word_box() -> Rect2i:
	return Rect2i(Vector2i(RrfAssets.PICTURE_SPELLING_WORD_CENTER - box_size.x / 2, RrfAssets.PICTURE_SPELLING_WORD_TOP), box_size)

func show_word(text: String, ink: int) -> void:
	word_text = text
	word_ink = ink
	_release(word_actor)
	word_actor = _text_actor(_block(text, ink), word_box().position, box_size)

func take_letter(plate: int) -> void:
	_release(letter_actors[plate])
	letter_actors[plate] = null

func press_plate(plate: int) -> void:
	take_letter(plate)
	_targets[plate] = PRESSED_LAST_FRAME
	_show_plate(plate, PRESSED_FIRST_FRAME)

func drop_remaining_plates() -> void:
	for ii in PLATE_COUNT:
		if letter_actors[ii] != null:
			take_letter(ii)
			_targets[ii] = PRESSED_LAST_FRAME
			_show_plate(ii, 0)

func tick() -> void:
	for ii in plates.size():
		if plate_frames[ii] < _targets[ii]:
			_show_plate(ii, plate_frames[ii] + 1)

func clear() -> void:
	_release(word_picture)
	_release(word_actor)
	word_picture = null
	word_actor = null
	for ii in plates.size():
		_release(plates[ii])
		_release(letter_actors[ii])
		letter_actors[ii] = null
	plates.clear()

func _show_plate(plate: int, frame: int) -> void:
	plate_frames[plate] = frame
	plates[plate].show_frame(0, frame)

func _block(text: String, ink: int) -> TlcTextBlock:
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run(text, ink)]
	return TlcTextBlock.create(_font, runs, _screen.stage.native_size.x, Vector2i.ZERO, 0)

func _box_of(block: TlcTextBlock) -> Vector2i:
	var size = Vector2i(block.line_rect(0).size.x + RrfAssets.WORD_PICTURE_MARGIN.x, _font.line_height() + RrfAssets.WORD_PICTURE_MARGIN.y)
	return size

func _text_actor(block: TlcTextBlock, box_position: Vector2i, size: Vector2i) -> TlcActor:
	var text_width = block.line_rect(0).size.x
	var origin = box_position + Vector2i((size.x - text_width) / 2, (size.y - _font.line_height()) / 2)
	var corner = origin - block.anchor
	var events: Array[TlcAnimationEvent] = [
		TlcAnimationEvent.create(corner.x, corner.y, 0, 0),
		TlcAnimationEvent.create(0, 0, TlcActor.AnimationCode.END, 0),
	]
	var regions: Array[Rect2i] = [Rect2i(Vector2i.ZERO, block.image.get_size())]
	var actor = TlcActor.new()
	actor.load_sheet(TlcAnimationSheet.create("text", [events], regions, block.texture))
	_screen.add_actor(actor, RrfAssets.PICTURE_SPELLING_TEXT_LAYER)
	actor.show_frame(0, 0)
	block.free()
	return actor

func _release(actor: TlcActor) -> void:
	if actor != null:
		_screen.release_actor(actor)
