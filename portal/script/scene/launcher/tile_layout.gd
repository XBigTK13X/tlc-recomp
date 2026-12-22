extends RefCounted

const SPACING = 24.0
const TITLE_HEIGHT = 84.0
const ART_MARGIN = 16.0
const MINIMUM_TILE_WIDTH = 220.0
const MAXIMUM_ART_SIZE = 500.0

static func art_size(tile_count: int, columns: int, area: Vector2) -> float:
	var cell = _cell_size(tile_count, columns, area)
	return clampf(floorf(minf(cell.x - ART_MARGIN, cell.y - TITLE_HEIGHT)), 1.0, MAXIMUM_ART_SIZE)

static func best_columns(tile_count: int, area: Vector2) -> int:
	var best = 1
	for columns in range(2, tile_count + 1):
		if art_size(tile_count, columns, area) > art_size(tile_count, best, area):
			best = columns
	return best

static func tile_rects(tile_count: int, area: Vector2) -> Array:
	var columns = best_columns(tile_count, area)
	var art = art_size(tile_count, columns, area)
	var tile_width = minf(maxf(art + ART_MARGIN, MINIMUM_TILE_WIDTH), _cell_size(tile_count, columns, area).x)
	var tile_size = Vector2(floorf(tile_width), art + TITLE_HEIGHT)
	var step = tile_size + Vector2(SPACING, SPACING)
	var rows = _row_count(tile_count, columns)
	var top = (area.y - rows * step.y + SPACING) / 2.0
	var rects = []
	for index in tile_count:
		var row = floori(float(index) / columns)
		var row_tiles = mini(columns, tile_count - row * columns)
		var left = (area.x - row_tiles * step.x + SPACING) / 2.0
		rects.append(Rect2(Vector2(left + (index % columns) * step.x, top + row * step.y).floor(), tile_size))
	return rects

static func _row_count(tile_count: int, columns: int) -> int:
	return ceili(float(tile_count) / columns)

static func _cell_size(tile_count: int, columns: int, area: Vector2) -> Vector2:
	var rows = _row_count(tile_count, columns)
	return Vector2((area.x - SPACING * (columns - 1)) / columns, (area.y - SPACING * (rows - 1)) / rows)
