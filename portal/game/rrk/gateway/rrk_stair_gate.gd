class_name RrkStairGate
extends RrkGatewayPath

const CHOICE_PREFIX = "choice_"
const VISITED_INDEX = 3
const IDLE_TICKS = 150
const IDLE_PROPS = ["pie", "skunk", "rock", "hat", "lantern"]
const MATTIE_DRAW = 5
const CROW_DRAW = 6
const TAIL_DRAW = 7
const BLINK_TOGGLE_TICKS = 5
const BLINK_TOGGLE_COUNT = 4

var rules: RrkStairGateRules = null
var stairs: Array = []
var choices: Array = []
var preview: RrkAnimationPlayer = null
var is_solved = false
var picked_slot = -1
var blink_ticks = 0
var hint_index = 0

static func choice_spot(slot: int) -> String:
	return CHOICE_PREFIX + str(slot)

static func stair_position(height_id: int) -> Vector2i:
	return Vector2i(RrkAssets.P2_GATEWAY_STAIR_X[height_id], RrkAssets.P2_GATEWAY_CHOICE_OFFSET[height_id] + RrkAssets.P2_GATEWAY_STEP_BASE[height_id])

static func choice_position(slot: int, height_id: int) -> Vector2i:
	var origin = RrkAssets.P2_GATEWAY_CHOICE_ORIGIN
	return origin + Vector2i(slot * RrkAssets.P2_GATEWAY_CHOICE_SPACING, RrkAssets.P2_GATEWAY_CHOICE_OFFSET[height_id])

static func preview_position(missing_id: int, picked_id: int) -> Vector2i:
	return stair_position(missing_id) + Vector2i(0, RrkAssets.P2_GATEWAY_PREVIEW_OFFSET[missing_id][picked_id])

func build(gateway: RrkGatewayScreen) -> void:
	super(gateway)
	rules = RrkStairGateRules.create(screen.session().counter(screen.path), screen.rng)
	for height_id in RrkStairGateRules.HEIGHT_COUNT:
		var stair = _block(height_id, stair_position(height_id), RrkAssets.P2_GATEWAY_STAIR_LAYER + height_id)
		stair.visible = height_id != rules.missing
		stairs.append(stair)
	var count = rules.choices.size()
	for slot in count:
		var height_id = rules.choices[slot]
		var choice = _block(height_id, choice_position(slot, height_id), RrkAssets.P2_GATEWAY_CHOICE_LAYER - count + slot)
		choices.append(choice)
		var region = Rect2i(choice.placed_position(), choice.cel_regions[height_id].size)
		screen.hotspots.add_predicate(choice_spot(slot), region, _is_on_choice.bind(choice))
	preview = _block(rules.missing, stair_position(rules.missing), RrkAssets.P2_GATEWAY_STAIR_LAYER + rules.missing)
	preview.visible = false

func cast_config() -> Dictionary:
	return {
		"mattie_sheet": RrkAssets.P2_GATEWAY_MAT,
		"mattie_position": RrkAssets.P2_GATEWAY_MAT_POSITION,
		"mattie_layer": RrkAssets.P2_GATEWAY_MAT_LAYER,
		"mattie_sequences": RrkAssets.P2_GATEWAY_MAT_SEQUENCES,
		"crow_sheet": RrkAssets.P2_GATEWAY_CROW,
		"crow_position": RrkAssets.P2_GATEWAY_CROW_POSITION,
		"crow_layer": RrkAssets.P2_GATEWAY_CROW_LAYER,
		"crow_sequences": RrkAssets.P2_GATEWAY_CROW_SEQUENCES,
		"lenny_sheet": RrkAssets.P2_GATEWAY_LENNY,
		"lenny_position": RrkAssets.P2_GATEWAY_LENNY_POSITION,
		"lenny_layer": RrkAssets.P2_GATEWAY_LENNY_LAYER,
		"props": RrkAssets.P2_GATEWAY_PROPS,
		"back_region": RrkAssets.P2_GATEWAY_BACK_REGION,
	}

func forward_region() -> Rect2i:
	return RrkAssets.P2_GATEWAY_FORWARD_REGION

func visited_index() -> int:
	return VISITED_INDEX

func idle_ticks() -> int:
	return IDLE_TICKS

func idle_props() -> Array:
	return IDLE_PROPS

