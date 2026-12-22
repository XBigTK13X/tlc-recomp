class_name RrkBridgeGate
extends RrkGatewayPath

const CHOICE_PREFIX = "choice_"
const VISITED_INDEX = 6
const IDLE_TICKS = 140
const IDLE_PROPS = ["turtle", "rope", "frog", "squirrel"]
const MEND_TICKS = 5

var rules: RrkBridgeGateRules = null
var boards: Array = []
var piles: Array = []
var cards: Array = []
var dust: RrkAnimationPlayer = null
var is_solved = false
var is_crossable = false
var picked_slot = -1
var mended = 0
var mend_ticks = 0

static func choice_spot(slot: int) -> String:
	return CHOICE_PREFIX + str(slot)

func build(gateway: RrkGatewayScreen) -> void:
	super(gateway)
	var tables: Dictionary = screen.words().table(RrkAssets.TABLE_BRIDGE_LAYOUTS)
	var rows: Array = tables["large" if RrkBridgeGateRules.is_large(screen.session().counter(screen.path)) else "small"]
	rules = RrkBridgeGateRules.create(rows[screen.rng.randi_range(0, rows.size() - 1)], screen.rng)
	for board_cel in RrkBridgeGateRules.BOARD_COUNT:
		var board = screen.load_sheet(RrkAssets.P3_GATEWAY_SLATS, RrkAssets.P3_GATEWAY_BOARD_LAYER + RrkBridgeGateRules.BOARD_COUNT - 1 - board_cel)
		board.play_sequence(str(board_cel))
		board.visible = not rules.missing_boards.has(board_cel)
		boards.append(board)
	for slot in RrkBridgeGateRules.SLOT_COUNT:
		var number = rules.numbers[slot]
		piles.append(_piece(RrkBridgeGateRules.pile_cel(number), RrkAssets.P3_GATEWAY_PILE_POSITIONS[slot], RrkAssets.P3_GATEWAY_PILE_LAYER + slot))
		cards.append(_piece(RrkBridgeGateRules.card_cel(number), RrkAssets.P3_GATEWAY_CARD_POSITIONS[slot], RrkAssets.P3_GATEWAY_CARD_LAYER + slot))
		var area = _rect_of(piles[slot]).merge(_rect_of(cards[slot]))
		screen.hotspots.add_predicate(choice_spot(slot), area, _is_on_choice.bind(slot))
	dust = screen.load_sheet(RrkAssets.P3_GATEWAY_PILES, RrkAssets.P3_GATEWAY_DUST_LAYER)
	dust.sequences[RrkAssets.P3_GATEWAY_DUST_SEQUENCE].mode = RrkAnimationPlayer.Mode.ORIGIN
	dust.visible = false
	dust.sequence_finished.connect(func(_name): dust.visible = false)

func cast_config() -> Dictionary:
	return {
		"mattie_sheet": RrkAssets.P3_GATEWAY_MAT,
		"mattie_position": RrkAssets.P3_GATEWAY_MAT_POSITION,
		"mattie_layer": RrkAssets.P3_GATEWAY_MAT_LAYER,
		"mattie_sequences": RrkAssets.P3_GATEWAY_MAT_SEQUENCES,
		"crow_sheet": RrkAssets.P3_GATEWAY_CROW,
		"crow_position": RrkAssets.P3_GATEWAY_CROW_POSITION,
		"crow_layer": RrkAssets.P3_GATEWAY_CROW_LAYER,
		"crow_sequences": RrkAssets.P3_GATEWAY_CROW_SEQUENCES,
		"lenny_sheet": RrkAssets.P3_GATEWAY_LENNY,
		"lenny_position": RrkAssets.P3_GATEWAY_LENNY_POSITION,
		"lenny_layer": RrkAssets.P3_GATEWAY_LENNY_LAYER,
		"lenny_sequences": RrkAssets.P3_GATEWAY_LENNY_SEQUENCES,
		"props": RrkAssets.P3_GATEWAY_PROPS,
		"back_region": RrkAssets.P3_GATEWAY_BACK_REGION,
	}

func forward_region() -> Rect2i:
	return RrkAssets.P3_GATEWAY_FORWARD_REGION

func visited_index() -> int:
	return VISITED_INDEX

func idle_ticks() -> int:
	return IDLE_TICKS

func idle_props() -> Array:
	return IDLE_PROPS

func idle_draws() -> int:
	return IDLE_PROPS.size()

func locks_lines() -> bool:
	return true

