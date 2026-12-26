class_name RrsPictureShow
extends RefCounted

var keys: Array = []
var index = 0
var period_milliseconds = 0
var elapsed_milliseconds = 0
var sprite: Sprite2D = null
var _screen: RrsScreen = null

static func create(screen: RrsScreen) -> RrsPictureShow:
	var show = RrsPictureShow.new()
	show._screen = screen
	return show

func is_open() -> bool:
	return sprite != null

func current_key() -> String:
	return str(keys[index]) if is_open() else ""

func open(picture_keys: Array, period: int = 0) -> void:
	close()
	keys = picture_keys
	period_milliseconds = period
	index = 0
	sprite = Sprite2D.new()
	sprite.centered = false
	sprite.use_parent_material = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen.add_widget(sprite)
	_show_current()

func advance(milliseconds: int) -> void:
	if not is_open() or period_milliseconds <= 0:
		return
	elapsed_milliseconds += milliseconds
	if elapsed_milliseconds >= period_milliseconds:
		next()

func next() -> void:
	if not is_open():
		return
	if index + 1 >= keys.size():
		close()
		return
	index += 1
	_show_current()

func close() -> void:
	if sprite != null:
		_screen.release_widget(sprite)
		sprite = null

func _show_current() -> void:
	elapsed_milliseconds = 0
	sprite.texture = _screen.stage.pack.background_texture(str(keys[index]))
