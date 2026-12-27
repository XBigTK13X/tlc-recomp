class_name RrkTurtleGate
extends RrkGatewayPath

const TURTLE_PREFIX = "turtle_"
const PICTURE_SPOT = "picture"
const BUTTERFLY_SPOT = "butterflies"
const CORRECT_SPOT = "correct_turtle"
const BUOY_SPOT = "buoy"
const FROG_SPOT = "frog"
const FISH_SPOT = "bubble_fish"
const SNAKE_SPOT = "bubble_snake"
const IDLE_TICKS = 150
const IDLE_DRAW_COUNT = 10
const SCRATCH_SLOT = 2
const AMBIENT_SEQUENCE = "DefSeq"
const STILL_SEQUENCE = "StandStill"
const TURTLE_SEQUENCES = ["Turtle1", "Turtle2", "Turtle3"]
const WIGGLES = [
	{"sheet": RrkAssets.P5_GATEWAY_WIGGLE, "sequence": "StandStill"},
	{"sheet": RrkAssets.P5_GATEWAY_WIGGLE, "sequence": "Middle"},
	{"sheet": RrkAssets.P5_GATEWAY_WIGGLE_RIGHT, "sequence": "StandStill"},
]
const CORRECT_SHEETS = [RrkAssets.P5_GATEWAY_CORRECT_LEFT, RrkAssets.P5_GATEWAY_CORRECT_MIDDLE, RrkAssets.P5_GATEWAY_CORRECT_RIGHT]

var rules: RrkTurtleGateRules = null
var picture: RrkAnimationPlayer = null
var letters: Array = []
var turtles: Array = []
var wiggles: Array = []
var corrects: Array = []
var butterflies: Array = []
var scratch: RrkAnimationPlayer = null
var ants: RrkAnimationPlayer = null
var snake: RrkAnimationPlayer = null
var fish: RrkAnimationPlayer = null
var frog: RrkAnimationPlayer = null
var buoy: RrkAnimationPlayer = null
var turtle_ride: RrkAnimationPlayer = null
var bubble_fish: RrkAnimationPlayer = null
var bubble_snake: RrkAnimationPlayer = null
var is_solved = false
var has_arrived = false
var next_butterfly = 0
var wiggle_slot = -1

static func turtle_spot(slot: int) -> String:
	return TURTLE_PREFIX + str(slot)

static func depth(layer_name: String) -> int:
	return RrkAssets.P5_GATEWAY_DEPTH_BASE - RrkAssets.P5_GATEWAY_LAYERS[layer_name]

static func letter_sound(letter: int) -> String:
	return RrkAssets.key(_library(), RrkAssets.P5_GATEWAY_LETTER_SOUND_FIRST + letter)

static func word_sound(picture_index: int) -> String:
	return RrkAssets.key(_library(), RrkAssets.P5_GATEWAY_WORD_SOUND_FIRST + picture_index)

static func _library() -> String:
	return RrkAssets.path_library(RrkAssets.PathNumber.FIVE, 1)

func build(gateway: RrkGatewayScreen) -> void:
	super(gateway)
	rules = RrkTurtleGateRules.create(screen.words().table(RrkAssets.TABLE_TURTLE_GATE), screen.rng)
	_build_round()
	_build_scenery()
	_add_spots()

func cast_config() -> Dictionary:
	return {
		"mattie_sheet": RrkAssets.P5_GATEWAY_MAT,
		"mattie_position": RrkAssets.P5_GATEWAY_MAT_POSITION,
		"mattie_layer": depth("mattie"),
		"mattie_sequences": RrkAssets.P5_GATEWAY_MAT_SEQUENCES,
		"crow_sheet": RrkAssets.P5_GATEWAY_CROW,
		"crow_position": RrkAssets.P5_GATEWAY_CROW_POSITION,
		"crow_layer": depth("crow"),
		"crow_sequences": RrkAssets.P5_GATEWAY_CROW_SEQUENCES,
		"lenny_sheet": RrkAssets.P5_GATEWAY_LENNY,
		"lenny_position": RrkAssets.P5_GATEWAY_LENNY_POSITION,
		"lenny_layer": depth("lenny"),
		"lenny_sequences": RrkAssets.P5_GATEWAY_LENNY_SEQUENCES,
		"props": [],
		"back_region": RrkAssets.P5_GATEWAY_BACK_REGION,
	}

func visited_index() -> int:
	return RrkAssets.P5_GATEWAY_VISITED_INDEX

