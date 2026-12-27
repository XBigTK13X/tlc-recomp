class_name Rr2VowelPondSwimmers
extends RefCounted

enum State { GONE, ENTERING, WAITING }

const SWIM_IN_TRACK = 0
const WAIT_TRACK = 1
const LEAVE_TRACK = 2
const HIDDEN_WORD = -10000
const SLIVER_WIDTH = 34
const LOG_WIDTH = 70
const RIGHT_FISH_EDGE_SHIFT = -100
const RIGHT_FISH_SHIFT = 62
const LEFT_FISH_EDGE_SHIFT = -100
const LEFT_FISH_LOG_SHIFT = 54
const LEFT_FISH_SHIFT = 64

class Swimmer:
	extends RefCounted

	var actor: TlcActor = null
	var label: TlcTextLabel = null
	var word = ""
	var from_left = false

var screen: Rr2VowelPondScreen = null
var pools: Array = []
var turns: Array[int] = [0, 0]
var current: Swimmer = null
var fish: Rr2VowelPondFish = null
var state = State.GONE
var wait_ticks_left = 0

static func create(owner_screen: Rr2VowelPondScreen) -> Rr2VowelPondSwimmers:
	var swimmers = Rr2VowelPondSwimmers.new()
	swimmers.screen = owner_screen
	for side_index in Rr2Assets.VOWEL_POND_FISH.size():
		var pool: Array[Swimmer] = []
		for ii in Rr2Assets.VOWEL_POND_FISH_PER_SIDE:
			var swimmer = Swimmer.new()
			swimmer.from_left = side_index == 1
			swimmer.actor = owner_screen.create_placed_actor(Rr2Assets.VOWEL_POND_FISH[side_index], Rr2Assets.VOWEL_POND_FISH_LAYER, Rr2Assets.VOWEL_POND_FISH_POSITIONS[side_index])
			swimmer.label = owner_screen.create_text_label(Rr2Assets.VOWEL_POND_FONT, "", Rr2Assets.VOWEL_POND_INK, Vector2i(0, Rr2Assets.VOWEL_POND_FISH_WORD_Y))
			swimmer.label.visible = false
			pool.append(swimmer)
		swimmers.pools.append(pool)
	return swimmers

static func word_x(from_left: bool, cel_left: int, cel_width: int) -> int:
	if from_left:
		if cel_left + cel_width < Rr2Assets.VOWEL_POND_FISH_WORD_CLIP:
			return cel_left + cel_width + LEFT_FISH_EDGE_SHIFT
		return cel_left + (LEFT_FISH_LOG_SHIFT if cel_width == LOG_WIDTH else LEFT_FISH_SHIFT)
	if cel_left != 0:
		return cel_left + RIGHT_FISH_SHIFT
	return HIDDEN_WORD if cel_width == SLIVER_WIDTH else cel_width + RIGHT_FISH_EDGE_SHIFT

static func clip_word(word: String, left: int, measure: Callable) -> Dictionary:
	var first = 0
	while first < word.length() and left + measure.call(word.substr(0, first)) < 0:
		first += 1
	var last = word.length()
	while last > first and left + measure.call(word.substr(0, last)) > Rr2Assets.VOWEL_POND_FISH_WORD_CLIP:
		last -= 1
	return {"text": word.substr(first, last - first), "x": left + measure.call(word.substr(0, first))}

func spawn() -> void:
	fish = screen.rules.next_fish()
	if fish == null:
		state = State.GONE
		return
	var side_index = int(fish.from_left)
	current = pools[side_index][turns[side_index] % Rr2Assets.VOWEL_POND_FISH_PER_SIDE]
	turns[side_index] += 1
	current.word = fish.word
	_move_to_layer(current.actor, Rr2Assets.VOWEL_POND_FISH_LAYER)
	current.actor.play(SWIM_IN_TRACK)
	state = State.ENTERING

func ensure_fish() -> void:
	if state == State.GONE:
		spawn()

func is_waiting() -> bool:
	return state == State.WAITING

func let_go() -> void:
	if not is_waiting():
		return
	_move_to_layer(current.actor, Rr2Assets.VOWEL_POND_FISH_LEAVING_LAYER)
	current.actor.play(LEAVE_TRACK)
	screen.play_effect_if_idle(Rr2Assets.VOWEL_POND_SWIM_OFF_SOUNDS[screen.stage.random.randi() % Rr2Assets.VOWEL_POND_SWIM_OFF_SOUNDS.size()])
	spawn()

func take() -> void:
	current.actor.hide_actor()
	state = State.GONE

func clear() -> void:
	for pool in pools:
		for swimmer in pool:
			swimmer.actor.hide_actor()
			swimmer.label.visible = false
	current = null
	fish = null
	state = State.GONE

func tick(timer_runs: bool, timer_restarts: bool) -> void:
	if state == State.ENTERING and current.actor.state == TlcActor.ActorState.HELD:
		state = State.WAITING
		wait_ticks_left = Rr2Assets.VOWEL_POND_FISH_WAIT_TICKS
		current.actor.play(WAIT_TRACK)
	elif state == State.WAITING and (timer_runs or timer_restarts):
		if current.actor.state == TlcActor.ActorState.HELD:
			current.actor.play(WAIT_TRACK)
		wait_ticks_left = Rr2Assets.VOWEL_POND_FISH_WAIT_TICKS if timer_restarts else wait_ticks_left - 1
		if wait_ticks_left <= 0:
			let_go()
	for pool in pools:
		for swimmer in pool:
			_show_word(swimmer)

func _show_word(swimmer: Swimmer) -> void:
	swimmer.label.visible = false
	if not swimmer.actor.is_active() or swimmer.actor.drawn_cels.is_empty():
		return
	var cel = swimmer.actor.drawn_cels[0]
	var left = word_x(swimmer.from_left, cel.position.x, swimmer.actor.sheet.cel_size(cel.cel).x)
	if left == HIDDEN_WORD:
		return
	var clipped = clip_word(swimmer.word, left, swimmer.label.measure)
	if clipped.text == "":
		return
	swimmer.label.set_text(clipped.text)
	swimmer.label.place(Vector2i(clipped.x, Rr2Assets.VOWEL_POND_FISH_WORD_Y))
	swimmer.label.visible = true

func _move_to_layer(actor: TlcActor, layer: int) -> void:
	actor.layer = layer
	screen.stage.change_actor_layer(actor)
