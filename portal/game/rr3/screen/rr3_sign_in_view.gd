class_name Rr3SignInView
extends Node2D

enum SignInButton { NONE = -1, CANCEL = 0, NEW = 1, START = 2 }

const LABEL_NAMES = [Rr3Assets.UI_SIGN_IN_CANCEL, Rr3Assets.UI_SIGN_IN_NEW, Rr3Assets.UI_SIGN_IN_START]

var pack: TlcPack = null
var exit_control: Sprite2D = null
var sound_control: Sprite2D = null
var exit_pressed = false
var sound_on = true
var pressed_button = SignInButton.NONE
var button_enabled = [false, false, false]
var button_fills: Array[TlcInkRect] = []
var button_edges: Array = []
var button_labels: Array[TlcTextLabel] = []
var _controls: TlcAnimationSheet = null

static func create(view_pack: TlcPack) -> Rr3SignInView:
	var view = Rr3SignInView.new()
	view.pack = view_pack
	view._build()
	return view

static func button_hit_rect(button: SignInButton) -> Rect2i:
	var box: Rect2i = Rr3Assets.SIGN_IN_BUTTON_RECTS[button]
	return Rect2i(box.position + Rr3Assets.SIGN_IN_BUTTON_HIT_ORIGIN, box.size + Rr3Assets.SIGN_IN_BUTTON_HIT_GROWTH)

func _init() -> void:
	name = "SignInView"
	use_parent_material = true

func show_exit_pressed(pressed: bool) -> void:
	exit_pressed = pressed
	_show_cel(exit_control, Rr3Assets.SIGN_IN_EXIT_PRESSED_CEL if pressed else Rr3Assets.SIGN_IN_EXIT_CEL)

func show_sound(enabled: bool) -> void:
	sound_on = enabled
	_show_cel(sound_control, Rr3Assets.SIGN_IN_SOUND_ON_CEL if enabled else Rr3Assets.SIGN_IN_SOUND_OFF_CEL)

func show_buttons(can_cancel: bool, can_new: bool, can_start: bool) -> void:
	button_enabled = [can_cancel, can_new, can_start]
	_refresh_buttons()

func show_pressed(button: SignInButton) -> void:
	pressed_button = button
	_refresh_buttons()

func _build() -> void:
	_controls = pack.sheet(Rr3Assets.SIGN_IN_CONTROLS)
	var banner = _add_control(Rr3Assets.SIGN_IN_BANNER_POSITION)
	_show_cel(banner, Rr3Assets.SIGN_IN_BANNER_CEL)
	exit_control = _add_control(Rr3Assets.SIGN_IN_EXIT_POSITION)
	sound_control = _add_control(Rr3Assets.SIGN_IN_SOUND_POSITION)
	show_exit_pressed(false)
	show_sound(true)
	add_child(TlcInkRect.create(Rr3Assets.SIGN_IN_LIST_FRAME_RECT, Rr3Assets.SIGN_IN_FRAME_INK, false))
	var font = pack.font(Rr3Assets.FONT)
	var strings: Dictionary = pack.tables().get(Rr3Assets.TABLE_UI_STRINGS, {})
	for button in LABEL_NAMES.size():
		var box: Rect2i = Rr3Assets.SIGN_IN_BUTTON_RECTS[button]
		var fill = TlcInkRect.create(box, Rr3Assets.SIGN_IN_BUTTON_FILL_INK, true)
		add_child(fill)
		button_fills.append(fill)
		var edges: Array[TlcInkRect] = []
		for edge in _rounded_edges(box):
			var line = TlcInkRect.create(edge, Rr3Assets.SIGN_IN_BUTTON_INK, true)
			add_child(line)
			edges.append(line)
		button_edges.append(edges)
		var label = TlcTextLabel.create(font, strings.get(LABEL_NAMES[button], ""), Rr3Assets.SIGN_IN_BUTTON_INK, box.get_center(), TlcTextLabel.Alignment.CENTER)
		add_child(label)
		button_labels.append(label)
	_refresh_buttons()

func _rounded_edges(box: Rect2i) -> Array:
	var width = box.size.x - 4
	var height = box.size.y - 4
	return [
		Rect2i(box.position.x + 2, box.position.y, width, 1),
		Rect2i(box.position.x + 2, box.end.y - 1, width, 1),
		Rect2i(box.position.x, box.position.y + 2, 1, height),
		Rect2i(box.end.x - 1, box.position.y + 2, 1, height),
		Rect2i(box.position + Vector2i(1, 1), Vector2i.ONE),
		Rect2i(box.end.x - 2, box.position.y + 1, 1, 1),
		Rect2i(box.position.x + 1, box.end.y - 2, 1, 1),
		Rect2i(box.end - Vector2i(2, 2), Vector2i.ONE),
	]

func _refresh_buttons() -> void:
	for button in button_fills.size():
		var pressed = button == pressed_button
		var fill_ink = Rr3Assets.SIGN_IN_BUTTON_INK if pressed else Rr3Assets.SIGN_IN_BUTTON_FILL_INK
		var line_ink = Rr3Assets.SIGN_IN_BUTTON_FILL_INK if pressed else Rr3Assets.SIGN_IN_BUTTON_INK
		if not pressed and not button_enabled[button]:
			line_ink = Rr3Assets.SIGN_IN_DISABLED_INK
		button_fills[button].ink = fill_ink
		button_fills[button].refresh()
		for line in button_edges[button]:
			line.ink = line_ink
			line.refresh()
		button_labels[button].set_ink(line_ink)

func _add_control(point: Vector2i) -> Sprite2D:
	var sprite = Sprite2D.new()
	sprite.centered = false
	sprite.region_enabled = true
	sprite.use_parent_material = true
	sprite.texture = _controls.atlas_texture
	sprite.position = Vector2(point)
	add_child(sprite)
	return sprite

func _show_cel(sprite: Sprite2D, cel: int) -> void:
	sprite.region_rect = Rect2(_controls.cel_regions[cel])
