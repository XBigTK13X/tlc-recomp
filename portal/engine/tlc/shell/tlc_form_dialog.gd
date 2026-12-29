class_name TlcFormDialog
extends TlcShellScreen

signal answered(button_name: String)
signal close_requested

const BACKDROP_SPOT = "backdrop"
const BUTTON_PREFIX = "button:"

var style: TlcDialogStyle = null
var message_runs: Array[TlcTextBlock.Run] = []
var column_headers: Array = []
var default_button = ""
var cancel_button = ""
var panel_rect = Rect2i()
var message_block: TlcTextBlock = null
var canvas: Node2D = null
var _buttons: Array[Dictionary] = []
var _groups: Array[TlcRadioGroup] = []
var _answered = false

static func create(dialog_style: TlcDialogStyle, runs: Array[TlcTextBlock.Run] = []) -> TlcFormDialog:
	var dialog = TlcFormDialog.new()
	dialog.style = dialog_style
	dialog.message_runs = runs
	dialog.freezes_screens_below = true
	return dialog

func add_button(button_name: String, text: String) -> void:
	_buttons.append({"name": button_name, "text": text})

func add_radio_group(group_name: String, options: Array, selected: int = 0, label: String = "", horizontal: bool = false) -> TlcRadioGroup:
	var group = TlcRadioGroup.new()
	group.name = group_name
	group.options = options
	group.label = label
	group.horizontal = horizontal
	group.select(selected)
	_groups.append(group)
	return group

func selected_option(group_name: String) -> int:
	for group in _groups:
		if group.name == group_name:
			return group.selected
	return -1

func button_spot(button_name: String) -> String:
	return BUTTON_PREFIX + button_name

func enter() -> void:
	canvas = Node2D.new()
	canvas.name = "Dialog"
	stage.add_overlay_node(canvas, layer_base)
	hotspots.add_rect(BACKDROP_SPOT, full_screen())
	_build()

func exit() -> void:
	if canvas != null:
		canvas.free()
		canvas = null
		message_block = null

func on_hotspot(spot_name: String) -> void:
	if spot_name.begins_with(BUTTON_PREFIX):
		answer(spot_name.trim_prefix(BUTTON_PREFIX))
		return
	for group in _groups:
		for ii in group.options.size():
			if group.spot_name(ii) == spot_name:
				group.select(ii)

func on_key(keycode: Key) -> void:
	if keycode == KEY_ENTER or keycode == KEY_KP_ENTER:
		answer(default_button)
	elif keycode == KEY_ESCAPE:
		answer(cancel_button)

func answer(button_name: String) -> void:
	if _answered or button_name == "":
		return
	_answered = true
	hotspots.input_locked = true
	answered.emit(button_name)
	close_requested.emit()

func _build() -> void:
	if _buttons.size() == 1:
		if default_button == "":
			default_button = _buttons[0].name
		if cancel_button == "":
			cancel_button = _buttons[0].name
	var widest_content = style.maximum_size.x - 2 * style.padding
	var needed = maxi(_button_row_width(), _groups_width())
	var content_width = clampi(maxi(needed, style.panel_width - 2 * style.padding), 0, widest_content)
	if _content_height(content_width) > style.maximum_size.y:
		content_width = widest_content
	var panel_size = Vector2i(content_width + 2 * style.padding, _content_height(content_width))
	if panel_size.y > style.maximum_size.y:
		push_error("TlcFormDialog: the content does not fit " + str(style.maximum_size))
	panel_rect = Rect2i((stage.native_size - panel_size) / 2, panel_size)
	_add_box(panel_rect, style.panel_ink, style.border_ink, style.border)
	var top = panel_rect.position + Vector2i(style.padding, style.padding)
	if not message_runs.is_empty():
		message_block = style.block(message_runs, content_width, top)
		canvas.add_child(message_block)
		top.y += message_block.text_size().y + style.spacing
	if not _groups.is_empty():
		top.y = _add_groups(top, content_width) + style.spacing
	_add_buttons(top, content_width)

func _content_height(content_width: int) -> int:
	var sections: Array = []
	if not message_runs.is_empty():
		var measured = style.block(message_runs, content_width, Vector2i.ZERO)
		sections.append(measured.text_size().y)
		measured.free()
	if not _groups.is_empty():
		var height = style.line_advance() if not column_headers.is_empty() else 0
		for group in _groups:
			height += _group_height(group)
		sections.append(height)
	if not _buttons.is_empty():
		var rows = 1 if _button_row_width() <= content_width else _buttons.size()
		sections.append(rows * style.minimum_target + (rows - 1) * style.spacing)
	var total = 2 * style.padding + maxi(sections.size() - 1, 0) * style.spacing
	for section in sections:
		total += section
	return total

func _button_width(text: String) -> int:
	return maxi(style.minimum_button_width, style.text_width(text) + 2 * style.padding)

