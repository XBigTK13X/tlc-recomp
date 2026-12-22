class_name RrkKeyGate
extends RrkGatewayPath

const KEY_PREFIX = "key_"
const IDLE_TICKS = 120
const IDLE_PROPS = ["spider", "fish", "wood", "post", "owl"]

var rules: RrkKeyGateRules = null
var gate: RrkAnimationPlayer = null
var lock: RrkAnimationPlayer = null
var keys: Array = []
var keys_enabled = true
var is_solved = false
var gate_line_done = false

static func key_spot(index: int) -> String:
	return KEY_PREFIX + str(index)

func build(gateway: RrkGatewayScreen) -> void:
	super(gateway)
	rules = RrkKeyGateRules.create(screen.session().counter(screen.path), screen.rng)
	gate = screen.load_sheet(RrkAssets.P1_GATEWAY_GATE, RrkAssets.P1_GATEWAY_GATE_LAYER)
	gate.set_placed_position(RrkAssets.P1_GATEWAY_GATE_POSITION)
	lock = screen.load_sheet(RrkAssets.P1_GATEWAY_LOCKKEY, RrkAssets.P1_GATEWAY_LOCK_LAYER)
	lock.set_placed_position(RrkAssets.P1_GATEWAY_LOCK_POSITION)
	lock.show_cel(rules.target_shape())
	for ii in RrkAssets.P1_GATEWAY_KEY_POSITIONS.size():
		var key = screen.load_sheet(RrkAssets.P1_GATEWAY_LOCKKEY, RrkAssets.P1_GATEWAY_KEY_LAYER)
		key.set_placed_position(RrkAssets.P1_GATEWAY_KEY_POSITIONS[ii])
		keys.append(key)
		if ii >= rules.key_count:
			key.visible = false
			continue
		key.show_cel(RrkKeyGateRules.key_cel(rules.shapes[ii], rules.colors[ii]))
		screen.hotspots.add_rect(key_spot(ii), Rect2i(key.placed_position(), key.cel_regions[key.current_cel].size))
	apply_palette()

func apply_palette() -> void:
	var bytes = screen.module.host.pack.palette_bytes(RrkAssets.gateway_background(screen.path))
	var patched = RrkKeyGateRules.lock_palette(bytes, rules.target_color())
	var image = Image.create_from_data(patched.size() / RrkKeyGateRules.PALETTE_ENTRY_BYTES, 1, false, Image.FORMAT_RGB8, patched)
	screen.stage.set_palette_texture(ImageTexture.create_from_image(image))

func resume() -> void:
	apply_palette()

func cast_config() -> Dictionary:
	return {
		"mattie_sheet": RrkAssets.P1_GATEWAY_MAT,
		"mattie_position": RrkAssets.P1_GATEWAY_MAT_POSITION,
		"mattie_layer": RrkAssets.P1_GATEWAY_MAT_LAYER,
		"mattie_sequences": RrkAssets.P1_GATEWAY_MAT_SEQUENCES,
		"crow_sheet": RrkAssets.P1_GATEWAY_CROW,
		"crow_position": RrkAssets.P1_GATEWAY_CROW_POSITION,
		"crow_layer": RrkAssets.P1_GATEWAY_CROW_LAYER,
		"crow_sequences": RrkAssets.P1_GATEWAY_CROW_SEQUENCES,
		"lenny_sheet": RrkAssets.P1_GATEWAY_SPEAKER,
		"lenny_position": RrkAssets.P1_GATEWAY_LENNY_POSITION,
		"lenny_layer": RrkAssets.P1_GATEWAY_LENNY_LAYER,
		"props": RrkAssets.P1_GATEWAY_PROPS,
		"back_region": RrkAssets.P1_GATEWAY_BACK_REGION,
	}

func idle_ticks() -> int:
	return IDLE_TICKS

func idle_props() -> Array:
	return IDLE_PROPS

func first_visit_lines() -> Array:
	return [
		{"actor": RrkGatewayCast.MATTIE, "clip": RrkAssets.P1_GATEWAY_MAT_GOAL_SOUND},
		{"actor": RrkGatewayCast.CROW, "clip": RrkAssets.P1_GATEWAY_CROW_FIRST_A_SOUND},
		{"actor": RrkGatewayCast.CROW, "clip": RrkAssets.P1_GATEWAY_CROW_FIRST_B_SOUND},
	]

