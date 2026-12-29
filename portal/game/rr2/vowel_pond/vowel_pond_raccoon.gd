class_name Rr2VowelPondRaccoon
extends RefCounted

const ENTER_TRACK = 0
const PUT_AWAY_TRACK = 1
const REST_TRACK = 2
const PAIR_ENTER_TRACK = 9
const RETURN_TRACK = 10
const AWAY_TRACK_OFFSET = 9

var screen: Rr2VowelPondScreen = null
var actor: TlcActor = null
var word_label: TlcTextLabel = null
var sign_up = false
var sequence: TlcSequence = null
var script_running = false

static func create(owner_screen: Rr2VowelPondScreen) -> Rr2VowelPondRaccoon:
	var raccoon = Rr2VowelPondRaccoon.new()
	raccoon.screen = owner_screen
	raccoon.actor = owner_screen.create_placed_actor(Rr2Assets.VOWEL_POND_RACCOON, Rr2Assets.VOWEL_POND_RACCOON_LAYER, Rr2Assets.VOWEL_POND_RACCOON_POSITION)
	raccoon.actor.screen_callback.connect(raccoon._on_callback)
	raccoon.word_label = owner_screen.create_text_label(Rr2Assets.VOWEL_POND_FONT, "", Rr2Assets.VOWEL_POND_INK, Vector2i.ZERO)
	raccoon.word_label.visible = false
	return raccoon

func run(steps: Array, lines: Variant) -> bool:
	_cancel()
	sequence = TlcSequence.create(screen.flow.clock, screen.stage.sound_channel)
	var running = sequence
	script_running = true
	if not await running.until(func(): return actor.state != TlcActor.ActorState.PLAYING):
		return false
	for step in steps:
		if step is int:
			screen.play_speech(lines[step])
		elif step is Array:
			for track in step:
				talk(track)
				if not await running.until_held(actor):
					return false
		elif step == Rr2VowelPondScripts.ENTER:
			enter()
			if not await running.until_held(actor):
				return false
		elif step == Rr2VowelPondScripts.FISH:
			screen.swimmers.ensure_fish()
		else:
			screen.play_speech(lines[step])
	script_running = false
	return true

func is_running() -> bool:
	return script_running

func enter() -> void:
	var pair_level = screen.rules.level == Rr2VowelPondRules.PAIR_LEVEL
	if not actor.is_active():
		sign_up = not pair_level
		actor.play(PAIR_ENTER_TRACK if pair_level else ENTER_TRACK)
	elif not sign_up and not pair_level:
		actor.play(RETURN_TRACK)

func talk(track: int) -> void:
	actor.play(track if sign_up else track + AWAY_TRACK_OFFSET)

func rest() -> void:
	_cancel()
	if actor.is_active():
		talk(REST_TRACK)

func put_away() -> void:
	if actor.is_active() and sign_up:
		actor.play(PUT_AWAY_TRACK)

func stop() -> void:
	_cancel()
	sign_up = false
	actor.hide_actor()
	word_label.visible = false

func release() -> void:
	_cancel()

func tick() -> void:
	word_label.visible = false
	if not sign_up or not actor.is_active() or actor.drawn_cels.is_empty() or screen.rules.target_word() == "":
		return
	var cel = actor.drawn_cels[0]
	if actor.sheet.cel_size(cel.cel).x <= Rr2Assets.VOWEL_POND_SIGN_WORD_MIN_WIDTH:
		return
	var word = screen.rules.target_word()
	word_label.set_text(word)
	word_label.place(cel.position + Rr2Assets.VOWEL_POND_SIGN_WORD_OFFSET - Vector2i(word_label.measure(word) / 2, 0))
	word_label.visible = true

func _cancel() -> void:
	script_running = false
	if sequence != null:
		sequence.cancel()

func _on_callback(code: int, event: TlcAnimationEvent) -> void:
	if code == Rr2Assets.VOWEL_POND_SIGN_CALLBACK:
		sign_up = event.offset_x == Rr2Assets.VOWEL_POND_SIGN_UP_VALUE
