class_name Rr3PanelScreen
extends Rr3Screen

const BACKDROP_SPOT = "backdrop"
const PADDING = 16
const SPACING = 8
const ROW_HEIGHT = 32
const COLUMN_COUNT = 2

var style: TlcDialogStyle = null
var canvas: Node2D = null
var panel_rect = Rect2i()
var closing = false

func _init() -> void:
	freezes_screens_below = true

func enter() -> void:
	style = Rr3QuestionDialog.style_for(stage.pack, stage.palette_key)
	canvas = Node2D.new()
	stage.add_overlay_node(canvas, layer_base)
	rebuild()

func exit() -> void:
	if canvas != null:
		canvas.free()
		canvas = null

func build() -> void:
	pass

func rebuild() -> void:
	for child in canvas.get_children():
		child.free()
	hotspots.clear()
	hotspots.add_rect(BACKDROP_SPOT, FULL_SCREEN)
	build()

func close(after: Callable = Callable()) -> void:
	if closing:
		return
	closing = true
	hotspots.input_locked = true
	module.close_overlay(after)

func add_panel(panel_size: Vector2i) -> void:
	panel_rect = Rect2i((TlcStage.NATIVE_SIZE - panel_size) / 2, panel_size)
	add_box(panel_rect, style.panel_ink, style.border)

func add_box(rect: Rect2i, fill_ink: int, thickness: int) -> void:
	canvas.add_child(TlcInkRect.create(rect, style.border_ink, true))
	canvas.add_child(TlcInkRect.create(rect.grow(-thickness), fill_ink, true))

func add_text(text: String, rect: Rect2i, ink: int, centered: bool = true) -> TlcTextBlock:
	var block = style.plain_block(text, ink, rect.size.x, rect.position, centered)
	block.place(rect.position + Vector2i(0, maxi(rect.size.y - block.text_size().y, 0) / 2))
	canvas.add_child(block)
	return block

func add_button(spot_name: String, text: String, rect: Rect2i, chosen: bool = false) -> void:
	add_box(rect, style.text_ink if chosen else style.button_ink, style.border)
	add_text(text, rect, style.button_ink if chosen else style.button_text_ink)
	hotspots.add_rect(spot_name, rect)

func column_rect(top: int, column: int) -> Rect2i:
	var width = (panel_rect.size.x - 2 * PADDING - (COLUMN_COUNT - 1) * SPACING) / COLUMN_COUNT
	return Rect2i(panel_rect.position.x + PADDING + column * (width + SPACING), top, width, ROW_HEIGHT)

func row_rect(top: int) -> Rect2i:
	return Rect2i(panel_rect.position.x + PADDING, top, panel_rect.size.x - 2 * PADDING, ROW_HEIGHT)

static func rows_height(row_count: int) -> int:
	return 2 * PADDING + row_count * ROW_HEIGHT + (row_count - 1) * SPACING
