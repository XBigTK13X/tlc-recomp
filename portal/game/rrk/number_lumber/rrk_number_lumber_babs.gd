class_name RrkNumberLumberBabs
extends RefCounted

const Check = RrkNumberLumberRules.Check

const TURN_POSES = {6: "Trans1Start", 8: "Trans1Turn2", 23: "Trans3Start"}
const TURTLE_RIDES = {2: ["Row1Back1", "Back1"], 3: ["Row3Back", "Back3"], 4: ["Row4Back", "Back4"]}
const RIDE_CARRIER_OFFSET = 8

var screen: RrkNumberLumberScreen = null
var jumper: RrkAnimationPlayer = null
var runner: RrkAnimationPlayer = null
var carrier: RrkAnimationPlayer = null
var arrival: RrkAnimationPlayer = null
var position = 0
var jumps_left = 0
var counted = 0
var handle = TlcSoundPool.NO_HANDLE
var _chain: Array = []
var _chain_origin = Vector2i.ZERO
var _chain_done: Callable = Callable()
var _carry_step = 0
var _carried: RrkAnimationPlayer = null
var _grass: RrkAnimationPlayer = null
var _grass_done: Callable = Callable()

func _init(owner_screen: RrkNumberLumberScreen) -> void:
	screen = owner_screen

func build() -> void:
	jumper = _load(RrkAssets.NUMBER_LUMBER_BEAVER_JUMP, RrkAssets.NUMBER_LUMBER_JUMP_LAYER)
	runner = _load(RrkAssets.NUMBER_LUMBER_BEAVER_LOG, RrkAssets.NUMBER_LUMBER_JUMP_LAYER)
	carrier = _load(RrkAssets.NUMBER_LUMBER_TURTLE, RrkAssets.NUMBER_LUMBER_RIDE_LAYER)
	arrival = _load(RrkAssets.NUMBER_LUMBER_TURTLE, RrkAssets.NUMBER_LUMBER_RIDE_LAYER)
	jumper.sequence_finished.connect(_on_jumper_finished)
	runner.sequence_finished.connect(_on_run_finished)
	carrier.sequence_finished.connect(_on_carrier_finished)
	arrival.sequence_finished.connect(_on_arrival_finished)
	for player in [runner, carrier]:
		player.placement_entered.connect(_on_carried_placement)

func reset() -> void:
	position = 0
	jumps_left = 0
	_chain.clear()
	_chain_done = Callable()
	_drop_grass_wait()
	handle = TlcSoundPool.NO_HANDLE
	for player in [runner, carrier, arrival]:
		player.stop()
		player.position = Vector2.ZERO
		player.visible = false
	show_resting_pose()
	jumper.visible = false

func _drop_grass_wait() -> void:
	_grass_done = Callable()
	if _grass != null and _grass.sequence_finished.is_connected(_on_grass_finished):
		_grass.sequence_finished.disconnect(_on_grass_finished)
	_grass = null

func start_turn(count: int) -> void:
	jumps_left = count
	counted = 0
	_jump()

func show_resting_pose() -> void:
	var next_cell = position + 1
	var sequence_name = ""
	var origin = Vector2i(RrkNumberLumberRules.cell_point(next_cell).x, 0)
	if position <= 5:
		sequence_name = "Start1"
	elif position <= 7:
		sequence_name = "Start2"
		origin = Vector2i(76 * position + 140, 0)
	elif position <= 13:
		sequence_name = "Start2"
		origin += Vector2i(2, -6)
	elif position >= 15 and position <= 22:
		sequence_name = "Start3"
		origin += Vector2i(2, -7)
	elif position >= 26:
		sequence_name = "Start4"
		origin += Vector2i(39, -2)
	jumper.visible = true
	if sequence_name != "":
		jumper.set_placed_position(origin)
		jumper.play_sequence(sequence_name)

