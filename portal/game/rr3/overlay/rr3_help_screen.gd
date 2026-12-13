class_name Rr3HelpScreen
extends Rr3PanelScreen

const PANEL_SIZE = Vector2i(480, 360)
const PREVIOUS_SPOT = "previous"
const DONE_SPOT = "done"
const NEXT_SPOT = "next"
const BUTTON_WIDTH = 144

var topic = 0
var page_index = 0
var title_block: TlcTextBlock = null
var page_block: TlcTextBlock = null
var text_rect = Rect2i()

func page_count() -> int:
	return maxi(module.help_pages(topic).size() - 1, 0)

func build() -> void:
	var pages = module.help_pages(topic)
	add_panel(PANEL_SIZE)
	var title_rect = row_rect(panel_rect.position.y + PADDING)
	title_block = add_text(pages[0], title_rect, style.text_ink)
	var button_top = panel_rect.end.y - PADDING - ROW_HEIGHT
	text_rect = Rect2i(title_rect.position.x, title_rect.end.y + SPACING, title_rect.size.x, button_top - title_rect.end.y - 2 * SPACING)
	page_block = style.plain_block(module.clean_text(pages[page_index + 1]), style.text_ink, text_rect.size.x, text_rect.position)
	canvas.add_child(page_block)
	var button_size = Vector2i(BUTTON_WIDTH, ROW_HEIGHT)
	var left = title_rect.position.x
	var stride = (title_rect.size.x - BUTTON_WIDTH) / 2
	if page_index > 0:
		add_button(PREVIOUS_SPOT, module.ui_text(Rr3Assets.UI_HELP_BACK), Rect2i(Vector2i(left, button_top), button_size))
	add_button(DONE_SPOT, module.ui_text(Rr3Assets.UI_HELP_DONE), Rect2i(Vector2i(left + stride, button_top), button_size))
	if page_index < page_count() - 1:
		add_button(NEXT_SPOT, module.ui_text(Rr3Assets.UI_HELP_NEXT), Rect2i(Vector2i(left + 2 * stride, button_top), button_size))

func on_hotspot(spot_name: String) -> void:
	match spot_name:
		PREVIOUS_SPOT:
			_turn(-1)
		NEXT_SPOT:
			_turn(1)
		DONE_SPOT:
			close()

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		close()
	elif keycode == KEY_ENTER or keycode == KEY_KP_ENTER:
		_turn(1)

func _turn(offset: int) -> void:
	var turned = clampi(page_index + offset, 0, page_count() - 1)
	if turned != page_index and not closing:
		page_index = turned
		rebuild()
