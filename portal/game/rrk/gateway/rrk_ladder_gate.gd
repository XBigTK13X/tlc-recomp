class_name RrkLadderGate
extends RrkGatewayPath

const ARROW_PREFIX = "arrow_"
const VISITED_INDEX = 3
const IDLE_TICKS = 130
const IDLE_PROPS = ["frog", "goat", "moose", "bird", "squirrel"]
const UNLIT_CEL = 0
const LIT_CEL = 1
const HEIGHT_MOVES = [RrkLadderGateRules.Move.UP, RrkLadderGateRules.Move.DOWN]
const SIDE_MOVES = [RrkLadderGateRules.Move.LEFT, RrkLadderGateRules.Move.RIGHT]
const FEEDBACK_SOUNDS = {
	RrkLadderGateRules.Feedback.CLOSER: RrkAssets.P4_GATEWAY_CROW_CLOSER_SOUND,
	RrkLadderGateRules.Feedback.TOO_HIGH: RrkAssets.P4_GATEWAY_CROW_TOO_HIGH_SOUND,
	RrkLadderGateRules.Feedback.TOO_LOW: RrkAssets.P4_GATEWAY_CROW_TOO_LOW_SOUND,
	RrkLadderGateRules.Feedback.HEIGHT_RIGHT: RrkAssets.P4_GATEWAY_CROW_HEIGHT_RIGHT_SOUND,
	RrkLadderGateRules.Feedback.POSITION_RIGHT: RrkAssets.P4_GATEWAY_CROW_POSITION_RIGHT_SOUND,
	RrkLadderGateRules.Feedback.PASSED: RrkAssets.P4_GATEWAY_CROW_PASSED_SOUND,
}

var rules: RrkLadderGateRules = null
var ladder: RrkAnimationPlayer = null
var pole: RrkAnimationPlayer = null
var trees: Array = []
var arrows: Dictionary = {}
var is_solved = false

var _first_visit = false

static func arrow_spot(move: RrkLadderGateRules.Move) -> String:
	return ARROW_PREFIX + str(move)

func build(gateway: RrkGatewayScreen) -> void:
	super(gateway)
	_first_visit = not screen.session().visited(VISITED_INDEX)
	screen.session().mark_visited(VISITED_INDEX)
	rules = RrkLadderGateRules.create(screen.session().counter(screen.path), screen.rng)
	ladder = screen.load_sheet(RrkAssets.P4_GATEWAY_LADDER, RrkAssets.P4_GATEWAY_LADDER_LAYER)
	ladder.anchor = RrkAnimationPlayer.Anchor.TOP_LEFT
	_place_ladder()
	for piece in RrkAssets.P4_GATEWAY_TREE_CELS:
		trees.append(_still(RrkAssets.P4_GATEWAY_TREES, piece.layer, piece.position, piece.cel))
	pole = _still(RrkAssets.P4_GATEWAY_POLE, RrkAssets.P4_GATEWAY_POLE_LAYER, RrkAssets.P4_GATEWAY_POLE_POSITION, 0)
	for move in HEIGHT_MOVES + SIDE_MOVES:
		if rules.allows(move):
			_add_arrow(move, LIT_CEL if HEIGHT_MOVES.has(move) else UNLIT_CEL)
	for prop_name in IDLE_PROPS:
		screen.cast.props[prop_name].player.rewinds = true

func cast_config() -> Dictionary:
	return {
		"mattie_sheet": RrkAssets.P4_GATEWAY_MAT,
		"mattie_position": RrkAssets.P4_GATEWAY_MAT_POSITION,
		"mattie_layer": RrkAssets.P4_GATEWAY_MAT_LAYER,
		"mattie_sequences": RrkAssets.P4_GATEWAY_MAT_SEQUENCES,
		"crow_sheet": RrkAssets.P4_GATEWAY_CROW,
		"crow_position": RrkAssets.P4_GATEWAY_CROW_POSITION,
		"crow_layer": RrkAssets.P4_GATEWAY_CROW_LAYER,
		"crow_sequences": RrkAssets.P4_GATEWAY_CROW_SEQUENCES,
		"lenny_sheet": RrkAssets.P4_GATEWAY_SPEAKER,
		"lenny_position": RrkAssets.P4_GATEWAY_LENNY_POSITION,
		"lenny_layer": RrkAssets.P4_GATEWAY_LENNY_LAYER,
		"lenny_sequences": RrkAssets.P4_GATEWAY_LENNY_SEQUENCES,
		"props": RrkAssets.P4_GATEWAY_PROPS,
		"back_region": RrkAssets.P4_GATEWAY_BACK_REGION,
		"back_region_layer": RrkAssets.P4_GATEWAY_BACK_REGION_LAYER,
	}