func first_visit_lines() -> Array:
	return [
		{"actor": RrkGatewayCast.MATTIE, "clip": RrkAssets.P3_GATEWAY_MAT_GOAL_SOUND},
		{"actor": RrkGatewayCast.CROW, "clip": RrkAssets.P3_GATEWAY_CROW_FIRST_SOUND},
		{"actor": RrkGatewayCast.CROW, "clip": RrkAssets.P3_GATEWAY_CROW_GOAL_SOUND},
	]

func return_line() -> String:
	return RrkAssets.P3_GATEWAY_CROW_GOAL_SOUND

func crow_click_line() -> String:
	return RrkAssets.P3_GATEWAY_CROW_HELP_SOUND

func mattie_line() -> String:
	return RrkAssets.P3_GATEWAY_MAT_AFTER_SOUND if is_solved else RrkAssets.P3_GATEWAY_MAT_HINT_SOUND

func can_talk(actor: String) -> bool:
	if actor == RrkGatewayCast.CROW and screen.cast.crow_gone:
		return false
	return not screen.locked and not screen.cast.is_busy()

func click(spot_name: String) -> void:
	if not spot_name.begins_with(CHOICE_PREFIX) or screen.locked or is_solved:
		return
	var slot = int(spot_name.trim_prefix(CHOICE_PREFIX))
	screen.set_locked(true)
	screen.cast.stop_all()
	picked_slot = slot
	_raise(slot)
	var result = rules.judge(slot)
	if result == RrkBridgeGateRules.Result.SOLVED:
		_solve()
		return
	var too_many = result == RrkBridgeGateRules.Result.TOO_MANY
	screen.cast.scold_crow(RrkAssets.P3_GATEWAY_CROW_TOO_MANY_SOUND if too_many else RrkAssets.P3_GATEWAY_CROW_TOO_FEW_SOUND)
	screen.cast.then(_drop_pile)

func on_tick() -> void:
	if not is_solved or mended >= rules.missing():
		return
	mend_ticks += 1
	if mend_ticks % MEND_TICKS != 0:
		return
	boards[rules.mend_order()[mended]].visible = true
	mended += 1
	var left = rules.missing() - mended
	if left == 0:
		piles[picked_slot].visible = false
	else:
		piles[picked_slot].show_cel(RrkBridgeGateRules.pile_cel(left))

func release() -> void:
	boards.clear()
	piles.clear()
	cards.clear()
	dust = null
	super()

func _piece(cel: int, position: Vector2i, layer: int) -> RrkAnimationPlayer:
	var piece = screen.load_sheet(RrkAssets.P3_GATEWAY_PILES, layer)
	piece.set_placed_position(position)
	piece.show_cel(cel)
	return piece

func _rect_of(player: RrkAnimationPlayer) -> Rect2i:
	return Rect2i(player.cel_origin, player.cel_regions[player.current_cel].size)

func _is_on_choice(point: Variant, slot: int) -> bool:
	return [piles[slot], cards[slot]].any(func(piece): return piece.visible and piece.current_cel_pixel(Vector2(point)))

func _is_on_board(point: Variant, board: RrkAnimationPlayer) -> bool:
	return board.visible and board.current_cel_pixel(Vector2(point)) and not screen.cast.mattie.current_cel_pixel(Vector2(point))

func _raise(slot: int) -> void:
	piles[slot].set_placed_position(Vector2i(RrkAssets.P3_GATEWAY_PILE_POSITIONS[slot].x, RrkAssets.P3_GATEWAY_PILE_RAISED_Y))

func _drop_pile() -> void:
	var home: Vector2i = RrkAssets.P3_GATEWAY_PILE_POSITIONS[picked_slot]
	piles[picked_slot].set_placed_position(home)
	dust.set_placed_position(Vector2i(0, home.y))
	dust.visible = true
	dust.play_sequence(RrkAssets.P3_GATEWAY_DUST_SEQUENCE)
	picked_slot = -1
	screen.set_locked(false)

func _solve() -> void:
	is_solved = true
	screen.cast.cheer_crow(RrkAssets.P3_GATEWAY_CROW_RIGHT_SOUND)
	screen.cast.animate(screen.cast.crow, RrkAssets.P3_GATEWAY_CROW_SEQUENCES.leave)
	screen.cast.then(_crow_left)

func _crow_left() -> void:
	screen.cast.dismiss_crow()
	for piece in piles + cards:
		piece.visible = false
	screen.cast.say_mattie(RrkAssets.P3_GATEWAY_MAT_GO_ON_SOUND)
	screen.cast.then(_open_bridge)

func _open_bridge() -> void:
	is_crossable = true
	solved.emit()
	for board in boards:
		var area = _rect_of(board)
		screen.hotspots.add_predicate(RrkGatewayScreen.FORWARD_SPOT, area, _is_on_board.bind(board))
	screen.set_locked(false)
