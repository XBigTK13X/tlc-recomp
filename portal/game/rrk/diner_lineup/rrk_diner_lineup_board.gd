class_name RrkDinerLineupBoard
extends RefCounted

const Target = RrkDinerLineupDrop.Target

const SPOT_PREFIX = "item_"
const ITEM_COUNT = 5
const EMPTY = -1
const SCREEN_REGION = Rect2i(0, 0, 640, 480)

var screen: RrkCampScreen = null
var rules: RrkDinerLineupRules = null
var table: Dictionary = {}
var dealt: RrkDinerLineupRound = null
var items: Array = []
var placemats: Array = []
var signs: Array = []
var shelf: Array[int] = []
var counter: Array[int] = []
var held = EMPTY
var _sheets: Dictionary = {}
var _held_target = Target.COUNTER
var _held_slot = 0
var _grab_offset = Vector2i.ZERO

static func spot(item: int) -> String:
	return SPOT_PREFIX + str(item)

static func place(player: RrkAnimationPlayer, sequence_name: String, index: int) -> void:
	var placement: Dictionary = player.sequences[sequence_name].placements[index]
	player.visible = true
	player.set_placed_position(Vector2i(int(placement.x), int(placement.y)))
	player.show_cel(int(placement.frame))

func _init(owner_screen: RrkCampScreen, board_rules: RrkDinerLineupRules, board_table: Dictionary) -> void:
	screen = owner_screen
	rules = board_rules
	table = board_table
	for ii in ITEM_COUNT:
		placemats.append(screen.load_sheet(RrkAssets.DINER_LINEUP_PLACEMATS, RrkAssets.DINER_LINEUP_PROP_LAYER))
	for position in RrkAssets.DINER_LINEUP_SIGN_POSITIONS:
		var sign_player = screen.load_sheet(RrkAssets.DINER_LINEUP_SIGNS, RrkAssets.DINER_LINEUP_SIGN_LAYER)
		sign_player.set_placed_position(position)
		signs.append(sign_player)

func add_spots() -> void:
	for ii in ITEM_COUNT:
		screen.hotspots.add_predicate(spot(ii), SCREEN_REGION, _hits.bind(ii))

func lay(next_round: RrkDinerLineupRound) -> void:
	held = EMPTY
	dealt = next_round
	signs[0].show_cel(dealt.left_sign)
	signs[1].show_cel(dealt.right_sign)
	_lay_placemats()
	for item in items:
		item.visible = false
	items = _sheet_players(dealt.sheet_index).slice(0, dealt.counter_order.size())
	shelf.clear()
	counter.clear()
	for ii in items.size():
		shelf.append(EMPTY)
		counter.append(ii)
		items[ii].show_cel(dealt.counter_order[ii])
		items[ii].visible = true
		_rest_item(ii, Target.COUNTER, ii)

func item_size(item: int) -> Vector2i:
	return items[item].cel_regions[items[item].current_cel].size

func slot_position(item: int, target: int, slot: int) -> Vector2i:
	var size = item_size(item)
	var bottom = RrkDinerLineupRules.SHELF_BOTTOM if target == Target.SHELF else RrkDinerLineupRules.COUNTER_BOTTOM
	@warning_ignore("integer_division")
	return Vector2i(int(table["levels"][dealt.level - 1]["slot_x"][slot]) - size.x / 2, bottom - size.y)

func pick_up(item: int, point: Vector2i) -> void:
	_held_target = Target.SHELF if shelf.has(item) else Target.COUNTER
	var row = _row(_held_target)
	_held_slot = row.find(item)
	row[_held_slot] = EMPTY
	held = item
	_grab_offset = point - items[item].placed_position()
	items[item].z_index = screen.layer_base + RrkAssets.DINER_LINEUP_HELD_LAYER

func move_held(point: Vector2i) -> void:
	if held != EMPTY:
		items[held].set_placed_position(point - _grab_offset)

func drop_held(point: Vector2i) -> void:
	if held == EMPTY:
		return
	move_held(point)
	var slots_full = {Target.SHELF: _filled(shelf), Target.COUNTER: _filled(counter)}
	var landed = rules.drop(items[held].placed_position(), item_size(held), slots_full)
	if landed.target == Target.RETURN:
		put_back()
		return
	_settle(landed.target, landed.slot)

func put_back() -> void:
	if held != EMPTY:
		_settle(_held_target, _held_slot)

func shelf_full() -> bool:
	return held == EMPTY and not shelf.has(EMPTY)

func placed() -> Array[int]:
	var frames: Array[int] = []
	for item in shelf:
		frames.append(EMPTY if item == EMPTY else items[item].current_cel)
	return frames

func return_wrong(wrong: Array[int]) -> void:
	for slot in wrong:
		var item = shelf[slot]
		var free_slot = counter.find(EMPTY)
		shelf[slot] = EMPTY
		counter[free_slot] = item
		_rest_item(item, Target.COUNTER, free_slot)

func _settle(target: int, slot: int) -> void:
	_row(target)[slot] = held
	_rest_item(held, target, slot)
	held = EMPTY

func _rest_item(item: int, target: int, slot: int) -> void:
	var layer = RrkAssets.DINER_LINEUP_SHELF_ITEM_LAYER if target == Target.SHELF else RrkAssets.DINER_LINEUP_COUNTER_ITEM_LAYER
	items[item].z_index = screen.layer_base + layer
	items[item].set_placed_position(slot_position(item, target, slot))

func _row(target: int) -> Array[int]:
	return shelf if target == Target.SHELF else counter

func _filled(row: Array[int]) -> Array:
	return row.map(func(item): return item != EMPTY)

func _hits(point: Vector2i, item: int) -> bool:
	return item < items.size() and held == EMPTY and items[item].current_cel_pixel(Vector2(point))

func _lay_placemats() -> void:
	var sequence_name: String = RrkAssets.DINER_LINEUP_PLACEMAT_SEQUENCES[dealt.level - 1]
	var count: int = placemats[0].sequences[sequence_name].placements.size()
	for ii in placemats.size():
		placemats[ii].visible = ii < count
		if ii < count:
			place(placemats[ii], sequence_name, ii)

func _sheet_players(sheet_index: int) -> Array:
	if not _sheets.has(sheet_index):
		var players: Array = []
		for ii in ITEM_COUNT:
			var sheet_key = RrkAssets.key(RrkAssets.DINER_LINEUP_LIBRARY, sheet_index)
			players.append(screen.load_sheet(sheet_key, RrkAssets.DINER_LINEUP_COUNTER_ITEM_LAYER))
			players[ii].visible = false
		_sheets[sheet_index] = players
	return _sheets[sheet_index]
