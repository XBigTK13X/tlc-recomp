class_name RrkSeasonsScrapbookBoard
extends RefCounted

const Season = RrkSeasonsScrapbookRules.Season

const TRAY_SIZE = 10

var screen: RrkCampScreen = null
var rules: RrkSeasonsScrapbookRules = null
var sun: RrkAnimationPlayer = null
var water: RrkAnimationPlayer = null
var animations: Array = []
var leaves: RrkAnimationPlayer = null
var squirrel: RrkAnimationPlayer = null
var reader: RrkAnimationPlayer = null
var tray: Array = []
var placed: Array = []
var held: RrkAnimationPlayer = null
var _held_origin = Vector2i.ZERO
var _grab_offset = Vector2i.ZERO

func _init(owner_screen: RrkCampScreen, board_rules: RrkSeasonsScrapbookRules) -> void:
	screen = owner_screen
	rules = board_rules
	sun = _hidden(RrkAssets.SCRAPBOOK_SUN)
	water = _hidden(RrkAssets.SCRAPBOOK_WATER)
	for sheet_key in RrkAssets.SCRAPBOOK_ANIMATIONS:
		animations.append(_hidden(sheet_key))
	leaves = _hidden(RrkAssets.SCRAPBOOK_LEAVES)
	squirrel = _hidden(RrkAssets.SCRAPBOOK_SQUIRREL)
	reader = screen.load_sheet(RrkAssets.SCRAPBOOK_READER, RrkAssets.SCRAPBOOK_LAYER)
	for ii in TRAY_SIZE:
		tray.append(_hidden(RrkAssets.SCRAPBOOK_CLIPART))

func show_season() -> void:
	var season = rules.season
	clear_placed()
	screen.show_scene(RrkAssets.SCRAPBOOK_BACKGROUNDS[season], RrkAssets.SCRAPBOOK_BACKGROUNDS[season])
	_run(sun, season == Season.SUMMER)
	_run(water, season != Season.WINTER)
	for ii in animations.size():
		_run(animations[ii], ii == season)
	_run(leaves, false)
	_run(squirrel, false)
	var sequence_name: String = RrkAssets.SCRAPBOOK_READER_SEQUENCES[season]
	reader.set_placed_position(RrkAssets.SCRAPBOOK_READER_POSITIONS[season])
	reader.show_cel(int(reader.sequences[sequence_name].placements[0].frame))
	var cels = rules.cels(season)
	for ii in tray.size():
		tray[ii].visible = ii < cels.size()
		if ii < cels.size():
			tray[ii].show_cel(cels[ii])
			tray[ii].set_placed_position(rules.tray_position(season, ii))

func play_idle() -> void:
	var player: RrkAnimationPlayer = null
	if rules.season == Season.AUTUMN:
		player = leaves
	elif rules.season == Season.WINTER:
		player = squirrel
	if player != null:
		player.move_to_front()
		_run(player, true)

func reader_rect() -> Rect2i:
	return Rect2i(reader.cel_origin, reader.cel_regions[reader.current_cel].size)

func item_at(point: Vector2i) -> RrkAnimationPlayer:
	var found: RrkAnimationPlayer = null
	for item in tray + placed:
		if item.visible and item.current_cel_pixel(Vector2(point)) and (found == null or item.get_index() > found.get_index()):
			found = item
	return found

func pick_up(point: Vector2i) -> bool:
	var item = item_at(point)
	if held != null or item == null:
		return false
	held = item
	_held_origin = item.placed_position()
	_grab_offset = point - _held_origin
	item.z_index = screen.layer_base + RrkAssets.SCRAPBOOK_HELD_LAYER
	item.move_to_front()
	return true

func move_held(point: Vector2i) -> void:
	if held != null:
		held.set_placed_position(point - _grab_offset)

func drop_held(point: Vector2i) -> int:
	move_held(point)
	var item = held
	var cel = item.current_cel
	var position = item.placed_position()
	var discarded = RrkSeasonsScrapbookRules.is_discarded(position)
	var landing = RrkSeasonsScrapbookRules.placed_position(position, item.cel_regions[cel].size)
	if tray.has(item):
		put_back()
		if not discarded:
			_add_placed(cel, landing)
		return cel
	held = null
	if discarded:
		placed.erase(item)
		_free_item(item)
	else:
		_rest(item, landing)
	return cel

func put_back() -> void:
	if held != null:
		_rest(held, _held_origin)
		held = null

func clear_placed() -> void:
	held = null
	for item in placed:
		_free_item(item)
	placed.clear()

func print_sprites() -> Array:
	var canvas: Array = [sun, water, leaves, squirrel, reader] + animations + placed
	canvas.sort_custom(func(first, second): return first.get_index() < second.get_index())
	return canvas

func _add_placed(cel: int, position: Vector2i) -> void:
	var item = screen.load_sheet(RrkAssets.SCRAPBOOK_CLIPART, RrkAssets.SCRAPBOOK_LAYER)
	item.show_cel(cel)
	_rest(item, position)
	placed.append(item)

func _rest(item: RrkAnimationPlayer, position: Vector2i) -> void:
	item.z_index = screen.layer_base + RrkAssets.SCRAPBOOK_LAYER
	item.set_placed_position(position)

func _free_item(item: RrkAnimationPlayer) -> void:
	screen.players.erase(item)
	item.get_parent().remove_child(item)
	item.queue_free()

func _hidden(sheet_key: String) -> RrkAnimationPlayer:
	var player = screen.load_sheet(sheet_key, RrkAssets.SCRAPBOOK_LAYER)
	player.visible = false
	return player

func _run(player: RrkAnimationPlayer, shown: bool) -> void:
	player.visible = shown
	if shown:
		player.play_sequence(RrkAssets.SCRAPBOOK_ANIMATE_SEQUENCE)
	else:
		player.stop()
