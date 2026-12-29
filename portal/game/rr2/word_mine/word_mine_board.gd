class_name Rr2WordMineBoard
extends RefCounted

var screen: Rr2WordMineScreen
var level: int = 0
var ambient: TlcActor = null
var mat: TlcActor = null
var level_cover: TlcActor = null
var body: TlcActor = null
var head: TlcActor = null
var idle_head: TlcActor = null
var poses: Array[TlcActor] = []
var tiles: Array[TlcActor] = []
var answer_cart: TlcActor = null
var wrong_cart: TlcActor = null
var outline: TlcActor = null
var gems: Array[TlcActor] = []
var sparkles: Array[TlcActor] = []
var gold_convert: TlcActor = null
var gold: Array[TlcActor] = []
var pick_puff: TlcActor = null
var tile_burst: TlcActor = null
var praise_critter: TlcActor = null
var praise_variants: Array[TlcActor] = []
var tile_labels: Array[TlcTextLabel] = []
var outline_label: TlcTextLabel = null
var rectangles: Array[TlcInkRect] = []
var selected_tile: int = -1
var _sparkle_delays: Array[int] = []

static func create(board_screen: Rr2WordMineScreen, board_level: int) -> Rr2WordMineBoard:
	var board = Rr2WordMineBoard.new()
	board.screen = board_screen
	board.level = board_level
	board._build()
	return board

func _build() -> void:
	if level == Rr2WordMineRules.TYPING_LEVEL:
		_paint_rectangles()
	ambient = _actor(Rr2Assets.WORD_MINE_AMBIENT, Rr2Assets.WORD_MINE_AMBIENT_LAYER, Rr2Assets.WORD_MINE_AMBIENT_POSITION)
	ambient.play(Rr2Assets.SheetTrack.FIRST)
	mat = _actor(Rr2Assets.WORD_MINE_MAT, Rr2Assets.WORD_MINE_MAT_LAYER, Rr2Assets.WORD_MINE_MAT_POSITION)
	_still(mat)
	level_cover = _actor(Rr2Assets.WORD_MINE_LEVEL_COVER, Rr2Assets.WORD_MINE_LEVEL_COVER_LAYER, Rr2Assets.WORD_MINE_LEVEL_COVER_POSITION)
	_build_rabbit()
	_build_carts()
	_build_rewards()
	pick_puff = _actor(Rr2Assets.WORD_MINE_PICK_PUFF, Rr2Assets.WORD_MINE_EFFECT_LAYER, Vector2i.ZERO)
	tile_burst = _actor(Rr2Assets.WORD_MINE_TILE_BURST, Rr2Assets.WORD_MINE_EFFECT_LAYER, Vector2i.ZERO)
	praise_critter = _actor(Rr2Assets.WORD_MINE_PRAISE_CRITTER, Rr2Assets.WORD_MINE_EFFECT_LAYER, Vector2i.ZERO)
	for sheet_key in Rr2Assets.WORD_MINE_PRAISE_VARIANTS:
		praise_variants.append(_actor(sheet_key, Rr2Assets.WORD_MINE_EFFECT_LAYER, Vector2i.ZERO))

func _build_rabbit() -> void:
	body = _actor(Rr2Assets.WORD_MINE_BODY, Rr2Assets.WORD_MINE_BODY_LAYER, Rr2Assets.WORD_MINE_BODY_POSITION)
	body.play(Rr2Assets.SheetTrack.FIRST)
	head = _actor(Rr2Assets.WORD_MINE_HEAD, Rr2Assets.WORD_MINE_HEAD_LAYER, Rr2Assets.WORD_MINE_HEAD_POSITION)
	head.play(Rr2Assets.SheetTrack.FIRST)
	idle_head = _actor(Rr2Assets.WORD_MINE_IDLE_HEAD, Rr2Assets.WORD_MINE_HEAD_LAYER, Rr2Assets.WORD_MINE_HEAD_POSITION)
	for ii in Rr2Assets.WORD_MINE_REACTIONS.size():
		poses.append(_actor(Rr2Assets.WORD_MINE_REACTIONS[ii], Rr2Assets.WORD_MINE_REACTION_LAYER, Rr2Assets.WORD_MINE_REACTION_POSITIONS[ii]))

