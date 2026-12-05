extends Node2D

const OPAQUE = 255

var font: TlcBitmapFont = null
var bar: Sprite2D = null
var row_labels: Array[TlcTextLabel] = []

static func create(view_font: TlcBitmapFont) -> Node2D:
	var view = new()
	view.font = view_font
	return view

func _init() -> void:
	name = "RosterView"
	use_parent_material = true
	bar = Sprite2D.new()
	bar.name = "HighlightBar"
	bar.centered = false
	bar.use_parent_material = true
	var pixel = Image.create_from_data(1, 1, false, Image.FORMAT_LA8, PackedByteArray([Rr1Assets.SIGN_IN_ROSTER_BAR_INK, OPAQUE]))
	bar.texture = ImageTexture.create_from_image(pixel)
	bar.scale = Vector2(Rr1Assets.SIGN_IN_ROSTER_BAR.size)
	bar.visible = false
	add_child(bar)

func show_roster(roster: Rr1SignInRoster) -> void:
	for label in row_labels:
		remove_child(label)
		label.free()
	row_labels.clear()
	bar.visible = false
	var visible_names = roster.visible_names()
	for row in visible_names.size():
		var row_name: String = visible_names[row]
		var baseline = Rr1Assets.SIGN_IN_ROSTER_TEXT_ORIGIN + Vector2i(0, row * Rr1Assets.SIGN_IN_ROSTER_ROW_STRIDE)
		if row != roster.highlighted_row():
			_add_label(row_name, Rr1Assets.SIGN_IN_ROSTER_INK, baseline)
			continue
		bar.position = Vector2(Rr1Assets.SIGN_IN_ROSTER_BAR.position + Vector2i(0, row * Rr1Assets.SIGN_IN_ROSTER_ROW_STRIDE))
		bar.visible = true
		var typed = roster.typed
		if typed != "":
			_add_label(typed, Rr1Assets.SIGN_IN_TYPED_INK, baseline)
		var completion = row_name.substr(typed.length())
		if completion != "":
			_add_label(completion, Rr1Assets.SIGN_IN_COMPLETION_INK, baseline + Vector2i(font.measure(typed), 0))

func label_texts() -> Array:
	var texts: Array = []
	for label in row_labels:
		texts.append([label.text, label.ink])
	return texts

func _add_label(text: String, ink: int, baseline: Vector2i) -> void:
	var label = TlcTextLabel.create(font, text, ink, baseline)
	row_labels.append(label)
	add_child(label)
