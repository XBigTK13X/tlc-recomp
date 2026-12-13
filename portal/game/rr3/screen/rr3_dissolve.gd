class_name Rr3Dissolve
extends Node2D

const PHASE_TICKS = Rr3Assets.OPENING_DISSOLVE_MILLISECONDS / TlcSequence.MILLISECONDS_PER_TICK

var stage: TlcStage = null
var covering = false
var _hidden: Array[Vector2i] = []
var _shown: Array[Vector2i] = []
var _tiles_per_tick = 0
var _after_cover = Callable()

static func create(dissolve_stage: TlcStage, clock: TlcClock) -> Rr3Dissolve:
	var dissolve = Rr3Dissolve.new()
	dissolve.name = "Dissolve"
	dissolve.stage = dissolve_stage
	dissolve_stage.add_overlay_node(dissolve)
	dissolve.use_parent_material = false
	dissolve.z_index = TlcStage.OVERLAY_Z_INDEX + 2
	clock.ticked.connect(dissolve._on_ticked)
	return dissolve

func is_running() -> bool:
	return not _hidden.is_empty()

func covered_tile_count() -> int:
	return _shown.size()

func cover(after: Callable) -> void:
	covering = true
	_after_cover = after
	_shown.clear()
	_hidden = _shuffled_tiles()
	_tiles_per_tick = ceili(float(_hidden.size()) / PHASE_TICKS)
	queue_redraw()

func reveal() -> void:
	covering = false
	_after_cover = Callable()
	_shown = _shuffled_tiles()
	_hidden = _shown.duplicate()
	_tiles_per_tick = ceili(float(_hidden.size()) / PHASE_TICKS)
	queue_redraw()

func _shuffled_tiles() -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	for row in TlcStage.NATIVE_SIZE.y / Rr3Assets.OPENING_DISSOLVE_TILE:
		for column in TlcStage.NATIVE_SIZE.x / Rr3Assets.OPENING_DISSOLVE_TILE:
			tiles.append(Vector2i(column, row))
	for ii in range(tiles.size() - 1, 0, -1):
		var other = stage.random.randi_range(0, ii)
		var held = tiles[ii]
		tiles[ii] = tiles[other]
		tiles[other] = held
	return tiles

func _draw() -> void:
	var size = Vector2(Rr3Assets.OPENING_DISSOLVE_TILE, Rr3Assets.OPENING_DISSOLVE_TILE)
	for tile in _shown:
		draw_rect(Rect2(Vector2(tile) * size, size), Color.BLACK)

func _on_ticked(_tick_index: int) -> void:
	if _hidden.is_empty():
		return
	for ii in mini(_tiles_per_tick, _hidden.size()):
		var tile = _hidden.pop_back()
		if covering:
			_shown.append(tile)
		else:
			_shown.erase(tile)
	queue_redraw()
	if _hidden.is_empty() and covering and _after_cover.is_valid():
		var after = _after_cover
		_after_cover = Callable()
		after.call()