func first_visit_lines() -> Array:
	return [
		{"actor": RrkGatewayCast.MATTIE, "clip": RrkAssets.P2_GATEWAY_MAT_GOAL_SOUND},
		{"actor": RrkGatewayCast.CROW, "clip": RrkAssets.P2_GATEWAY_CROW_FIRST_SOUND},
	]

func return_line() -> String:
	return RrkAssets.P2_GATEWAY_CROW_AGAIN_SOUND

func crow_click_line() -> String:
	return RrkAssets.P2_GATEWAY_CROW_HELP_SOUND

func mattie_line() -> String:
	if is_solved:
		return RrkAssets.P2_GATEWAY_MAT_AFTER_SOUND
	var hints = RrkAssets.P2_GATEWAY_MAT_HINT_SOUNDS
	var line: String = hints[hint_index % hints.size()]
	hint_index += 1
	return line

func can_talk(actor: String) -> bool:
	var cast = screen.cast
	var player = cast.mattie if actor == RrkGatewayCast.MATTIE else cast.crow
	var sequences = RrkAssets.P2_GATEWAY_MAT_SEQUENCES if actor == RrkGatewayCast.MATTIE else RrkAssets.P2_GATEWAY_CROW_SEQUENCES
	return cast.current.get("actor", "") != actor and (not player.playing or player.sequence_name == sequences.rest)

func interrupt() -> void:
	screen.cast.stop_all()
	screen.cast.stop_lenny()

func idle_other(value: int) -> void:
	match value:
		MATTIE_DRAW:
			screen.on_hotspot(RrkGatewayScreen.MATTIE_SPOT)
		CROW_DRAW:
			if not is_solved:
				screen.on_hotspot(RrkGatewayScreen.CROW_SPOT)
		TAIL_DRAW:
			screen.cast.wag_tail()

func click(spot_name: String) -> void:
	if not spot_name.begins_with(CHOICE_PREFIX) or is_solved or picked_slot >= 0:
		return
	var slot = int(spot_name.trim_prefix(CHOICE_PREFIX))
	screen.set_locked(true)
	interrupt()
	choices[slot].visible = false
	var result = rules.judge(slot)
	if result == RrkStairGateRules.Result.SOLVED:
		_solve()
	else:
		_refuse(slot, result)

func on_tick() -> void:
	if picked_slot < 0:
		return
	blink_ticks += 1
	if blink_ticks % BLINK_TOGGLE_TICKS != 0:
		return
	if blink_ticks < BLINK_TOGGLE_TICKS * BLINK_TOGGLE_COUNT:
		preview.visible = not preview.visible
		return
	preview.visible = false
	choices[picked_slot].visible = true
	picked_slot = -1
	screen.set_locked(false)

func release() -> void:
	stairs.clear()
	choices.clear()
	preview = null
	super()

func _block(height_id: int, position: Vector2i, layer: int) -> RrkAnimationPlayer:
	var block = screen.load_sheet(RrkAssets.P2_GATEWAY_STEPS, layer)
	block.set_placed_position(position)
	block.show_cel(height_id)
	return block

func _is_on_choice(point: Variant, choice: RrkAnimationPlayer) -> bool:
	return choice.visible and choice.current_cel_pixel(Vector2(point)) and not screen.cast.mattie.current_cel_pixel(Vector2(point))

func _refuse(slot: int, result: RrkStairGateRules.Result) -> void:
	picked_slot = slot
	blink_ticks = 0
	var picked_id = rules.choices[slot]
	preview.set_placed_position(preview_position(rules.missing, picked_id))
	preview.show_cel(picked_id)
	preview.visible = true
	var too_tall = result == RrkStairGateRules.Result.TOO_TALL
	screen.cast.say_crow(RrkAssets.P2_GATEWAY_CROW_TOO_TALL_SOUND if too_tall else RrkAssets.P2_GATEWAY_CROW_TOO_SHORT_SOUND)

func _solve() -> void:
	is_solved = true
	stairs[rules.missing].visible = true
	solved.emit()
	screen.cast.cheer_crow(RrkAssets.P2_GATEWAY_CROW_RIGHT_SOUND)
	screen.cast.animate(screen.cast.crow, RrkAssets.P2_GATEWAY_CROW_SEQUENCES.leave)
	screen.cast.then(_crow_left)
	screen.cast.say_mattie(RrkAssets.P2_GATEWAY_MAT_GO_ON_SOUND)

func _crow_left() -> void:
	screen.cast.dismiss_crow()
	screen.set_locked(false)