func idle_ticks() -> int:
	return IDLE_TICKS

func idle_draws() -> int:
	return IDLE_DRAW_COUNT

func play_entry(first_visit: bool) -> void:
	var cast = screen.cast
	if first_visit:
		cast.say_mattie(RrkAssets.P5_GATEWAY_MAT_GOAL_SOUND)
	else:
		screen.set_locked(false)
	var lines = RrkAssets.P5_GATEWAY_CROW_FIRST_SOUNDS if first_visit else RrkAssets.P5_GATEWAY_CROW_AGAIN_SOUNDS
	for ii in lines.size():
		if ii > 0:
			cast.animate(cast.crow, "Delay")
		_crow_says(lines[ii])
	_crow_says(word_sound(rules.picture))
	if first_visit:
		cast.then(screen.set_locked.bind(false))

func mattie_line() -> String:
	var lines = RrkAssets.P5_GATEWAY_MAT_SOLVED_SOUNDS if is_solved else RrkAssets.P5_GATEWAY_MAT_HINT_SOUNDS
	return lines[screen.rng.randi_range(0, lines.size() - 1)]

func can_talk(actor: String) -> bool:
	if actor == RrkGatewayCast.CROW and is_solved:
		return false
	return not screen.locked and not screen.cast.is_busy()

func interrupt() -> void:
	screen.cast.stop_all()
	_restore_wiggle()

func on_tick() -> void:
	if screen.leaving:
		_restore_wiggle()

func idle_other(value: int) -> void:
	match value:
		0:
			_play_once(ants)
		1:
			_play_butterflies()
		2:
			if can_talk(RrkGatewayCast.MATTIE):
				screen.cast.say_mattie(mattie_line())
		3:
			_play_scratch()
		4:
			_prompt()
		5:
			_play_from_bubble(fish, bubble_fish)
		6:
			_play_once(frog)
		7:
			_play_from_bubble(snake, bubble_snake)
		9:
			screen.cast.wag_tail()

func click(spot_name: String) -> void:
	if screen.locked:
		return
	if spot_name.begins_with(TURTLE_PREFIX):
		_choose(int(spot_name.trim_prefix(TURTLE_PREFIX)))
		return
	match spot_name:
		PICTURE_SPOT:
			if can_talk(RrkGatewayCast.CROW):
				_crow_says(word_sound(rules.picture))
		CORRECT_SPOT:
			_cross()
		BUOY_SPOT:
			_play_once(ants)
		BUTTERFLY_SPOT:
			_play_butterflies()
		FISH_SPOT:
			_play_from_bubble(fish, bubble_fish)
		SNAKE_SPOT:
			_play_from_bubble(snake, bubble_snake)
		FROG_SPOT:
			_play_once(frog)

func click_crow() -> void:
	_crow_says(RrkAssets.P5_GATEWAY_CROW_PROMPT_SOUND)
	_crow_says(word_sound(rules.picture))

func release() -> void:
	screen.session().mark_visited(visited_index())
	picture = null
	scratch = null
	ants = null
	snake = null
	fish = null
	frog = null
	buoy = null
	turtle_ride = null
	bubble_fish = null
	bubble_snake = null
	for list in [letters, turtles, wiggles, corrects, butterflies]:
		list.clear()
	super()

func _build_round() -> void:
	picture = _sheet(RrkAssets.P5_GATEWAY_PICTURE, "picture")
	_show_placement(picture, STILL_SEQUENCE, rules.picture)
	for slot in RrkTurtleGateRules.SLOT_COUNT:
		var letter = _sheet(RrkAssets.P5_GATEWAY_LETTERS, "letter")
		_show_placement(letter, TURTLE_SEQUENCES[slot], rules.letter_cel(slot))
		letters.append(letter)
		var turtle = _sheet(RrkAssets.P5_GATEWAY_TURTLE, "turtle")
		_show_placement(turtle, TURTLE_SEQUENCES[slot], 0)
		turtles.append(turtle)
		var wiggle = _sheet(WIGGLES[slot].sheet, "wiggle")
		_show_placement(wiggle, WIGGLES[slot].sequence, 0)
		wiggle.visible = false
		wiggles.append(wiggle)
		var correct = _sheet(CORRECT_SHEETS[slot], "correct")
		_show_placement(correct, AMBIENT_SEQUENCE, 0)
		correct.visible = false
		corrects.append(correct)