func _build_carts() -> void:
	var tile_count = Rr2WordMineRules.CART_COUNT if level == Rr2WordMineRules.TYPING_LEVEL else Rr2WordMineRules.TILE_COUNT
	for ii in tile_count:
		var tile = screen.create_placed_actor(Rr2Assets.word_mine_tile_sheet(level, ii), Rr2Assets.WORD_MINE_TILE_LAYER, tile_position(ii))
		tile.screen_callback.connect(_on_tile_callback.bind(ii))
		tiles.append(tile)
		tile_labels.append(_text_label())
	answer_cart = _actor(Rr2Assets.word_mine_tile_sheet(level, Rr2Assets.WORD_MINE_ANSWER_CART_OFFSET), Rr2Assets.WORD_MINE_ANSWER_CART_LAYER, Rr2Assets.WORD_MINE_ANSWER_CART_POSITION)
	wrong_cart = _actor(Rr2Assets.word_mine_tile_sheet(level, Rr2Assets.WORD_MINE_WRONG_CART_OFFSET), Rr2Assets.WORD_MINE_WRONG_CART_LAYER, Rr2Assets.WORD_MINE_WRONG_CART_POSITION)
	outline = _actor(Rr2Assets.word_mine_tile_sheet(level, Rr2Assets.WORD_MINE_OUTLINE_OFFSET), Rr2Assets.WORD_MINE_OUTLINE_LAYER, Vector2i.ZERO)
	outline_label = _text_label()

func _build_rewards() -> void:
	for ii in Rr2WordMineRules.GEMS_PER_LEVEL:
		gems.append(_actor(Rr2Assets.word_mine_tile_sheet(level, Rr2Assets.WORD_MINE_GEM_OFFSET), Rr2Assets.WORD_MINE_GEM_LAYER, Rr2Assets.WORD_MINE_GEM_POSITIONS[ii]))
	for ii in Rr2Assets.WORD_MINE_SPARKLE_COUNT:
		sparkles.append(_actor(Rr2Assets.WORD_MINE_SPARKLE, Rr2Assets.WORD_MINE_SPARKLE_LAYER, Vector2i.ZERO))
		_sparkle_delays.append(0)
	gold_convert = _actor(Rr2Assets.WORD_MINE_GOLD_CONVERT, Rr2Assets.WORD_MINE_GOLD_CONVERT_LAYER, Rr2Assets.WORD_MINE_GOLD_CONVERT_POSITION)
	for ii in Rr2WordMineRules.ITEMS_PER_GEM:
		gold.append(_actor(Rr2Assets.WORD_MINE_GOLD_ITEM, Rr2Assets.WORD_MINE_GOLD_ITEM_LAYER, Rr2Assets.WORD_MINE_GOLD_ITEM_POSITIONS[ii]))

func _actor(sheet_key: String, layer: int, base_position: Vector2i) -> TlcActor:
	var actor = screen.create_placed_actor(sheet_key, layer, base_position)
	actor.screen_callback.connect(_on_effect_callback)
	return actor

func _still(actor: TlcActor) -> void:
	actor.show_still(Rr2Assets.SheetTrack.FIRST)
	actor.step()

func _text_label() -> TlcTextLabel:
	var label = screen.create_text_label(Rr2Assets.WORD_MINE_FONT, "", Rr2Assets.WORD_MINE_INK, Vector2i.ZERO, TlcTextLabel.Alignment.CENTER)
	label.visible = false
	return label

func _paint_rectangles() -> void:
	for rect in Rr2Assets.WORD_MINE_TYPING_RECTS:
		var rectangle = TlcInkRect.create(rect, Rr2Assets.WORD_MINE_INK, true)
		screen.stage.background.add_child(rectangle)
		rectangles.append(rectangle)

func release() -> void:
	for label in tile_labels + [outline_label]:
		if is_instance_valid(label):
			_attach(label, screen.stage.text_layer)
	for rectangle in rectangles:
		rectangle.get_parent().remove_child(rectangle)
		rectangle.free()
	rectangles.clear()

static func tile_position(tile_index: int) -> Vector2i:
	return Rr2Assets.WORD_MINE_TILE_RECTS[tile_index].position

