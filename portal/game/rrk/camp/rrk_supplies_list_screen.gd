class_name RrkSuppliesListScreen
extends RrkCampScreen

const EDGE_PREFIX = "edge_"
const POP_SPOT = "edge_0"

var pictures: Array = []
var bonus_pictures: Array = []
var labels: Array = []
var counters: Array = []
var narration_handle = TlcSoundPool.NO_HANDLE

static func site_frame(path: int, counter: int) -> int:
	return RrkAssets.ITEMS_SITE_FIRST_FRAMES[path - 1] + counter

static func bonus_frame(path: int, flag: int) -> int:
	return RrkAssets.ITEMS_BONUS_FRAMES[path - 1] + flag

static func counter_cel(counter: int, flag: int) -> int:
	return RrkAssets.ITEMS_COUNTER_FIRST_CEL + counter + flag

static func edge_spot(edge_index: int) -> String:
	return EDGE_PREFIX + str(edge_index)

func enter() -> void:
	cover_scene(RrkAssets.CAMP_SUPPLY_PALETTE, RrkAssets.CAMP_SUPPLY_BACKGROUND)
	pool = module.host.use_sound_pool()
	_build_pictures()
	_build_counters()
	for ii in RrkAssets.ITEMS_EDGE_REGIONS.size():
		hotspots.add_rect(edge_spot(ii), RrkAssets.ITEMS_EDGE_REGIONS[ii])
		spot_cursors[edge_spot(ii)] = edge_cursor(ii)
	hotspots.bind_key(KEY_ESCAPE, POP_SPOT)
	narration_handle = play_clip(RrkAssets.CAMP_SUPPLY_SOUND)

func exit() -> void:
	if pool != null and narration_handle != TlcSoundPool.NO_HANDLE:
		pool.stop(narration_handle)
	free_players()
	pictures.clear()
	bonus_pictures.clear()
	labels.clear()
	counters.clear()
	uncover_scene()

func on_hotspot(spot_name: String) -> void:
	if spot_name.begins_with(EDGE_PREFIX):
		module.go_back()

func edge_cursor(edge_index: int) -> String:
	return RrkAssets.ITEMS_EDGE_CURSORS[edge_index]

func _build_pictures() -> void:
	var session = module.session
	for path in range(1, RrkAssets.PATH_COUNT + 1):
		pictures.append(_still(RrkAssets.CAMP_SUPPLY_LIST, RrkAssets.ITEMS_PICTURE_LAYER, RrkAssets.ITEMS_PICTURE_POSITIONS[path - 1], site_frame(path, session.counter(path))))
		bonus_pictures.append(_still(RrkAssets.CAMP_SUPPLY_LIST, RrkAssets.ITEMS_BONUS_LAYER, RrkAssets.ITEMS_BONUS_POSITIONS[path - 1], bonus_frame(path, session.bonus(path))))

func _build_counters() -> void:
	var session = module.session
	for ii in RrkAssets.PATH_COUNT:
		var label = load_sheet(RrkAssets.CAMP_SUPPLY_COUNTER, RrkAssets.ITEMS_COUNTER_LAYER)
		var placement = label.sequences[RrkAssets.SEQUENCE_ITEMS_POSITIONS[ii]].placements[0]
		var label_position = Vector2i(int(placement.x), int(placement.y))
		label.set_placed_position(label_position)
		label.show_cel(int(placement.frame))
		labels.append(label)
		counters.append(_still(RrkAssets.CAMP_SUPPLY_COUNTER, RrkAssets.ITEMS_COUNTER_LAYER, label_position + RrkAssets.ITEMS_COUNTER_OFFSET, counter_cel(session.counter(ii + 1), session.bonus(ii + 1))))

func _still(sheet_key: String, layer: int, position: Vector2i, cel: int) -> RrkAnimationPlayer:
	var player = load_sheet(sheet_key, layer)
	if player != null:
		player.set_placed_position(position)
		player.show_cel(cel)
	return player
