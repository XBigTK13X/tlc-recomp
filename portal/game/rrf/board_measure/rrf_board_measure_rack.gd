class_name RrfBoardMeasureRack
extends RefCounted

const FIRST_TRACK = 0
const FIRST_END = 0
const FIRST_MIDDLE = 1
const SHORT_END = 3
const LONG_END = 4
const MIDDLE_KINDS = 2

var actors: Array[TlcActor] = []
var images: Array[Image] = []
var _screen: RrfScreen = null
var _rules: RrfBoardMeasureRules = null
var _sheets: Array[TlcAnimationSheet] = []
var _look: TlcAnimationSheet = null
var _look_image: Image = null
var _block_image: Image = null
var _block: TlcAnimationSheet = null

static func create(screen: RrfScreen, rules: RrfBoardMeasureRules) -> RrfBoardMeasureRack:
	var rack = RrfBoardMeasureRack.new()
	rack._screen = screen
	rack._rules = rules
	for slot in RrfBoardMeasureRules.BOARD_COUNT:
		var image = _empty_picture(screen.stage.pack.sheet(RrfAssets.BOARD_MEASURE_BLOCK_SHEETS[0]))
		var sheet = RrfImageActor.sheet(image)
		rack.images.append(image)
		rack._sheets.append(sheet)
		rack.actors.append(RrfImageActor.actor(screen, sheet, RrfAssets.BOARD_MEASURE_RACK_LAYER, slot_position(slot)))
	return rack

static func slot_position(slot: int) -> Vector2i:
	return RrfAssets.BOARD_MEASURE_RACK_ORIGIN + Vector2i(RrfAssets.BOARD_MEASURE_RACK_STEP * slot, 0)

func show_boards(project: int) -> void:
	_look = _screen.stage.pack.sheet(RrfAssets.BOARD_MEASURE_LOOK_SHEETS[project][_rules.look()])
	_look_image = _look.atlas_texture.get_image()
	_block = _screen.stage.pack.sheet(RrfAssets.BOARD_MEASURE_BLOCK_SHEETS[_rules.unit()])
	_block_image = _block.atlas_texture.get_image()
	for slot in actors.size():
		images[slot].fill(Color(0, 0, 0, 0))
		_draw_board(slot, _rules.boards()[slot].length)
		_refresh(slot)
		put_back(slot)

func add_block(slot: int) -> void:
	var region = _block.cel_regions[_block.frame_front_cel(FIRST_TRACK, 0).code]
	var position = Vector2i((RrfAssets.BOARD_MEASURE_BOARD_SIZE.x - region.size.x) / 2, RrfAssets.BOARD_MEASURE_BOARD_SIZE.y - _rules.boards()[slot].blocks * _rules.unit_length())
	images[slot].blit_rect_mask(_block_image, _block_image, region, position)
	_refresh(slot)

func carry(slot: int, position: Vector2i) -> void:
	_place(slot, RrfAssets.BOARD_MEASURE_CARRIED_LAYER, position)

func put_back(slot: int) -> void:
	_place(slot, RrfAssets.BOARD_MEASURE_RACK_LAYER, slot_position(slot))

func deliver(slot: int, layer: int) -> void:
	_place(slot, layer, RrfAssets.BOARD_MEASURE_DELIVERED_POSITION)

func remove(slot: int) -> void:
	actors[slot].visible = false

func is_shown(slot: int) -> bool:
	return actors[slot].visible

func _place(slot: int, layer: int, position: Vector2i) -> void:
	var actor = actors[slot]
	actor.visible = true
	actor.layer = _screen.layer_base + layer
	actor.move_to(position)

func _refresh(slot: int) -> void:
	(_sheets[slot].atlas_texture as ImageTexture).update(images[slot])

func _draw_board(slot: int, length: int) -> void:
	var top = RrfAssets.BOARD_MEASURE_BOARD_SIZE.y - length
	_draw_cel(slot, FIRST_END, top)
	top += RrfBoardMeasureRules.END_HEIGHT
	for ii in RrfBoardMeasureRules.middle_count(length):
		_draw_cel(slot, FIRST_MIDDLE + ii % MIDDLE_KINDS, top)
		top += RrfBoardMeasureRules.MIDDLE_HEIGHT
	_draw_cel(slot, LONG_END if RrfBoardMeasureRules.has_long_end(length) else SHORT_END, top)

func _draw_cel(slot: int, frame: int, top: int) -> void:
	var event = _look.frame_front_cel(FIRST_TRACK, frame)
	images[slot].blit_rect_mask(_look_image, _look_image, _look.cel_regions[event.code], Vector2i(event.offset_x, top))

static func _empty_picture(model: TlcAnimationSheet) -> Image:
	var size = RrfAssets.BOARD_MEASURE_BOARD_SIZE
	return Image.create_empty(size.x, size.y, false, model.atlas_texture.get_image().get_format())