static func jump_plan(from_position: int) -> Dictionary:
	var near = Vector2i(RrkNumberLumberRules.cell_point(from_position + 1).x - 2, 0)
	var first_row = Vector2i(76 * from_position + 147, 0)
	if from_position <= 5:
		return {"jump": "Jump1", "land": "End1", "origin": first_row}
	if from_position == 6:
		return {"jump": "JumpTrans1", "land": "Trans1Stop", "origin": first_row}
	if from_position == 7:
		return {"jump": "JumpTrans1b", "land": "Trans1bStop", "origin": Vector2i.ZERO}
	if from_position <= 13:
		return {"jump": "Jump2", "land": "End2", "origin": near}
	if from_position == 14:
		return {"jump": "JumpTrans2", "land": "Trans2Stop", "origin": near}
	if from_position == 15:
		return {"jump": "Jump2bTrans", "land": "Trans2bStop", "origin": Vector2i.ZERO}
	if from_position <= 22:
		return {"jump": "Jump3", "land": "End3", "origin": near}
	if from_position == 23:
		return {"jump": "Trans3Jump", "land": "Trans3Stop", "origin": near}
	if from_position == 24:
		return {"jump": "Trans3bJump", "land": "", "origin": Vector2i.ZERO}
	return {"jump": "Jump4", "land": "End4", "origin": near}

static func run_origin(from_position: int) -> Vector2i:
	if from_position <= 5:
		return Vector2i(76 * from_position + RrkAssets.NUMBER_LUMBER_RUN_ORIGINS_ROW_1[from_position - 1], 0)
	match from_position:
		8:
			return Vector2i(514, 0)
		9:
			return Vector2i(444, 0)
		10:
			return Vector2i(RrkNumberLumberRules.cell_point(11).x, 0)
		11:
			return Vector2i(RrkNumberLumberRules.cell_point(12).x - 6, 0)
		12:
			return Vector2i(284, 0)
	return Vector2i(RrkNumberLumberRules.cell_point(from_position + 1).x + 2, 0)

static func ride_offset(from_position: int) -> int:
	if RrkAssets.NUMBER_LUMBER_RIDE_OFFSETS.has(from_position):
		return RrkAssets.NUMBER_LUMBER_RIDE_OFFSETS[from_position]
	if from_position <= 22:
		return RrkAssets.NUMBER_LUMBER_RIDE_OFFSET_ROW_3
	return RrkAssets.NUMBER_LUMBER_RIDE_OFFSET_ROW_4

func on_sound_finished(finished_handle: int) -> void:
	if handle != TlcSoundPool.NO_HANDLE and finished_handle == handle:
		_after_count()

func on_tick() -> void:
	if handle != TlcSoundPool.NO_HANDLE and not screen.pool.is_active(handle):
		_after_count()

func _load(sheet_key: String, layer: int) -> RrkAnimationPlayer:
	var player = screen.load_sheet(sheet_key, layer)
	player.stop()
	player.visible = false
	return player

func _play_chain(sequence_names: Array, origin: Vector2i, done: Callable) -> void:
	_chain = sequence_names.duplicate()
	_chain_origin = origin
	_chain_done = done
	jumper.visible = true
	_next_in_chain()

func _next_in_chain() -> void:
	while not _chain.is_empty():
		var sequence_name: String = _chain.pop_front()
		jumper.set_placed_position(_chain_origin)
		if jumper.play_sequence(sequence_name):
			return
	var done = _chain_done
	_chain_done = Callable()
	if done.is_valid():
		done.call()

func _on_jumper_finished(_sequence_name: String) -> void:
	if _chain_done.is_valid():
		_next_in_chain()

func _jump() -> void:
	var plan = jump_plan(position)
	position += 1
	jumps_left -= 1
	var sequence_names: Array = [plan.jump]
	var last = jumps_left == 0 or RrkNumberLumberRules.is_finished(position, screen.board.level)
	if last and plan.land != "":
		sequence_names.append(plan.land)
	_play_chain(sequence_names, plan.origin, _count)

func _count() -> void:
	counted += 1
	handle = screen.play_clip(RrkAssets.NUMBER_LUMBER_COUNT_SOUNDS[counted - 1])
	if not screen.pool.is_active(handle):
		_after_count()

