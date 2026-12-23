class_name TlcRosterView
extends Node2D

class Style:
	extends RefCounted

	var bar = Rect2i()
	var bar_ink = 0
	var text_origin = Vector2i.ZERO
	var row_stride = 0
	var row_ink = 0
	var typed_ink = 0
	var completion_ink = 0

const OPAQUE = 255

var font: TlcBitmapFont = null
var style: Style = null
var bar: Sprite2D = null
var row_labels: Array[TlcTextLabel] = []

static func create(view_font: TlcBitmapFont, view_style: Style) -> TlcRosterView:
	var view = TlcRosterView.new()
	view.font = view_font
	view.style = view_style
	view._style_bar()
	return view

func _init() -> void:
	name = "RosterView"
	use_parent_material = true
	bar = Sprite2D.new()
	bar.name = "HighlightBar"
	bar.centered = false
	bar.use_parent_material = true
	bar.visible = false
	add_child(bar)

func show_roster(roster: TlcSignInRoster) -> void:
	for label in row_labels:
		remove_child(label)
		label.free()
	row_labels.clear()
	bar.visible = false
	var visible_names = roster.visible_names()
	for row in visible_names.size():
		var row_name: String = visible_names[row]
		var baseline = style.text_origin + Vector2i(0, row * style.row_stride)
		if row != roster.highlighted_row():
			_add_label(row_name, style.row_ink, baseline)
			continue
		bar.position = Vector2(style.bar.position + Vector2i(0, row * style.row_stride))
		bar.visible = true
		var typed = roster.typed_prefix()
		if typed != "":
			_add_label(typed, style.typed_ink, baseline)
		var completion = row_name.substr(typed.length())
		if completion != "":
			_add_label(completion, style.completion_ink, baseline + Vector2i(font.measure(typed), 0))

func label_texts() -> Array:
	var texts: Array = []
	for label in row_labels:
		texts.append([label.text, label.ink])
	return texts

func _style_bar() -> void:
	var pixel = Image.create_from_data(1, 1, false, Image.FORMAT_LA8, PackedByteArray([style.bar_ink, OPAQUE]))
	bar.texture = ImageTexture.create_from_image(pixel)
	bar.scale = Vector2(style.bar.size)

func _add_label(text: String, ink: int, baseline: Vector2i) -> void:
	var label = TlcTextLabel.create(font, text, ink, baseline)
	row_labels.append(label)
	add_child(label)