func show_counts(item_count: int, gem_count: int) -> void:
	for ii in gold.size():
		if ii < item_count:
			_still(gold[ii])
	for ii in gems.size():
		if ii < gem_count:
			_still(gems[ii])

func show_round(word_round: Rr2WordMineRound) -> void:
	set_selection(-1)
	for ii in tiles.size():
		tiles[ii].layer = Rr2Assets.WORD_MINE_TILE_LAYER
		_still(tiles[ii])
		tile_labels[ii].set_text(word_round.tiles[ii].text if level != Rr2WordMineRules.TYPING_LEVEL else "")
	sync_labels()

func send_tile(tile_index: int) -> TlcActor:
	var tile = tiles[tile_index]
	tile.layer = Rr2Assets.WORD_MINE_LEAVING_TILE_LAYER
	tile.play(Rr2Assets.SheetTrack.FIRST)
	return tile

func set_selection(tile_index: int) -> void:
	selected_tile = tile_index
	if tile_index < 0:
		outline.hide_actor()
		for ii in sparkles.size():
			sparkles[ii].hide_actor()
	else:
		outline.set_base_position(tile_position(tile_index))
		_still(outline)
		outline_label.set_text(tile_labels[tile_index].text)
		for ii in sparkles.size():
			sparkles[ii].layer = Rr2Assets.WORD_MINE_SPARKLE_LAYER
			_sparkle_delays[ii] = _roll(Rr2Assets.WORD_MINE_SPARKLE_DELAY_TICKS)
	sync_labels()

func tick() -> void:
	_tick_selection_sparkles()
	sync_labels()

func sync_labels() -> void:
	for ii in tile_labels.size():
		_place_on_cart(tile_labels[ii], tiles[ii])
	_place_on_cart(outline_label, outline)

func _place_on_cart(label: TlcTextLabel, cart: TlcActor) -> void:
	label.visible = cart.is_active() and not cart.drawn_cels.is_empty() and not label.text.is_empty()
	if not label.visible:
		return
	_attach(label, cart)
	var drawn: Dictionary = cart.drawn_cels[0]
	label.place(drawn.position + cart.sheet.cel_size(drawn.cel) / 2 + Rr2Assets.WORD_MINE_TILE_TEXT_OFFSET)

func _attach(node: Node2D, parent: Node) -> void:
	if node.get_parent() == parent:
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	parent.add_child(node)

func _tick_selection_sparkles() -> void:
	if selected_tile < 0:
		return
	var rect: Rect2i = Rr2Assets.WORD_MINE_TILE_RECTS[selected_tile]
	for ii in sparkles.size():
		if sparkles[ii].is_active():
			continue
		if _sparkle_delays[ii] > 0:
			_sparkle_delays[ii] -= 1
			continue
		var offset_x = Rr2Assets.WORD_MINE_SPARKLE_INSET + _roll(rect.size.x - Rr2Assets.WORD_MINE_SPARKLE_INSET)
		var offset_y = _roll(rect.size.y - Rr2Assets.WORD_MINE_SPARKLE_BOTTOM_MARGIN)
		sparkles[ii].set_base_position(rect.position + Vector2i(offset_x, offset_y))
		sparkles[ii].play(Rr2Assets.SheetTrack.FIRST)
		_sparkle_delays[ii] = _roll(Rr2Assets.WORD_MINE_SPARKLE_DELAY_TICKS)

func burst_around(actor: TlcActor, layer: int) -> void:
	var center = actor.drawn_cels[0].position if not actor.drawn_cels.is_empty() else actor.base_position
	for sparkle in sparkles:
		sparkle.layer = layer
		sparkle.set_base_position(center + Vector2i(_roll(Rr2Assets.WORD_MINE_BURST_SPREAD.x), _roll(Rr2Assets.WORD_MINE_BURST_SPREAD.y)))
		sparkle.play(Rr2Assets.SheetTrack.FIRST)

func are_sparkles_hidden() -> bool:
	return sparkles.all(func(sparkle): return not sparkle.is_active())

func play_tile_burst(tile_index: int) -> void:
	_play_creature(tile_burst, Rr2Assets.SheetTrack.FIRST, tile_position(tile_index) + Rr2Assets.WORD_MINE_BURST_OFFSET)