func _button_row_width() -> int:
	var width = maxi(_buttons.size() - 1, 0) * style.spacing
	for button in _buttons:
		width += _button_width(button.text)
	return width

func _label_column_width() -> int:
	var width = 0
	for group in _groups:
		if group.horizontal and group.label != "":
			width = maxi(width, style.text_width(group.label) + style.mark_gap)
	return width

func _option_width(text: String) -> int:
	return style.mark_size + 2 * style.mark_gap + style.text_width(text)

func _cell_width() -> int:
	var width = style.minimum_target
	for group in _groups:
		if group.horizontal:
			for option in group.options:
				width = maxi(width, _option_width(option))
	for header in column_headers:
		width = maxi(width, style.text_width(header) + style.mark_gap)
	return width

func _groups_width() -> int:
	var width = 0
	for group in _groups:
		if group.horizontal:
			width = maxi(width, _label_column_width() + group.options.size() * _cell_width())
		else:
			width = maxi(width, style.text_width(group.label))
			for option in group.options:
				width = maxi(width, _option_width(option))
	return width

func _row_height(text: String) -> int:
	var lines = text.replace("\r\n", "\n").replace("\r", "\n").split("\n").size()
	return maxi(style.minimum_target, lines * style.line_advance())

func _group_height(group: TlcRadioGroup) -> int:
	if group.horizontal:
		return _row_height(group.label)
	var height = style.line_advance() if group.label != "" else 0
	for option in group.options:
		height += _row_height(option)
	return height

func _add_groups(top: Vector2i, content_width: int) -> int:
	var row_top = top.y
	var label_width = _label_column_width()
	var cell_width = _cell_width()
	if not column_headers.is_empty():
		for ii in column_headers.size():
			_add_text(column_headers[ii], Rect2i(top.x + label_width + ii * cell_width, row_top, cell_width, style.line_advance()), style.text_ink, false)
		row_top += style.line_advance()
	for group in _groups:
		group.dots.clear()
		if group.horizontal:
			var height = _row_height(group.label)
			if group.label != "":
				_add_text(group.label, Rect2i(top.x, row_top, label_width, height), style.text_ink, false)
			for ii in group.options.size():
				_add_option(group, ii, Rect2i(top.x + label_width + ii * cell_width, row_top, cell_width, height))
			row_top += height
		else:
			if group.label != "":
				_add_text(group.label, Rect2i(top.x, row_top, content_width, style.line_advance()), style.text_ink, false)
				row_top += style.line_advance()
			for ii in group.options.size():
				var height = _row_height(group.options[ii])
				_add_option(group, ii, Rect2i(top.x, row_top, content_width, height))
				row_top += height
		group.select(group.selected)
	return row_top

func _add_option(group: TlcRadioGroup, option_index: int, cell: Rect2i) -> void:
	var mark_rect = Rect2i(cell.position.x + style.mark_gap, cell.position.y + (cell.size.y - style.mark_size) / 2, style.mark_size, style.mark_size)
	canvas.add_child(TlcRadioMark.create_mark(mark_rect, style.mark_ink, false))
	var dot = TlcRadioMark.create_mark(mark_rect.grow(-4), style.mark_ink, true)
	canvas.add_child(dot)
	group.dots.append(dot)
	var text_left = mark_rect.end.x + style.mark_gap
	_add_text(group.options[option_index], Rect2i(text_left, cell.position.y, maxi(cell.end.x - text_left, 0), cell.size.y), style.text_ink, false)
	hotspots.add_rect(group.spot_name(option_index), cell)

func _add_buttons(top: Vector2i, content_width: int) -> void:
	var stacked = _button_row_width() > content_width
	var point = top
	if not stacked:
		point.x += (content_width - _button_row_width()) / 2
	for button in _buttons:
		var width = content_width if stacked else _button_width(button.text)
		var rect = Rect2i(point, Vector2i(width, style.minimum_target))
		var thickness = style.default_border if button.name == default_button else style.border
		_add_box(rect, style.button_ink, style.button_border_ink, thickness)
		_add_text(button.text, rect, style.button_text_ink, true)
		hotspots.add_rect(button_spot(button.name), rect)
		if stacked:
			point.y += style.minimum_target + style.spacing
		else:
			point.x += width + style.spacing

func _add_box(rect: Rect2i, fill_ink: int, edge_ink: int, thickness: int) -> void:
	canvas.add_child(TlcInkRect.create(rect, edge_ink, true))
	canvas.add_child(TlcInkRect.create(rect.grow(-thickness), fill_ink, true))

func _add_text(text: String, rect: Rect2i, ink: int, centered: bool) -> void:
	if text == "":
		return
	var block = style.plain_block(text, ink, rect.size.x, rect.position, centered)
	block.place(rect.position + Vector2i(0, (rect.size.y - block.text_size().y) / 2))
	canvas.add_child(block)