func _after_count() -> void:
	handle = TlcSoundPool.NO_HANDLE
	_check()

func _check() -> void:
	match screen.rules.check(screen.board, position, jumps_left):
		Check.FINISH:
			screen.cross()
		Check.JUMP:
			_jump()
		Check.REST:
			_settle()
		Check.LOG:
			_run_log()
		Check.TURTLE:
			_ride_turtle()
		Check.GRASS:
			_launch()

func _settle() -> void:
	if not TURN_POSES.has(position):
		screen.rest()
		return
	var origin = Vector2i(76 * position + 147, 0)
	if position == 8:
		origin = Vector2i(505, 0)
	elif position == 23:
		origin = Vector2i(509, 0)
	_play_chain([TURN_POSES[position]], origin, screen.rest)

func _run_log() -> void:
	var row = RrkNumberLumberRules.row_of(position + 1)
	jumper.visible = false
	_begin_carry(runner, Check.LOG)
	runner.set_placed_position(run_origin(position))
	runner.play_sequence("RunRow%d" % row)

func _ride_turtle() -> void:
	var cell = position + 1
	screen.river.turtles[cell].visible = false
	jumper.visible = false
	_begin_carry(carrier, Check.TURTLE)
	carrier.set_placed_position(Vector2i(RrkNumberLumberRules.cell_point(cell).x + RIDE_CARRIER_OFFSET, 0))
	carrier.play_sequence(TURTLE_RIDES[RrkNumberLumberRules.row_of(cell)][0])

func _begin_carry(player: RrkAnimationPlayer, kind: Check) -> void:
	_carried = player
	_carry_step = screen.rules.carry_offset(kind, position)
	player.position = Vector2.ZERO
	player.visible = true

func _on_carried_placement(_sequence_name: String, index: int) -> void:
	if index % 2 == 1:
		_carried.position += Vector2(_carry_step, -1)

func _end_carry(player: RrkAnimationPlayer) -> void:
	player.visible = false
	player.position = Vector2.ZERO

func _on_run_finished(_sequence_name: String) -> void:
	_end_carry(runner)
	position = RrkNumberLumberRules.log_target(position)
	show_resting_pose()
	_check()

func _on_carrier_finished(_sequence_name: String) -> void:
	_end_carry(carrier)
	var target_cell = RrkNumberLumberRules.turtle_target(position) + 1
	arrival.visible = true
	arrival.set_placed_position(Vector2i(RrkNumberLumberRules.cell_point(target_cell).x + ride_offset(position), 0))
	arrival.play_sequence(TURTLE_RIDES[RrkNumberLumberRules.row_of(position + 1)][1])

func _on_arrival_finished(_sequence_name: String) -> void:
	arrival.visible = false
	screen.river.turtles[position + 1].visible = true
	position = RrkNumberLumberRules.turtle_target(position)
	show_resting_pose()
	_check()

func _launch() -> void:
	var target = screen.rules.grass_target(screen.board, position)
	if target < 0:
		screen.rest()
		return
	jumper.visible = false
	_play_grass("Launch", _land.bind(target))

func _land(target: int) -> void:
	_play_grass("End", Callable())
	position = target
	_play_grass("Land", _landed)

func _landed() -> void:
	_play_grass("End", Callable())
	show_resting_pose()
	screen.rest()

func _play_grass(action: String, done: Callable) -> void:
	var cell = position + 1
	_grass = screen.river.grasses[cell]
	_grass_done = done
	if done.is_valid():
		_grass.sequence_finished.connect(_on_grass_finished, CONNECT_ONE_SHOT)
	_grass.set_placed_position(Vector2i(RrkNumberLumberRules.cell_point(cell).x, 0))
	_grass.play_sequence("Row%d%s" % [RrkNumberLumberRules.row_of(cell), action])

func _on_grass_finished(_sequence_name: String) -> void:
	var done = _grass_done
	_grass_done = Callable()
	if done.is_valid():
		done.call()