func show_praise(tile_index: int, value: int) -> TlcActor:
	var actor = praise_critter
	var track = value
	if value == Rr2WordMineScripts.PRAISE_BURST:
		actor = tile_burst
		track = Rr2Assets.SheetTrack.FIRST
	elif value == Rr2WordMineScripts.PRAISE_VARIANT:
		actor = praise_variants[_roll(praise_variants.size())]
		track = Rr2Assets.SheetTrack.FIRST
	_play_creature(actor, track, tile_position(tile_index) + Rr2Assets.WORD_MINE_BURST_OFFSET)
	return actor

func hide_creature() -> void:
	for actor in _creatures():
		actor.hide_actor()

func _creatures() -> Array:
	return [pick_puff, tile_burst, praise_critter] + praise_variants

func _play_creature(actor: TlcActor, track: int, point: Vector2i) -> void:
	for other in _creatures():
		if other != actor:
			other.hide_actor()
	actor.set_base_position(point)
	actor.play(track)

func clear_effects() -> void:
	hide_creature()
	for actor in [level_cover, answer_cart, wrong_cart, gold_convert]:
		actor.hide_actor()

func add_gold(item_index: int) -> void:
	gold[item_index].layer = Rr2Assets.WORD_MINE_NEW_GOLD_ITEM_LAYER
	_still(gold[item_index])
	burst_around(gold[item_index], Rr2Assets.WORD_MINE_SPARKLE_LAYER)

func convert_gold() -> TlcActor:
	for item in gold:
		item.hide_actor()
		item.layer = Rr2Assets.WORD_MINE_GOLD_ITEM_LAYER
	gold_convert.play(Rr2Assets.SheetTrack.FIRST)
	return gold_convert

func add_gem(gem_index: int) -> void:
	_still(gems[gem_index])
	burst_around(gems[gem_index], Rr2Assets.WORD_MINE_GEM_SPARKLE_LAYER)

func set_body(track: int) -> void:
	if is_posing():
		set_head(Rr2Assets.SheetTrack.FIRST)
	body.play(track)

func rest_rabbit() -> void:
	set_head(Rr2Assets.SheetTrack.FIRST)
	set_body(Rr2Assets.SheetTrack.FIRST)

func set_head(track: int) -> void:
	_restore_body()
	idle_head.hide_actor()
	head.play(track)

func show_idle_head(track: int) -> void:
	_restore_body()
	head.hide_actor()
	idle_head.play(track)

func show_pose(pose_index: int) -> TlcActor:
	for actor in [body, head, idle_head] + poses:
		actor.hide_actor()
	poses[pose_index].play(Rr2Assets.SheetTrack.FIRST)
	return poses[pose_index]

func is_posing() -> bool:
	return poses.any(func(pose): return pose.is_active())

func _restore_body() -> void:
	if not is_posing():
		return
	for pose in poses:
		pose.hide_actor()
	body.play(Rr2Assets.SheetTrack.FIRST)

func set_scene_visible(shown: bool) -> void:
	for actor in [ambient, mat, body, head, idle_head] + poses + gems + gold:
		actor.visible = shown

func hide_board() -> void:
	set_selection(-1)
	set_scene_visible(false)
	for actor in [level_cover, answer_cart, wrong_cart, gold_convert] + _creatures() + tiles:
		actor.visible = false

func _roll(count: int) -> int:
	return screen.stage.random.randi_range(0, count - 1)

func _on_effect_callback(code: int, event: TlcAnimationEvent) -> void:
	if code == Rr2Assets.WORD_MINE_EFFECT_CALLBACK:
		screen.play_effect(Rr2Assets.word_mine_sound(event.offset_x))

func _on_tile_callback(code: int, event: TlcAnimationEvent, tile_index: int) -> void:
	_on_effect_callback(code, event)
	if code == Rr2Assets.WORD_MINE_EFFECT_CALLBACK and event.offset_x == Rr2Assets.WORD_MINE_PUFF_CALLBACK_ID:
		_play_creature(pick_puff, Rr2Assets.SheetTrack.FIRST, tile_position(tile_index))
