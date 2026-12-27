class_name RrkCampsiteItems
extends RefCounted

const SPOT_PREFIX = "item_"
const STAGE_STEP = 3
const STAGE_COUNT = 4
const SEQUENCE_GO = "Go"
const PATH_THREE = 3
const PATH_FOUR = 4
const PATH_THREE_CLICKABLE_INDEX = 2
const PATH_THREE_STAGE_SPRITES = [[0], [1], [1, 2], [3, 2]]
const PATH_FOUR_STAGE_SIZES = [3, 4, 5, 6]
const CYCLING_PATHS = [1, 2, 5]

var sprites: Dictionary = {}
var stages: Dictionary = {}
var cycles: Dictionary = {}
var played: Array = []

static func stage_for(count: int) -> int:
	if count < STAGE_STEP:
		return 0
	return mini(count / STAGE_STEP, STAGE_COUNT)

static func shown_indexes(path: int, stage: int) -> Array:
	if stage < 1:
		return []
	if path == PATH_THREE:
		return PATH_THREE_STAGE_SPRITES[stage - 1]
	if path == PATH_FOUR:
		return range(PATH_FOUR_STAGE_SIZES[stage - 1])
	return [stage - 1]

static func spot_for(path: int, index: int) -> String:
	return SPOT_PREFIX + str(path) + "_" + str(index)

static func is_clickable(path: int, index: int) -> bool:
	return path != PATH_THREE or index == PATH_THREE_CLICKABLE_INDEX

func build(add_player: Callable, session: RrkSession) -> void:
	for path in range(1, RrkAssets.PATH_COUNT + 1):
		var list: Array = []
		for index in RrkAssets.CAMPSITE_ITEM_COUNTS[path - 1]:
			var player = add_player.call(RrkAssets.campsite_item_sheet(path, index), layer_for(path, index))
			if player != null:
				player.visible = false
			list.append(player)
		sprites[path] = list
		stages[path] = stage_for(session.counter(path))
		cycles[path] = 0
		_show(path, shown_indexes(path, stages[path]))

static func layer_for(path: int, index: int) -> int:
	return RrkAssets.CAMPSITE_PATH_FOUR_ITEM_Z[index] if path == PATH_FOUR else RrkAssets.CAMPSITE_ITEM_Z[path - 1]

func add_hotspots(hotspots: TlcHotspotLayer, layer: int) -> void:
	for path in range(1, RrkAssets.PATH_COUNT + 1):
		for index in sprites[path].size():
			if sprites[path][index] != null and layer_for(path, index) == layer:
				hotspots.add_predicate(spot_for(path, index), Rect2i(Vector2i.ZERO, RrkAssets.NATIVE_SIZE), _hit.bind(path, index))

func shown_stage(path: int) -> int:
	return cycles[path] if CYCLING_PATHS.has(path) and cycles[path] > 0 else stages[path]

func visible_indexes(path: int) -> Array:
	var result: Array = []
	for index in sprites[path].size():
		if sprites[path][index] != null and sprites[path][index].visible:
			result.append(index)
	return result

func click(path: int, index: int) -> bool:
	if not sprites.has(path) or stages[path] < 1:
		return false
	var target = index
	if CYCLING_PATHS.has(path):
		var cycle: int = cycles[path]
		cycle = stages[path] if cycle < 1 else cycle - 1
		if cycle < 1:
			cycle = stages[path]
		cycles[path] = cycle
		target = cycle - 1
		_show(path, [target])
	elif not is_clickable(path, index):
		return false
	var player: RrkAnimationPlayer = sprites[path][target]
	if player == null:
		return false
	played.append([path, target])
	return player.play_sequence(SEQUENCE_GO)

func _show(path: int, indexes: Array) -> void:
	for index in sprites[path].size():
		var player: RrkAnimationPlayer = sprites[path][index]
		if player == null:
			continue
		player.visible = indexes.has(index)
		if player.visible:
			player.stop()
			player.set_placed_position(RrkSheetLoader.home_position(player))
			player.show_cel(0)

func _hit(point: Vector2i, path: int, index: int) -> bool:
	var player: RrkAnimationPlayer = sprites[path][index]
	return is_clickable(path, index) and player.visible and player.current_cel_pixel(Vector2(point))
