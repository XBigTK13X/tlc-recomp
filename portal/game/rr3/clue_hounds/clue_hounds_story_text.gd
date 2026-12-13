class_name Rr3ClueHoundsStoryText
extends RefCounted

var screen: Rr3Screen = null
var root: Node2D = null
var regions: Array[Rect2i] = []
var labels: Array[TlcTextLabel] = []
var highlights: Array[TlcInkRect] = []
var underlines: Array[TlcInkRect] = []
var _back: Node2D = null
var _front: Node2D = null

static func create(text_screen: Rr3Screen, holder: Node2D) -> Rr3ClueHoundsStoryText:
	var story_text = Rr3ClueHoundsStoryText.new()
	story_text.screen = text_screen
	story_text.root = holder
	story_text._back = story_text._layer()
	story_text._front = story_text._layer()
	return story_text

func show_sentence(sentence: Rr3ClueHoundsSentence) -> void:
	clear()
	var font = screen.stage.pack.font(Rr3Assets.FONT)
	var space = font.measure(" ")
	var origin = Rr3Assets.CLUE_HOUNDS_TEXT_ORIGIN
	var pen = origin
	for word in sentence.words:
		var shown = str(word.text)
		var tail = str(word.tail)
		var width = font.measure(shown + tail)
		if pen.x > origin.x:
			if pen.x + space + width >= Rr3Assets.CLUE_HOUNDS_TEXT_WRAP_X:
				pen = Vector2i(origin.x, pen.y + font.line_height())
			else:
				pen.x += space
		var baseline = pen + Vector2i(0, font.ascent())
		regions.append(Rect2i(pen.x - space / 2, pen.y, font.measure(shown) + space, font.line_height()))
		labels.append(_label(font, shown, baseline))
		if tail != "":
			_label(font, tail, baseline + Vector2i(font.measure(shown), 0))
		pen.x += width

func mark(selected: Array[bool]) -> void:
	_free_all(highlights)
	for ii in labels.size():
		var marked = ii < selected.size() and selected[ii]
		var ink = Rr3Assets.CLUE_HOUNDS_TEXT_INK
		if marked:
			ink = Rr3Assets.CLUE_HOUNDS_HIGHLIGHT_REMAP[ink]
			var box = regions[ii]
			box.position.x -= Rr3Assets.CLUE_HOUNDS_HIGHLIGHT_SHIFT
			highlights.append(_rect(box, Rr3Assets.CLUE_HOUNDS_TEXT_INK))
		labels[ii].set_ink(ink)

func underline(words: Array[int]) -> void:
	_free_all(underlines)
	for ii in words:
		var box = regions[ii]
		var thickness = Rr3Assets.CLUE_HOUNDS_FOCUS_THICKNESS
		underlines.append(_rect(Rect2i(box.position.x, box.end.y - thickness, box.size.x, thickness), Rr3Assets.CLUE_HOUNDS_FOCUS_INK))

func clear() -> void:
	regions.clear()
	labels.clear()
	highlights.clear()
	underlines.clear()
	for layer in [_back, _front]:
		for node in layer.get_children():
			layer.remove_child(node)
			node.free()

func _layer() -> Node2D:
	var layer = Node2D.new()
	layer.use_parent_material = true
	root.add_child(layer)
	return layer

func _label(font: TlcBitmapFont, text: String, point: Vector2i) -> TlcTextLabel:
	var label = TlcTextLabel.create(font, text, Rr3Assets.CLUE_HOUNDS_TEXT_INK, point)
	label.use_parent_material = true
	_front.add_child(label)
	return label

func _rect(box: Rect2i, ink: int) -> TlcInkRect:
	var rect = TlcInkRect.create(box, ink, true)
	rect.use_parent_material = true
	_back.add_child(rect)
	return rect

func _free_all(rects: Array[TlcInkRect]) -> void:
	for rect in rects:
		_back.remove_child(rect)
		rect.free()
	rects.clear()
