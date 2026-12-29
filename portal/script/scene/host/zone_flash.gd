extends TextureRect

const CELL_SIZE = 4
const PULSE_COUNT = 3
const PULSE_SECONDS = 0.5
const EDGE_COLOR = Color(1.0, 0.9, 0.0, 1.0)
const FILL_COLOR = Color(1.0, 0.9, 0.0, 0.35)

var zone_names: Array = []
var _tween: Tween = null

func _init() -> void:
	name = "ZoneFlash"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func flash(module: TlcGameModule) -> void:
	stop()
	var grid_size = module.native_size() / CELL_SIZE
	var cells = _cells(module, grid_size)
	if zone_names.is_empty():
		return
	texture = ImageTexture.create_from_image(_picture(cells, grid_size))
	modulate.a = 1.0
	visible = true
	_tween = create_tween()
	for ii in PULSE_COUNT:
		_tween.tween_property(self, "modulate:a", 0.0, PULSE_SECONDS).from(1.0)
	_tween.tween_callback(stop)

func stop() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	visible = false

func _cells(module: TlcGameModule, grid_size: Vector2i) -> PackedStringArray:
	var cells = PackedStringArray()
	var found: Dictionary = {}
	for row in grid_size.y:
		for column in grid_size.x:
			var zone = module.zone_at(Vector2i(column, row) * CELL_SIZE + Vector2i.ONE * (CELL_SIZE / 2))
			cells.append(zone)
			if zone != "":
				found[zone] = true
	if found.size() > 1 and found.erase(TlcScreen.ANYWHERE_ZONE):
		for ii in cells.size():
			if cells[ii] == TlcScreen.ANYWHERE_ZONE:
				cells[ii] = ""
	zone_names = found.keys()
	return cells

func _picture(cells: PackedStringArray, grid_size: Vector2i) -> Image:
	var picture = Image.create(grid_size.x, grid_size.y, false, Image.FORMAT_RGBA8)
	for row in grid_size.y:
		for column in grid_size.x:
			var zone = cells[row * grid_size.x + column]
			if zone == "":
				continue
			var is_edge = row == 0 or column == 0 or row == grid_size.y - 1 or column == grid_size.x - 1
			if not is_edge:
				var index = row * grid_size.x + column
				is_edge = cells[index - 1] != zone or cells[index + 1] != zone or cells[index - grid_size.x] != zone or cells[index + grid_size.x] != zone
			picture.set_pixel(column, row, EDGE_COLOR if is_edge else FILL_COLOR)
	return picture
