class_name RrsStoryView
extends Node2D

signal caret_changed(point: Vector2i, shown: bool)

const BASELINE_RISE = 4
const PAPER_INK = 73
const RULE_INK = 247
const SELECTION_INK = 249
const TEXT_INK = 0

var editor: RrsStoryEditor = null
var box = Rect2i()
var selecting = false
var _font: TlcBitmapFont = null
var _selections: Array[TlcInkRect] = []
var _line_sprites: Array[Sprite2D] = []
var _line_texts = PackedStringArray()
var _keyboard_host: TlcGameHost = null

static func create(font: TlcBitmapFont, box_rect: Rect2i, line_height: int) -> RrsStoryView:
	var view = RrsStoryView.new()
	view._font = font
	view.box = box_rect
	view.position = Vector2(box_rect.position)
	view.editor = RrsStoryEditor.create(font, box_rect.size, line_height)
	view._build()
	view.editor.changed.connect(view.refresh)
	view.refresh()
	return view

func _init() -> void:
	use_parent_material = true

func caret_point() -> Vector2i:
	return box.position + editor.caret_offset()

func caret_shown() -> bool:
	return not editor.has_selection()

func refresh() -> void:
	var lines = editor.lines
	var ordered = editor.selection()
	for ii in _line_sprites.size():
		var shown = ii < lines.visible_count()
		_show_line(ii, lines.line_text(ii) if shown else "")
		var rect = lines.selection_rect(ii, ordered.x, ordered.y) if shown and editor.has_selection() else Rect2i()
		if rect != _selections[ii].rect:
			_selections[ii].place(rect)
	caret_changed.emit(caret_point(), caret_shown())

func handle_key_event(event: InputEventKey) -> bool:
	if not event.pressed or event.meta_pressed or event.ctrl_pressed != event.alt_pressed:
		return false
	if editor.handle_key(event.keycode):
		return true
	if event.unicode < RrsStoryEditor.FIRST_PRINTABLE or event.unicode == RrsStoryEditor.DELETE_CODE:
		return false
	editor.type_character(String.chr(event.unicode))
	return true

func handle_pointer(event: InputEventMouse) -> bool:
	var offset = Vector2i(event.position.floor()) - box.position
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return false
		if event.pressed:
			return _press(offset)
		return _release()
	if event is InputEventMouseMotion and selecting:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT == 0:
			return _release()
		editor.drag(offset)
		return true
	return false

func open_keyboard(host: TlcGameHost) -> void:
	_keyboard_host = host
	host.set_text_entry(true)
	host.request_text_entry()

func close_keyboard() -> void:
	if _keyboard_host == null:
		return
	var host = _keyboard_host
	_keyboard_host = null
	if is_instance_valid(host):
		host.set_text_entry(false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE or what == NOTIFICATION_PREDELETE:
		close_keyboard()

func _press(offset: Vector2i) -> bool:
	if not Rect2i(Vector2i.ZERO, box.size).has_point(offset):
		return false
	selecting = true
	editor.press(offset)
	if is_instance_valid(_keyboard_host):
		_keyboard_host.request_text_entry()
	return true

func _release() -> bool:
	if not selecting:
		return false
	selecting = false
	editor.release()
	return true

func _build() -> void:
	add_child(TlcInkRect.create(Rect2i(Vector2i.ZERO, box.size), PAPER_INK, true))
	var line_height = editor.line_height
	for ii in editor.lines.line_limit:
		var rule = Rect2i(RrsStoryLines.SIDE_MARGIN, (ii + 1) * line_height, editor.lines.width_limit + 1, 1)
		add_child(TlcInkRect.create(rule, RULE_INK, true))
	for ii in editor.lines.line_limit:
		var shade = TlcInkRect.create(Rect2i(), SELECTION_INK, true)
		_selections.append(shade)
		add_child(shade)
	for ii in editor.lines.line_limit:
		var sprite = Sprite2D.new()
		sprite.centered = false
		sprite.use_parent_material = true
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_line_sprites.append(sprite)
		_line_texts.append("")
		add_child(sprite)

func _show_line(line: int, value: String) -> void:
	if value == _line_texts[line]:
		return
	_line_texts[line] = value
	var sprite = _line_sprites[line]
	if value.is_empty():
		sprite.texture = null
		return
	var glyphs = ""
	for code in RrsMacRoman.codes(value):
		glyphs += String.chr(code)
	var rendered = TlcRenderedText.render(_font, glyphs, TEXT_INK, false)
	var baseline = (line + 1) * editor.line_height - BASELINE_RISE
	sprite.texture = rendered.texture
	sprite.position = Vector2(Vector2i(RrsStoryLines.SIDE_MARGIN, baseline) - rendered.anchor)
