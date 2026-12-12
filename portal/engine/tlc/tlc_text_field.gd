class_name TlcTextField
extends TlcTextLabel

signal key_accepted
signal submitted(value: String)
signal cancelled

const FIRST_PRINTABLE = 32
const LAST_PRINTABLE = 126
const DEFAULT_CARET_SIZE = Vector2i(13, 19)
const DEFAULT_CARET_GAP = 3
const DEFAULT_BLINK_TICKS = 2

var max_length = 0
var max_width = 0
var caret_size = DEFAULT_CARET_SIZE
var caret_offset = Vector2i.ZERO
var blink_ticks = DEFAULT_BLINK_TICKS
var caret: TlcInkRect = null
var _ticks_in_phase = 0
var _keyboard_host: TlcGameHost = null

static func create_field(field_font: TlcBitmapFont, field_ink: int, point: Vector2i, length_limit: int, width_limit: int) -> TlcTextField:
	var field = TlcTextField.new()
	field.font = field_font
	field.ink = field_ink
	field.anchor_point = point
	field.max_length = length_limit
	field.max_width = width_limit
	field.caret_offset = Vector2i(DEFAULT_CARET_GAP, -field_font.ascent())
	field.caret = TlcInkRect.create(Rect2i(Vector2i.ZERO, field.caret_size), field_ink, true)
	field.add_child(field.caret)
	field.refresh()
	return field

func refresh() -> void:
	super.refresh()
	_place_caret()

func caret_rect() -> Rect2i:
	return Rect2i(anchor_point + Vector2i(measure(text) + caret_offset.x, caret_offset.y), caret_size)

func set_caret(size_value: Vector2i, offset_value: Vector2i) -> void:
	caret_size = size_value
	caret_offset = offset_value
	_place_caret()

func tick() -> void:
	_ticks_in_phase += 1
	if _ticks_in_phase >= blink_ticks:
		_ticks_in_phase = 0
		caret.visible = not caret.visible

func handle_key(keycode: Key) -> bool:
	match keycode:
		KEY_BACKSPACE:
			if not text.is_empty():
				set_text(text.left(-1))
				key_accepted.emit()
		KEY_ENTER, KEY_KP_ENTER:
			key_accepted.emit()
			submitted.emit(text)
		KEY_ESCAPE:
			cancelled.emit()
		_:
			return false
	return true

func handle_character(character: String) -> bool:
	if character.length() != 1:
		return false
	var code = character.unicode_at(0)
	if code < FIRST_PRINTABLE or code > LAST_PRINTABLE:
		return false
	if text.length() >= max_length or measure(text) >= max_width:
		return false
	set_text(text + character)
	key_accepted.emit()
	return true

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

func _place_caret() -> void:
	if caret == null or font == null:
		return
	var rect = caret_rect()
	rect.position -= Vector2i(position)
	caret.place(rect)