func return_line() -> String:
	if rules.key_count == RrkKeyGateRules.TIER_TWO_KEYS:
		return RrkAssets.P1_GATEWAY_CROW_FOUR_KEYS_SOUND
	return RrkAssets.P1_GATEWAY_CROW_FIRST_B_SOUND

func crow_click_line() -> String:
	if rules.key_count == RrkKeyGateRules.TIER_TWO_KEYS:
		return RrkAssets.P1_GATEWAY_CROW_HELP_FOUR_SOUND
	return RrkAssets.P1_GATEWAY_CROW_HELP_THREE_SOUND

func mattie_line() -> String:
	var lines = RrkAssets.P1_GATEWAY_MAT_AFTER_SOUNDS if gate_line_done else RrkAssets.P1_GATEWAY_MAT_BEFORE_SOUNDS
	return lines[screen.rng.randi_range(0, lines.size() - 1)]

func forward_region() -> Rect2i:
	return RrkAssets.P1_GATEWAY_FORWARD_REGION

func idle_other(_value: int) -> void:
	if not gate_line_done and screen.rng.randi_range(0, RrkAssets.P1_GATEWAY_MAT_BEFORE_SOUNDS.size()) == RrkAssets.P1_GATEWAY_MAT_BEFORE_SOUNDS.size():
		screen.cast.wag_tail()
	else:
		screen.cast.say_mattie(mattie_line())

func click(spot_name: String) -> void:
	if not spot_name.begins_with(KEY_PREFIX) or not keys_enabled or is_solved:
		return
	var index = int(spot_name.trim_prefix(KEY_PREFIX))
	var result = rules.judge(index)
	_set_keys_enabled(false)
	if result == RrkKeyGateRules.Result.SOLVED:
		_solve()
	else:
		_refuse(index, result)

func release() -> void:
	gate = null
	lock = null
	keys.clear()
	super()

func _set_keys_enabled(enabled: bool) -> void:
	keys_enabled = enabled
	for ii in rules.key_count:
		screen.hotspots.set_enabled(key_spot(ii), enabled)

func _refuse(index: int, result: RrkKeyGateRules.Result) -> void:
	var line = RrkAssets.P1_GATEWAY_CROW_BOTH_WRONG_SOUND
	if result == RrkKeyGateRules.Result.COLOR_ONLY:
		line = RrkAssets.P1_GATEWAY_CROW_SHAPE_WRONG_SOUND
	elif result == RrkKeyGateRules.Result.SHAPE_ONLY:
		line = RrkAssets.P1_GATEWAY_CROW_COLOR_WRONG_SOUND
	keys[index].set_placed_position(RrkAssets.P1_GATEWAY_KEY_POSITIONS[index] - Vector2i(0, RrkAssets.P1_GATEWAY_KEY_LIFT))
	screen.cast.look_crow()
	screen.cast.say_crow(line)
	screen.cast.then(_return_keys.bind(index))

func _return_keys(index: int) -> void:
	keys[index].set_placed_position(RrkAssets.P1_GATEWAY_KEY_POSITIONS[index])
	_set_keys_enabled(true)

func _solve() -> void:
	is_solved = true
	for key in keys:
		key.visible = false
	screen.cast.cheer_crow(RrkAssets.P1_GATEWAY_CROW_RIGHT_SOUND)
	screen.cast.animate(lock, RrkAssets.P1_GATEWAY_LOCK_SEQUENCES[rules.target_shape()])
	screen.cast.then(_hide_lock)
	screen.cast.animate(gate, RrkAssets.P1_GATEWAY_GATE_SEQUENCE)
	screen.cast.then(_open_way)

func _hide_lock() -> void:
	lock.visible = false

func _open_way() -> void:
	screen.cast.fly_crow()
	solved.emit()
	screen.cast.say_mattie(RrkAssets.P1_GATEWAY_MAT_GO_ON_SOUND)
	screen.cast.then(func(): gate_line_done = true)
