extends RefCounted

const BACKGROUND_COLOR = Color(0.07, 0.09, 0.14)
const TITLE_FONT_SIZE = 40
const BODY_FONT_SIZE = 24
const BUTTON_FONT_SIZE = 28
const BUTTON_MINIMUM_SIZE = Vector2(240, 72)
const PAGE_MARGIN = 32

static func add_background(parent: Control) -> void:
	var background = ColorRect.new()
	background.color = BACKGROUND_COLOR
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(background)

static func add_page(parent: Control) -> VBoxContainer:
	var margin = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, PAGE_MARGIN)
	parent.add_child(margin)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 24)
	margin.add_child(column)
	return column

static func add_title(parent: Control, text: String) -> Label:
	var title = Label.new()
	title.text = text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	parent.add_child(title)
	return title

static func add_body(parent: Control, text: String) -> Label:
	var body = Label.new()
	body.text = text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	parent.add_child(body)
	return body

static func add_button_row(parent: Control) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	parent.add_child(row)
	return row

static func add_button(parent: Control, text: String, action: Callable) -> Button:
	var button = Button.new()
	button.text = text
	button.name = text.replace(" ", "") + "Button"
	button.custom_minimum_size = BUTTON_MINIMUM_SIZE
	button.add_theme_font_size_override("font_size", BUTTON_FONT_SIZE)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
