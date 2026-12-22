class_name RrkNumberLumberRiver
extends RefCounted

const Kind = RrkNumberLumberBoard.Kind

const SLICE_PREFIX = "slice_"
const TURTLE_UP = {2: "Row2Up1", 3: "Row3Up", 4: "Row4Up"}
const TURTLE_DOWN = {2: "Row2Down1", 3: "Row3Down", 4: "Row4Down"}
const GRASS_DROP = 3
const TURTLE_ORIGIN_Y = -1
const THIRD_GRID_LEVEL = 3

var screen: RrkCampScreen = null
var board: RrkNumberLumberBoard = null
var grids: Array = []
var stones: Dictionary = {}
var logs: Dictionary = {}
var turtles: Dictionary = {}
var grasses: Dictionary = {}
var slices: Dictionary = {}
var disc: RrkAnimationPlayer = null
var level_sign: RrkAnimationPlayer = null
var waiting_jetski: RrkAnimationPlayer = null
var riding_jetski: RrkAnimationPlayer = null
var _cache: Dictionary = {}
var _sinking: Array = []
var _sunk: Callable = Callable()

func _init(owner_screen: RrkCampScreen) -> void:
	screen = owner_screen

func build() -> void:
	for ii in RrkAssets.NUMBER_LUMBER_GRID_POSITIONS.size():
		grids.append(screen.load_sheet(RrkAssets.NUMBER_LUMBER_GRID, RrkAssets.NUMBER_LUMBER_GRID_LAYERS[ii]))
	for sequence_name in RrkAssets.NUMBER_LUMBER_RIPPLE_SEQUENCES:
		var ripple = screen.load_sheet(RrkAssets.NUMBER_LUMBER_RIPPLES, RrkAssets.NUMBER_LUMBER_RIPPLE_LAYER)
		ripple.play_sequence(sequence_name)
	level_sign = screen.load_sheet(RrkAssets.NUMBER_LUMBER_LEVEL_SIGN, RrkAssets.NUMBER_LUMBER_SIGN_LAYER)
	level_sign.set_placed_position(RrkAssets.NUMBER_LUMBER_LEVEL_SIGN_POSITION)
	disc = screen.load_sheet(RrkAssets.NUMBER_LUMBER_SPINNER, RrkAssets.NUMBER_LUMBER_BUTTON_LAYER)
	disc.set_placed_position(RrkAssets.NUMBER_LUMBER_DISC_POSITION)
	waiting_jetski = screen.load_sheet(RrkAssets.NUMBER_LUMBER_JETSKI, RrkAssets.NUMBER_LUMBER_MOVING_LAYER)
	riding_jetski = screen.load_sheet(RrkAssets.NUMBER_LUMBER_JETSKI, RrkAssets.NUMBER_LUMBER_MOVING_LAYER)

func lay(next_board: RrkNumberLumberBoard) -> void:
	_clear()
	board = next_board
	_rise_grid()
	for cell in range(1, board.cells + 1):
		_rise_cell(cell)
	level_sign.show_cel(board.level - 1)
	_lay_buttons()
	riding_jetski.stop()
	riding_jetski.visible = false
	waiting_jetski.visible = true
	waiting_jetski.play_sequence("ShowRow4" if is_long() else "ShowRow3")

func is_long() -> bool:
	return board.level >= RrkNumberLumberRules.LONG_LEVEL

func sink(done: Callable) -> void:
	_sunk = done
	_sinking.clear()
	for cell in stones:
		if RrkNumberLumberRules.ROW_LAST_CELLS.has(cell):
			_start_sinking(stones[cell], "Row%dTransDown" % RrkNumberLumberRules.row_of(cell))
		else:
			stones[cell].set_placed_position(RrkNumberLumberRules.cell_point(cell))
			_start_sinking(stones[cell], "Row%dDown" % RrkNumberLumberRules.row_of(cell))
	for cell in logs:
		_start_sinking(logs[cell], "Log%dDown" % cell)
	for cell in turtles:
		turtles[cell].set_placed_position(Vector2i(RrkNumberLumberRules.cell_point(cell).x, TURTLE_ORIGIN_Y))
		_start_sinking(turtles[cell], TURTLE_DOWN[RrkNumberLumberRules.row_of(cell)])
	for cell in grasses:
		grasses[cell].set_placed_position(Vector2i(RrkNumberLumberRules.cell_point(cell).x, 0))
		_start_sinking(grasses[cell], "Row%dDown" % RrkNumberLumberRules.row_of(cell))
	_finish_sinking()

