class_name RrsSkillwayBoard
extends RefCounted

const FIRST_TRACK = 0

var composition: RrsComposition = null
var picture = 0
var tiles: Array[Dictionary] = []
var _screen: RrsScreen = null
var _prefix = ""
var _tile_sheet = ""
var _round: RrsSkillwayRound = null
var _sets_palette = true

static func create(screen: RrsScreen, prefix: String, tile_sheet: String, round_state: RrsSkillwayRound) -> RrsSkillwayBoard:
	var board = RrsSkillwayBoard.new()
	board._screen = screen
	board._prefix = prefix
	board._tile_sheet = tile_sheet
	board._round = round_state
	return board

func picture_keys() -> Array:
	return _screen.module.composition_keys(_prefix)

func movement_pictures() -> Dictionary:
	var pictures = {}
	for composition_key in picture_keys():
		var document = _screen.composition(composition_key)
		var regions = []
		var props = []
		for row_index in document.rows.size():
			var row: Dictionary = document.rows[row_index]
			var number = int(row.number)
			if row.kind != RrsComposition.PLACED_KIND:
				if number < RrsAssets.SKILLWAY_REGION_LIMIT:
					regions.append({"number": number, "rectangle": document.row_rect(row_index)})
			elif row.position != null:
				props.append({"row": row_index, "number": number, "corner": Vector2i(int(row.position[0]), int(row.position[1])), "rectangle": document.row_rect(row_index)})
		pictures[int(str(composition_key).get_slice(":", 1))] = {"regions": regions, "props": props}
	return pictures

func build(number: int) -> void:
	_release()
	picture = number
	composition = _screen.composition(_prefix + str(number))
	composition.build(_screen, 0, _sets_palette)
	_sets_palette = false
	for row_index in composition.rows.size():
		var row: Dictionary = composition.rows[row_index]
		var actor = composition.row_actor(row_index)
		if actor != null:
			var row_number = int(row.number)
			if row_number >= RrsAssets.SKILLWAY_FRONT_NUMBER:
				actor.layer = _screen.layer_base + RrsAssets.SKILLWAY_FRONT_LAYER + row_index
			if not RrsAssets.SKILLWAY_DRIVEN_PROPS.has(row_number):
				actor.play(FIRST_TRACK)
		elif row.kind != RrsComposition.PLACED_KIND:
			_add_tile(row_index, int(row.number))

func tile_near(sam: Rect2i) -> bool:
	return not _overlapping(sam).is_empty()

func take(reach: Rect2i) -> int:
	var tile = _overlapping(reach)
	if tile.is_empty():
		return 0
	var points = _round.take(tile.slot)
	_screen.release_actor(tile.actor)
	tiles.erase(tile)
	return points

func _overlapping(area: Rect2i) -> Dictionary:
	for tile in tiles:
		if RrsSkillwayRules.overlaps(area, tile.hit):
			return tile
	return {}

func _add_tile(row_index: int, region_number: int) -> void:
	var slot = RrsSkillwayRules.slot_of(region_number)
	if not _round.is_there(slot):
		return
	var actor = _screen.create_actor(_tile_sheet, row_index)
	if actor == null:
		return
	var event_index = _round.slots[slot] + 1
	var size = actor.sheet.cel_size(actor.current_track()[event_index].code)
	var region = composition.row_rect(row_index)
	var rectangle = Rect2i(RrsSkillwayRules.tile_position(region_number, region, size), size)
	actor.show_event(event_index)
	actor.place_corner(rectangle.position)
	tiles.append({"slot": slot, "actor": actor, "rectangle": rectangle, "hit": RrsSkillwayRules.hit_rectangle(region_number, region, rectangle)})

func _release() -> void:
	for tile in tiles:
		_screen.release_actor(tile.actor)
	tiles.clear()
	if composition != null:
		composition.release(_screen)
