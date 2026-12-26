class_name RrsStoryEditor
extends RefCounted

signal changed

const MAX_LENGTH = 8000
const FIRST_PRINTABLE = 32
const DELETE_CODE = 127
const CURLY_QUOTES = {"\"": "“", "'": "‘"}

var text = ""
var caret = 0
var selection_end = 0
var box_size = Vector2i.ZERO
var line_height = 0
var lines: RrsStoryLines = null
var _font: TlcBitmapFont = null

static func create(font: TlcBitmapFont, size: Vector2i, height: int) -> RrsStoryEditor:
	var editor = RrsStoryEditor.new()
	editor._font = font
	editor.box_size = size
	editor.line_height = height
	editor.lines = editor._lay_out("")
	return editor

func restore(value: String, caret_index: int) -> void:
	_apply(_lay_out(_with_newlines(value).left(MAX_LENGTH)), caret_index)

func prefill(value: String) -> void:
	var story = _with_newlines(value)
	var first_break = story.find(RrsStoryLines.NEWLINE)
	var start = 0
	if first_break > 0 and story[first_break - 1] == RrsStoryLines.SPACE:
		start = first_break
	elif first_break >= 0:
		start = first_break + 1
	restore(story, start)

func has_selection() -> bool:
	return caret != selection_end

func selection() -> Vector2i:
	return Vector2i(mini(caret, selection_end), maxi(caret, selection_end))

func caret_offset() -> Vector2i:
	return lines.offset_of(caret)

func type_character(character: String) -> bool:
	if character.length() != 1:
		return false
	var code = character.unicode_at(0)
	if code < FIRST_PRINTABLE or code == DELETE_CODE:
		return false
	var typed = CURLY_QUOTES.get(character, character)
	if RrsMacRoman.code_of(typed.unicode_at(0)) == RrsMacRoman.UNKNOWN_CODE and typed != "?":
		return false
	return _insert(typed)

func handle_key(keycode: Key) -> bool:
	match keycode:
		KEY_BACKSPACE:
			_delete_backward()
		KEY_DELETE:
			_delete_forward()
		KEY_ENTER, KEY_KP_ENTER:
			_insert(RrsStoryLines.NEWLINE)
		KEY_LEFT:
			if caret > 0:
				_place(caret - 1)
		KEY_RIGHT:
			if caret < text.length():
				_place(caret + 1 if lines.is_visible(caret + 1) else caret)
		KEY_UP:
			_place_at(caret_offset())
		KEY_DOWN:
			_place_at(caret_offset() + Vector2i(0, line_height + line_height / 2))
		_:
			return false
	return true

func press(offset: Vector2i) -> void:
	_place_at(offset)

func drag(offset: Vector2i) -> void:
	var index = lines.index_at(offset)
	if index != RrsStoryLines.NOWHERE and index != selection_end:
		selection_end = index
		changed.emit()

func release() -> void:
	var ordered = selection()
	caret = ordered.x
	selection_end = ordered.y

func _insert(character: String) -> bool:
	if text.length() >= MAX_LENGTH:
		return false
	var ordered = selection()
	var laid_out = _lay_out(text.left(ordered.x) + character + text.substr(ordered.y))
	if not laid_out.is_visible(ordered.x + 1):
		return false
	_apply(laid_out, ordered.x + 1)
	return true

func _delete_backward() -> void:
	var ordered = selection()
	if has_selection():
		_remove(ordered.x, ordered.y)
	elif caret > 0:
		_remove(caret - 1, caret)

func _delete_forward() -> void:
	var ordered = selection()
	if has_selection():
		_remove(ordered.x, ordered.y)
	elif caret < text.length():
		_remove(caret, caret + 1)

func _remove(from: int, to: int) -> void:
	_apply(_lay_out(text.left(from) + text.substr(to)), from)

func _place_at(offset: Vector2i) -> void:
	var index = lines.index_at(offset)
	if index != RrsStoryLines.NOWHERE:
		_place(index)

func _place(index: int) -> void:
	caret = clampi(index, 0, text.length())
	selection_end = caret
	changed.emit()

func _apply(laid_out: RrsStoryLines, caret_index: int) -> void:
	lines = laid_out
	text = laid_out.text
	_place(caret_index)

func _lay_out(value: String) -> RrsStoryLines:
	return RrsStoryLines.create(_font, value, box_size, line_height)

func _with_newlines(value: String) -> String:
	return value.replace("\r\n", RrsStoryLines.NEWLINE).replace("\r", RrsStoryLines.NEWLINE)
