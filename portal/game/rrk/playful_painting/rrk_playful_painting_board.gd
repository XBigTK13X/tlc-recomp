class_name RrkPlayfulPaintingBoard
extends RefCounted

const NORMAL_CEL = 0
const HIGHLIGHT_CEL = 1

var screen: RrkCampScreen = null
var rules: RrkPlayfulPaintingRules = null
var colors: Array = []
var eraser: RrkAnimationPlayer = null
var exit_sign: RrkAnimationPlayer = null
var print_button: RrkAnimationPlayer = null
var left_arrow: RrkAnimationPlayer = null
var right_arrow: RrkAnimationPlayer = null
var canvases: Dictionary = {}
var _clean_pictures: Dictionary = {}

func _init(owner_screen: RrkCampScreen, board_rules: RrkPlayfulPaintingRules) -> void:
	screen = owner_screen
	rules = board_rules
	screen.show_scene(RrkAssets.PAINT_PALETTE, RrkAssets.PAINT_BACKGROUND)
	for ii in RrkAssets.PAINT_COLOR_NUMBERS.size():
		colors.append(_button(RrkAssets.paint_key(RrkAssets.PAINT_COLOR_NUMBERS[ii]), color_position(ii + 1)))
	eraser = _button(RrkAssets.PAINT_ERASER, RrkAssets.PAINT_ERASER_POSITION)
	exit_sign = _button(RrkAssets.PAINT_EXIT, RrkAssets.PAINT_EXIT_POSITION)
	print_button = _button(RrkAssets.PAINT_PRINT, RrkAssets.PAINT_PRINT_POSITION)
	left_arrow = _button(RrkAssets.PAINT_LEFT, RrkAssets.PAINT_LEFT_POSITION)
	right_arrow = _button(RrkAssets.PAINT_RIGHT, RrkAssets.PAINT_RIGHT_POSITION)
	show_picture()

static func color_position(number: int) -> Vector2i:
	var slot = number - 1
	var column_count = RrkAssets.PAINT_COLOR_COLUMNS.size()
	@warning_ignore("integer_division")
	var row = slot / column_count
	return Vector2i(RrkAssets.PAINT_COLOR_COLUMNS[slot % column_count], RrkAssets.PAINT_COLOR_ROWS[row])

static func button_rect(button: RrkAnimationPlayer) -> Rect2i:
	return Rect2i(button.placed_position(), button.cel_regions[NORMAL_CEL].size)

func picture_rect() -> Rect2i:
	return Rect2i(RrkAssets.PAINT_PICTURE_POSITION, canvas().canvas_size)

func canvas() -> TlcIndexedCanvas:
	return canvases[rules.picture]

func show_picture() -> void:
	for number in canvases:
		canvases[number].visible = false
	if not canvases.has(rules.picture):
		_build_canvas()
	canvas().visible = true

func highlight(button: RrkAnimationPlayer, lit: bool) -> void:
	button.show_cel(HIGHLIGHT_CEL if lit else NORMAL_CEL)

func fill(point: Vector2i) -> bool:
	var local = point - RrkAssets.PAINT_PICTURE_POSITION
	var index = rules.fill_index()
	if not canvas().fill(local, index, RrkPlayfulPaintingRules.BORDER_INDEX):
		return false
	rules.record_fill(local, index, canvas().last_fill_contains)
	return true

func erase() -> void:
	canvas().restore(_clean_pictures[rules.picture])
	rules.erase()

func free_canvases() -> void:
	for number in canvases:
		var shown: TlcIndexedCanvas = canvases[number]
		shown.get_parent().remove_child(shown)
		shown.free()
	canvases.clear()
	_clean_pictures.clear()

func _button(sheet_key: String, position: Vector2i) -> RrkAnimationPlayer:
	var button = screen.load_sheet(sheet_key, RrkAssets.PAINT_BUTTON_LAYER)
	button.set_placed_position(position)
	return button

func _build_canvas() -> void:
	var source = RrkSheetLoader.player(screen.module.host.pack, RrkAssets.paint_key(RrkAssets.PAINT_FIRST_PICTURE_NUMBER + rules.picture), null)
	var built = TlcIndexedCanvas.new()
	built.load_from_image(source.atlas_image, source.cel_regions[NORMAL_CEL])
	source.free()
	built.position = Vector2(RrkAssets.PAINT_PICTURE_POSITION)
	built.z_index = screen.layer_base + RrkAssets.PAINT_PICTURE_LAYER
	screen.stage.actor_layer.add_child(built)
	canvases[rules.picture] = built
	_clean_pictures[rules.picture] = built.serialize()
	for record in rules.fills_of(rules.picture):
		built.fill(Vector2i(record[1], record[2]), record[3], RrkPlayfulPaintingRules.BORDER_INDEX)
