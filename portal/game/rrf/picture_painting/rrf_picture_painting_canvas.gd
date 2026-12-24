class_name RrfPicturePaintingCanvas
extends RefCounted

const TRACK = 0
const HAND_FRAME = 1
const SPREAD_STEPS = 2

var node: TlcIndexedCanvas = null
var is_stroking = false
var _screen: RrfScreen = null
var _rules: RrfPicturePaintingRules = null
var _atlases: Dictionary = {}
var _blank = PackedByteArray()
var _brush: Image = null
var _last_point = Vector2i.ZERO
var _was_spreading = false

static func create(screen: RrfScreen, rules: RrfPicturePaintingRules) -> RrfPicturePaintingCanvas:
	var canvas = RrfPicturePaintingCanvas.new()
	canvas._screen = screen
	canvas._rules = rules
	canvas.node = TlcIndexedCanvas.new()
	canvas.node.position = Vector2(RrfAssets.PICTURE_PAINTING_CANVAS_RECT.position)
	screen.stage.stamp_layer.add_child(canvas.node)
	canvas.load_picture(PackedByteArray())
	canvas._blank = canvas.node.current_image().get_data()
	return canvas

static func canvas_point(point: Vector2i) -> Vector2i:
	return point - RrfAssets.PICTURE_PAINTING_CANVAS_RECT.position

func load_picture(pixels: PackedByteArray) -> void:
	is_stroking = false
	_was_spreading = false
	if pixels.is_empty() or not node.restore(pixels):
		node.load_blank(RrfAssets.PICTURE_PAINTING_CANVAS_RECT.size, RrfPicturePaintingRules.WHITE)

func serialize() -> PackedByteArray:
	return node.serialize()

func is_empty() -> bool:
	return node.current_image().get_data() == _blank

func cel(sheet_key: String, cel_index: int) -> Image:
	var sheet = _screen.stage.pack.sheet(sheet_key)
	if not _atlases.has(sheet_key):
		_atlases[sheet_key] = sheet.atlas_texture.get_image()
	return _atlases[sheet_key].get_region(sheet.cel_regions[cel_index])

func tool_picture(tool_number: int) -> Image:
	var sheet_key: String = RrfAssets.PICTURE_PAINTING_TOOL_SHEETS[tool_number]
	var event = _screen.stage.pack.sheet(sheet_key).frame_front_cel(TRACK, HAND_FRAME)
	return TlcIndexedCanvas.recolored(cel(sheet_key, event.code), RrfPicturePaintingRules.TINT_INDEX, RrfPicturePaintingRules.FIRST_COLOR_INDEX + _rules.color())

func stamp_picture() -> Image:
	return cel(RrfAssets.PICTURE_PAINTING_STAMP_SHEET, _rules.stamp())

func tip() -> Image:
	var held = _rules.held()
	var tip_number = 2 if held == RrfPicturePaintingRules.ERASER else held
	return TlcIndexedCanvas.recolored(cel(RrfAssets.PICTURE_PAINTING_TIP_SHEET, tip_number), RrfPicturePaintingRules.TIP_INDEX, _rules.ink())

func begin_stroke(point: Vector2i) -> void:
	_brush = tip()
	_last_point = canvas_point(point)
	node.stroke(_brush, _last_point, _last_point)
	is_stroking = true

func stroke_to(point: Vector2i) -> void:
	if not is_stroking:
		return
	var next_point = canvas_point(point)
	node.stroke(_brush, _last_point, next_point)
	_last_point = next_point

func end_stroke() -> void:
	if not is_stroking:
		return
	is_stroking = false
	note()

func print_stamp(corner: Vector2i) -> void:
	node.stamp(stamp_picture(), canvas_point(corner))
	note()

func start_fill(point: Vector2i) -> void:
	_was_spreading = node.start_spread(canvas_point(point), _rules.ink())

func is_filling() -> bool:
	return node.is_spreading()

func tick() -> void:
	if node.is_spreading():
		node.spread(_rules.takes_paint, SPREAD_STEPS)
	if _was_spreading and not node.is_spreading():
		_was_spreading = false
		note()

func stop_fill() -> void:
	node.stop_spread()
	_was_spreading = false

func note() -> void:
	_rules.note_canvas(is_empty())

func release() -> void:
	if is_instance_valid(node):
		node.get_parent().remove_child(node)
		node.free()
	node = null