func _build_scenery() -> void:
	ants = _hidden(RrkAssets.P5_GATEWAY_ANTS, "ants")
	ants.sequence_finished.connect(func(_name): ants.visible = false)
	for sheet_key in [RrkAssets.P5_GATEWAY_BUTTERFLIES_A, RrkAssets.P5_GATEWAY_BUTTERFLIES_B]:
		var group = _hidden(sheet_key, "butterflies")
		group.sequence_finished.connect(_on_butterflies_finished.bind(butterflies.size()))
		butterflies.append(group)
	scratch = _hidden(RrkAssets.P5_GATEWAY_SCRATCH, "scratch")
	scratch.sequence_finished.connect(func(_name): _stop_scratch())
	turtle_ride = _hidden(RrkAssets.P5_GATEWAY_TURTLE_RIDE, "ride")
	frog = _sheet(RrkAssets.P5_GATEWAY_FROG, "frog")
	_show_placement(frog, AMBIENT_SEQUENCE, 0)
	buoy = _looping(RrkAssets.P5_GATEWAY_BUOY, "buoy")
	bubble_fish = _looping(RrkAssets.P5_GATEWAY_BUBBLE_FISH, "bubble")
	bubble_snake = _looping(RrkAssets.P5_GATEWAY_BUBBLE_SNAKE, "bubble")
	fish = _hidden(RrkAssets.P5_GATEWAY_FISH, "fish")
	fish.sequence_finished.connect(_on_surfaced.bind(fish, bubble_fish))
	snake = _hidden(RrkAssets.P5_GATEWAY_SNAKE, "snake")
	snake.sequence_finished.connect(_on_surfaced.bind(snake, bubble_snake))

func _add_spots() -> void:
	for pair in [[FISH_SPOT, bubble_fish], [SNAKE_SPOT, bubble_snake], [BUOY_SPOT, buoy], [FROG_SPOT, frog]]:
		_add_sprite_spot(pair[0], [pair[1]])
	for slot in RrkTurtleGateRules.SLOT_COUNT:
		_add_sprite_spot(turtle_spot(slot), [turtles[slot], letters[slot]])
	screen.hotspots.add_predicate(PICTURE_SPOT, RrkAssets.P5_GATEWAY_PICTURE_REGION, _is_clear_of_crow)
	screen.hotspots.add_rect(BUTTERFLY_SPOT, RrkAssets.P5_GATEWAY_BUTTERFLY_REGION)
	screen.hotspots.add_predicate(CORRECT_SPOT, Rect2i(Vector2i.ZERO, RrkAssets.NATIVE_SIZE), _is_over_correct)
	screen.spot_cursors[CORRECT_SPOT] = RrkAssets.CURSOR_ARROW_NORTH

func _add_sprite_spot(spot_name: String, players: Array) -> void:
	var bounds = _bounds(players[0])
	for player in players:
		bounds = bounds.merge(_bounds(player))
	var test = func(point): return not screen.cast.mattie.current_cel_pixel(Vector2(point)) and players.any(func(player): return player.visible and _bounds(player).has_point(point))
	screen.hotspots.add_predicate(spot_name, bounds, test)

func _bounds(player: RrkAnimationPlayer) -> Rect2i:
	return Rect2i(player.cel_origin, player.cel_regions[player.current_cel].size)

func _is_clear_of_crow(point: Variant) -> bool:
	var crow = screen.cast.crow
	return not crow.visible or not _bounds(crow).has_point(point)

func _is_over_correct(point: Variant) -> bool:
	if not has_arrived or screen.cast.mattie.current_cel_pixel(Vector2(point)):
		return false
	var correct: RrkAnimationPlayer = corrects[rules.correct_slot]
	return correct.visible and correct.current_cel_pixel(Vector2(point))

func _sheet(sheet_key: String, layer_name: String) -> RrkAnimationPlayer:
	return screen.load_sheet(sheet_key, depth(layer_name))

func _hidden(sheet_key: String, layer_name: String) -> RrkAnimationPlayer:
	var player = _sheet(sheet_key, layer_name)
	player.visible = false
	return player

func _looping(sheet_key: String, layer_name: String) -> RrkAnimationPlayer:
	var player = _sheet(sheet_key, layer_name)
	player.play_sequence(AMBIENT_SEQUENCE)
	return player

