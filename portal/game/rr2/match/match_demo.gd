class_name Rr2MatchDemo
extends RefCounted

var screen: Rr2MatchScreen = null
var performer: TlcActor = null
var talker: TlcActor = null
var step_index = -1
var _rabbit: TlcActor = null
var _word_card = 0

static func create(owner_screen: Rr2MatchScreen) -> Rr2MatchDemo:
	var demo = Rr2MatchDemo.new()
	demo.screen = owner_screen
	demo.performer = owner_screen.create_placed_actor(Rr2Assets.MATCH_RABBIT_DEMO, Rr2Assets.MATCH_RABBIT_LAYER, Rr2Assets.MATCH_RABBIT_POSITION)
	demo.talker = owner_screen.create_placed_actor(Rr2Assets.MATCH_RABBIT_TALK, Rr2Assets.MATCH_RABBIT_LAYER, Rr2Assets.MATCH_RABBIT_POSITION)
	demo._advance()
	return demo

func tick() -> bool:
	var step: Dictionary = Rr2Assets.MATCH_DEMO_STEPS[step_index]
	var silent = not screen.sound_channel().is_playing()
	var held = _rabbit.state == TlcActor.ActorState.HELD
	var done = false
	match step.wait:
		Rr2Assets.MatchDemoWait.TRACK:
			done = held and silent
		Rr2Assets.MatchDemoWait.SOUND:
			done = silent
		Rr2Assets.MatchDemoWait.SPEECH:
			done = silent
			if not done and held:
				_rabbit.play(step.track)
		Rr2Assets.MatchDemoWait.WORD:
			screen.moles.tick()
			done = screen.moles.showing_counts[_word_card] > 0 and not screen.sound_channel().is_playing()
	screen.moles.sync_labels()
	if not done:
		return false
	if step_index == Rr2Assets.MATCH_DEMO_STEPS.size() - 1:
		return true
	_advance()
	return false

func finish() -> void:
	screen.release_actor(performer)
	screen.release_actor(talker)

func _advance() -> void:
	step_index += 1
	var step: Dictionary = Rr2Assets.MATCH_DEMO_STEPS[step_index]
	performer.hide_actor()
	talker.hide_actor()
	_rabbit = talker if step.sheet == Rr2Assets.MATCH_RABBIT_TALK else performer
	_rabbit.play(step.track)
	var line: int = step.lines[screen.rules.level]
	if line < 0:
		_pick(0 if line == Rr2Assets.MATCH_SCRIPT_WORD else 1)
	else:
		screen.play_speech(Rr2Assets.match_speech(line))

func _pick(card_index: int) -> void:
	_word_card = card_index
	if not screen.rules.pick(card_index):
		return
	screen.play_effect(Rr2Assets.MATCH_PICK_EFFECTS[screen.rules.level])
	screen.moles.rise(card_index)
