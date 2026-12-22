class_name RrkGetYourBearingsBoard
extends RefCounted

const CELL_PREFIX = "cell_"
const LABEL_COUNT_BY_LEVEL = {2: [5, 0], 3: [6, 6], 4: [6, 6]}

var screen: RrkCampScreen = null
var level = 1
var tiles: Dictionary = {}
var containers: Dictionary = {}
var row_labels: Array = []
var column_labels: Array = []
var clock: RrkAnimationPlayer = null
var clue_cells: Array[Vector2i] = []
var hint_cells: Array[Vector2i] = []

func _init(owner_screen: RrkCampScreen) -> void:
	screen = owner_screen

static func spot_name(cell: Vector2i) -> String:
	return "%s%d_%d" % [CELL_PREFIX, cell.x, cell.y]

static func spot_cell(name_of_spot: String) -> Vector2i:
	var parts = name_of_spot.trim_prefix(CELL_PREFIX).split("_")
	return Vector2i(int(parts[0]), int(parts[1]))

static func tile_cel(cell: Vector2i) -> int:
	return 5 + 12 * (cell.y - 1) + 2 * (cell.x - 1)

func build_clock() -> void:
	clock = screen.load_sheet(RrkAssets.GET_YOUR_BEARINGS_CLOCK, RrkAssets.GET_YOUR_BEARINGS_CLOCK_LAYER)
	clock.stop()

func lay(board_level: int) -> void:
	clear()
	level = board_level
	var size = RrkGetYourBearingsRules.grid_size(level)
	var landmarks = RrkGetYourBearingsRules.landmarks(level)
	for row in range(1, size + 1):
		for column in range(1, size + 1):
			var cell = Vector2i(column, row)
			_add_cell(cell, landmarks.find_key(cell))
	_add_labels()

func clear() -> void:
	for cell in tiles:
		screen.hotspots.remove(spot_name(cell))
		screen.free_player(tiles[cell])
		screen.free_player(containers[cell])
	for label in row_labels + column_labels:
		screen.free_player(label)
	tiles.clear()
	containers.clear()
	row_labels.clear()
	column_labels.clear()
	clue_cells.clear()
	hint_cells.clear()
	if clock != null:
		clock.stop()

func highlight(kind: int) -> void:
	if kind == 0:
		return
	clue_cells = RrkGetYourBearingsRules.highlight_cells(level, kind)
	_show_highlights()

func show_demo(cells: Array[Vector2i]) -> void:
	clue_cells = cells.duplicate()
	_show_highlights()

func clear_demo() -> void:
	clue_cells.clear()
	_show_highlights()

func hint(cells: Array[Vector2i]) -> void:
	hint_cells = cells.duplicate()
	_show_highlights()

func clear_hint() -> void:
	hint_cells.clear()
	_show_highlights()

func highlighted_cells() -> Array:
	return tiles.keys().filter(func(cell): return tiles[cell].current_cel == tile_cel(cell) + 1)

func hide_container(cell: Vector2i) -> void:
	containers[cell].visible = false

func show_clock(cell: Vector2i) -> void:
	clock.set_placed_position(RrkGetYourBearingsRules.clock_point(level, cell))
	clock.play_sequence("Default")

func _add_cell(cell: Vector2i, landmark: Variant) -> void:
	var point = RrkGetYourBearingsRules.tile_point(level, cell)
	var tile = _still(RrkAssets.GET_YOUR_BEARINGS_CELLS, RrkAssets.GET_YOUR_BEARINGS_TILE_LAYER, point, tile_cel(cell))
	var row_top = point.y - RrkGetYourBearingsRules.TILE_DROP
	var container_point = Vector2i(point.x + RrkAssets.GET_YOUR_BEARINGS_CONTAINER_LEFT, row_top + RrkAssets.GET_YOUR_BEARINGS_CONTAINER_DROPS[cell.y - 1])
	var container_cel = mini(cell.y - 1, 4)
	if landmark != null:
		var offset: Vector2i = RrkAssets.GET_YOUR_BEARINGS_LANDMARK_OFFSETS[landmark]
		container_point = Vector2i(_left() + offset.x, row_top + offset.y)
		container_cel = RrkAssets.GET_YOUR_BEARINGS_LANDMARK_CELS[landmark]
	var container = _still(RrkAssets.GET_YOUR_BEARINGS_CELLS, RrkAssets.GET_YOUR_BEARINGS_CONTAINER_LAYER, container_point, container_cel)
	tiles[cell] = tile
	containers[cell] = container
	screen.hotspots.add_predicate(spot_name(cell), Rect2i(Vector2i.ZERO, RrkAssets.NATIVE_SIZE), func(spot): return tile.current_cel_pixel(Vector2(spot)) or (container.visible and container.current_cel_pixel(Vector2(spot))))

func _add_labels() -> void:
	var counts: Array = LABEL_COUNT_BY_LEVEL.get(level, [0, 0])
	var row_height = RrkGetYourBearingsRules.tile_point(level, Vector2i(1, 2)).y - RrkGetYourBearingsRules.tile_point(level, Vector2i.ONE).y
	var row_offset = RrkAssets.GET_YOUR_BEARINGS_ROW_LABEL_OFFSET
	for ii in counts[0]:
		var point = Vector2i(_left() + row_offset.x, (ii + 1) * row_height + row_offset.y)
		row_labels.append(_still(RrkAssets.GET_YOUR_BEARINGS_ROWS, RrkAssets.GET_YOUR_BEARINGS_TILE_LAYER, point, 2 * ii))
	for ii in counts[1]:
		var point = RrkAssets.GET_YOUR_BEARINGS_COLUMN_LABEL_ORIGIN + Vector2i(RrkGetYourBearingsRules.COLUMN_WIDTH * ii, 0)
		column_labels.append(_still(RrkAssets.GET_YOUR_BEARINGS_COLUMNS, RrkAssets.GET_YOUR_BEARINGS_TILE_LAYER, point, 2 * ii))

func _left() -> int:
	return RrkGetYourBearingsRules.tile_point(level, Vector2i.ONE).x - RrkGetYourBearingsRules.COLUMN_WIDTH

func _still(sheet_key: String, layer: int, point: Vector2i, cel: int) -> RrkAnimationPlayer:
	var player = screen.load_sheet(sheet_key, layer)
	player.set_placed_position(point)
	player.show_cel(cel)
	return player

func _show_highlights() -> void:
	for cell in tiles:
		var lit = clue_cells.has(cell) or hint_cells.has(cell)
		tiles[cell].show_cel(tile_cel(cell) + (1 if lit else 0))