func _start_sinking(player: RrkAnimationPlayer, sequence_name: String) -> void:
	if player.play_sequence(sequence_name):
		_sinking.append(player)

func _finish_sinking() -> void:
	if not _sinking.is_empty() or not _sunk.is_valid():
		return
	var done = _sunk
	_sunk = Callable()
	done.call()

func _on_piece_finished(_sequence_name: String, player: RrkAnimationPlayer) -> void:
	if not _sinking.has(player):
		return
	_sinking.erase(player)
	player.visible = false
	_finish_sinking()

func _piece(sheet_key: String, cell: int, layer: int) -> RrkAnimationPlayer:
	var cache_key = "%s/%d" % [sheet_key, cell]
	if not _cache.has(cache_key):
		var player = screen.load_sheet(sheet_key, layer)
		player.sequence_finished.connect(_on_piece_finished.bind(player))
		_cache[cache_key] = player
	var piece: RrkAnimationPlayer = _cache[cache_key]
	piece.visible = true
	return piece

func _clear() -> void:
	_sinking.clear()
	_sunk = Callable()
	for player in _cache.values():
		player.stop()
		player.visible = false
	stones.clear()
	logs.clear()
	turtles.clear()
	grasses.clear()

func _rise_grid() -> void:
	for ii in grids.size():
		grids[ii].visible = ii < grids.size() - 1 or board.level >= THIRD_GRID_LEVEL
		if grids[ii].visible:
			grids[ii].play_sequence(RrkAssets.NUMBER_LUMBER_GRID_SEQUENCES[ii])

func _rise_cell(cell: int) -> void:
	var row = RrkNumberLumberRules.row_of(cell)
	var point = RrkNumberLumberRules.cell_point(cell)
	var kind = board.kind_of(cell)
	if kind == Kind.ROCK or kind == Kind.LOG:
		var stone = _piece(RrkAssets.NUMBER_LUMBER_ROCKS, cell, RrkAssets.NUMBER_LUMBER_PIECE_LAYER)
		stones[cell] = stone
		if RrkNumberLumberRules.ROW_LAST_CELLS.has(cell):
			stone.play_sequence("Row%dTransition" % row)
		else:
			stone.set_placed_position(point)
			stone.play_sequence("Row%dUp" % row)
	if kind == Kind.LOG:
		logs[cell] = _piece(RrkAssets.NUMBER_LUMBER_LOGS, cell, RrkAssets.NUMBER_LUMBER_PIECE_LAYER)
		logs[cell].play_sequence("Log%dUp" % cell)
	elif kind == Kind.TURTLE:
		turtles[cell] = _piece(RrkAssets.NUMBER_LUMBER_TURTLE, cell, RrkAssets.NUMBER_LUMBER_PIECE_LAYER)
		turtles[cell].set_placed_position(Vector2i(point.x, TURTLE_ORIGIN_Y))
		turtles[cell].play_sequence(TURTLE_UP[row])
	elif kind == Kind.GRASS:
		grasses[cell] = _piece(RrkAssets.NUMBER_LUMBER_GRASS, cell, RrkAssets.NUMBER_LUMBER_GRASS_LAYER)
		grasses[cell].set_placed_position(Vector2i(point.x, point.y - GRASS_DROP))
		grasses[cell].play_sequence("Row%dUp" % row)

func _lay_buttons() -> void:
	disc.show_cel(RrkAssets.NUMBER_LUMBER_DISC_FRAMES[board.level - 1])
	for count in slices:
		screen.hotspots.remove(SLICE_PREFIX + str(count))
		slices[count].visible = false
	slices.clear()
	for count in board.buttons:
		var button: Dictionary = RrkAssets.NUMBER_LUMBER_SLICES[board.level - 1][count]
		var cache_key = "slice/%d" % count
		if not _cache.has(cache_key):
			_cache[cache_key] = screen.load_sheet(RrkAssets.NUMBER_LUMBER_SPINNER, RrkAssets.NUMBER_LUMBER_BUTTON_LAYER)
		var slice: RrkAnimationPlayer = _cache[cache_key]
		slice.set_placed_position(button.position)
		slice.show_cel(button.frame)
		slice.visible = true
		slices[count] = slice
		screen.hotspots.add_predicate(SLICE_PREFIX + str(count), Rect2i(Vector2i.ZERO, RrkAssets.NATIVE_SIZE), func(point): return slice.current_cel_pixel(Vector2(point)))