func forward_region() -> Rect2i:
	return RrkAssets.P4_GATEWAY_FORWARD_REGION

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

func play_entry(_screen_first_visit: bool) -> void:
	var cast = screen.cast
	if rules.two_axis:
		cast.then(_light.bind(HEIGHT_MOVES, true))
		cast.say_crow(RrkAssets.P4_GATEWAY_CROW_GOAL_TWO_SOUND)
		cast.then(_light.bind(HEIGHT_MOVES, false))
		cast.then(_light.bind(SIDE_MOVES, true))
		cast.say_crow(RrkAssets.P4_GATEWAY_CROW_GOAL_TWO_B_SOUND)
		cast.then(_light.bind(SIDE_MOVES, false))
	else:
		if _first_visit:
			cast.say_mattie(RrkAssets.P4_GATEWAY_MAT_GOAL_SOUND)
			cast.say_crow(RrkAssets.P4_GATEWAY_CROW_FIRST_SOUND)
		cast.then(_light.bind(HEIGHT_MOVES, true))
		cast.say_crow(RrkAssets.P4_GATEWAY_CROW_GOAL_ONE_SOUND)
		cast.then(_light.bind(HEIGHT_MOVES, false))
	cast.then(screen.set_locked.bind(false))

func crow_click_line() -> String:
	return RrkAssets.P4_GATEWAY_CROW_HELP_TWO_SOUND if rules.two_axis else RrkAssets.P4_GATEWAY_CROW_HELP_ONE_SOUND

func mattie_line() -> String:
	return RrkAssets.P4_GATEWAY_MAT_AFTER_SOUND if is_solved else RrkAssets.P4_GATEWAY_MAT_HINT_SOUND

func can_talk(actor: String) -> bool:
	if actor == RrkGatewayCast.CROW and screen.cast.crow_gone:
		return false
	return not screen.locked and not screen.cast.is_busy()

func is_animal_playing() -> bool:
	return IDLE_PROPS.any(func(prop_name): return screen.cast.props[prop_name].player.playing)

func click(spot_name: String) -> void:
	if not spot_name.begins_with(ARROW_PREFIX) or screen.locked or is_solved or is_animal_playing():
		return
	var move = int(spot_name.trim_prefix(ARROW_PREFIX)) as RrkLadderGateRules.Move
	if not rules.allows(move):
		return
	var feedback = rules.move(move)
	_place_ladder()
	screen.set_locked(true)
	if feedback == RrkLadderGateRules.Feedback.SOLVED:
		_solve()
		return
	screen.cast.say_crow(FEEDBACK_SOUNDS[feedback])
	screen.cast.then(screen.set_locked.bind(false))

func release() -> void:
	ladder = null
	pole = null
	trees.clear()
	arrows.clear()
	super()

func _still(sheet_key: String, layer: int, position: Vector2i, cel: int) -> RrkAnimationPlayer:
	var player = screen.load_sheet(sheet_key, layer)
	player.set_placed_position(position)
	player.show_cel(cel)
	return player

func _add_arrow(move: RrkLadderGateRules.Move, cel: int) -> void:
	var arrow = _still(RrkAssets.P4_GATEWAY_ARROW_SHEETS[move], RrkAssets.P4_GATEWAY_ARROW_LAYER, RrkAssets.P4_GATEWAY_ARROW_POSITIONS[move], cel)
	arrows[move] = arrow
	screen.hotspots.add_rect(arrow_spot(move), Rect2i(arrow.placed_position(), arrow.cel_regions[cel].size))

func _place_ladder() -> void:
	ladder.show_cel(rules.height)
	var top = RrkAssets.P4_GATEWAY_LADDER_BOTTOM - ladder.cel_regions[rules.height].size.y
	ladder.set_placed_position(Vector2i(RrkLadderGateRules.ladder_x(rules.position), top))

func _light(moves: Array, lit: bool) -> void:
	for move in moves:
		if arrows.has(move):
			arrows[move].show_cel(LIT_CEL if lit else UNLIT_CEL)

func _solve() -> void:
	is_solved = true
	var cast = screen.cast
	cast.animate(cast.crow, RrkAssets.P4_GATEWAY_CROW_EXCITE_SEQUENCE)
	cast.cheer_crow(RrkAssets.P4_GATEWAY_CROW_RIGHT_SOUND)
	cast.animate(cast.crow, RrkAssets.P4_GATEWAY_CROW_SEQUENCES.leave)
	cast.then(_crow_left)

func _crow_left() -> void:
	screen.cast.dismiss_crow()
	solved.emit()
	screen.cast.say_mattie(RrkAssets.P4_GATEWAY_MAT_AFTER_SOUND)
	screen.cast.then(screen.set_locked.bind(false))