func _show_placement(player: RrkAnimationPlayer, sequence_name: String, index: int) -> void:
	var placement: Dictionary = player.sequences[sequence_name].placements[index]
	player.set_placed_position(Vector2i(int(placement.x), int(placement.y)))
	player.show_cel(int(placement.frame))

func _crow_says(clip: String) -> void:
	var cast = screen.cast
	cast.animate(cast.crow, "StartTalk")
	cast.say_crow(clip)
	cast.animate(cast.crow, "EndTalk")

func _prompt() -> void:
	if can_talk(RrkGatewayCast.CROW):
		click_crow()

func _play_once(player: RrkAnimationPlayer) -> void:
	if player.playing:
		return
	player.visible = true
	player.play_sequence(AMBIENT_SEQUENCE)

func _play_butterflies() -> void:
	if not butterflies.any(func(group): return group.playing):
		_play_once(butterflies[next_butterfly])

func _on_butterflies_finished(_sequence_name: String, index: int) -> void:
	butterflies[index].visible = false
	next_butterfly = 1 - index

func _play_from_bubble(animal: RrkAnimationPlayer, bubble: RrkAnimationPlayer) -> void:
	if animal.playing:
		return
	bubble.visible = false
	_play_once(animal)

func _on_surfaced(_sequence_name: String, animal: RrkAnimationPlayer, bubble: RrkAnimationPlayer) -> void:
	animal.visible = false
	bubble.visible = true

func _play_scratch() -> void:
	if is_solved or scratch.playing:
		return
	_show_slot(SCRATCH_SLOT, false)
	_play_once(scratch)

func _stop_scratch() -> void:
	if not scratch.visible:
		return
	scratch.playing = false
	scratch.visible = false
	_show_slot(SCRATCH_SLOT, not is_solved)

func _show_slot(slot: int, shown: bool) -> void:
	turtles[slot].visible = shown
	letters[slot].visible = shown

func _choose(slot: int) -> void:
	if is_solved:
		return
	var cast = screen.cast
	cast.stop_lenny()
	interrupt()
	_stop_scratch()
	if rules.judge(slot):
		_solve()
		return
	cast.then(_start_wiggle.bind(slot))
	cast.animate(wiggles[slot], WIGGLES[slot].sequence)
	cast.then(_restore_wiggle)
	_answer(slot)
	for clip in RrkAssets.P5_GATEWAY_CROW_WRONG_SOUNDS:
		cast.scold_crow(clip)

func _answer(slot: int) -> void:
	screen.cast.say_mattie(RrkAssets.P5_GATEWAY_MAT_ANSWER_SOUND)
	screen.cast.say_mattie(letter_sound(rules.letters[slot]))

func _start_wiggle(slot: int) -> void:
	wiggle_slot = slot
	_show_slot(slot, false)

func _restore_wiggle() -> void:
	if wiggle_slot < 0:
		return
	wiggles[wiggle_slot].playing = false
	wiggles[wiggle_slot].visible = false
	_show_slot(wiggle_slot, true)
	wiggle_slot = -1

func _solve() -> void:
	is_solved = true
	screen.set_locked(true)
	for slot in RrkTurtleGateRules.SLOT_COUNT:
		_show_slot(slot, false)
	var correct: RrkAnimationPlayer = corrects[rules.correct_slot]
	correct.visible = true
	var cast = screen.cast
	_answer(rules.correct_slot)
	for clip in RrkAssets.P5_GATEWAY_CROW_RIGHT_SOUNDS:
		cast.cheer_crow(clip)
	cast.animate(cast.crow, RrkAssets.P5_GATEWAY_CROW_SEQUENCES.leave)
	cast.then(cast.dismiss_crow)
	cast.animate(correct, AMBIENT_SEQUENCE)
	cast.then(_arrive)
	cast.say_mattie(RrkAssets.P5_GATEWAY_MAT_GO_ON_SOUND)

func _arrive() -> void:
	has_arrived = true
	screen.idle_count = 0
	screen.set_locked(false)

func _cross() -> void:
	if not has_arrived:
		return
	screen.leaving = true
	screen.set_locked(true)
	var cast = screen.cast
	cast.stop_lenny()
	cast.walk_mattie("forward")
	cast.then(_board_turtle)
	cast.animate(turtle_ride, AMBIENT_SEQUENCE)
	cast.then(screen.module.replace_screen.bind(RrkGatewayScreen.ENTRANCE_SCREEN, screen.path))

func _board_turtle() -> void:
	screen.cast.mattie.visible = false
	corrects[rules.correct_slot].visible = false
