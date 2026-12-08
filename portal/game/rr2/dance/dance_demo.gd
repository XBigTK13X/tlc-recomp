class_name Rr2DanceDemo
extends RefCounted

enum Step { OPENING, FIRST_NAME, CLOSING, PICKING, MOVING, SETTLING }

var screen: Rr2DanceScreen = null
var performers: Array[TlcActor] = []
var step = Step.OPENING
var sheet_index = 0
var rank = 0

static func create(owner_screen: Rr2DanceScreen) -> Rr2DanceDemo:
	var demo = Rr2DanceDemo.new()
	demo.screen = owner_screen
	for sheet_key in Rr2Assets.DANCE_DEMO_RABBIT:
		var performer = owner_screen.create_placed_actor(sheet_key, Rr2Assets.DANCE_DEMO_RABBIT_LAYER, Rr2Assets.DANCE_RABBIT_POSITION)
		performer.screen_callback.connect(demo._on_callback)
		demo.performers.append(performer)
	demo._perform(0)
	return demo

func tick() -> bool:
	if screen.sound_channel().is_playing():
		return false
	match step:
		Step.OPENING:
			if _is_performer_held():
				if sheet_index < performers.size() - 2:
					_perform(sheet_index + 1)
				else:
					step = Step.FIRST_NAME
					_name_dancer()
		Step.FIRST_NAME:
			if _is_dancer_held():
				step = Step.CLOSING
				_perform(performers.size() - 1)
		Step.CLOSING:
			if _is_performer_held():
				_lift()
		Step.PICKING:
			if _is_dancer_held():
				_lift()
		Step.MOVING:
			if _is_dancer_held():
				_move()
		Step.SETTLING:
			if _is_dancer_held():
				if rank == Rr2DanceRules.DANCER_COUNT - 1:
					return true
				rank += 1
				step = Step.PICKING
				_name_dancer()
	return false

func finish() -> void:
	for performer in performers:
		screen.release_actor(performer)
	performers.clear()

func _perform(index: int) -> void:
	performers[sheet_index].hide_actor()
	sheet_index = index
	performers[sheet_index].play(Rr2Assets.SheetTrack.FIRST)

func _name_dancer() -> void:
	var rules = screen.rules
	var index = rules.dancer_with_rank(rank)
	rules.select(index)
	screen.refresh_dancers()
	screen.play_speech(Rr2Assets.dance_name_sound(rules.level, rules.dancers[index].sound_key_index))

func _lift() -> void:
	step = Step.MOVING
	screen.rules.lift()
	screen.refresh_dancers()

func _move() -> void:
	var rules = screen.rules
	var column = rules.dancers[rules.dancer_with_rank(rank)].column
	if column != rank:
		rules.step(signi(rank - column))
		screen.refresh_dancers()
		return
	step = Step.SETTLING
	rules.place()
	screen.refresh_dancers()
	if rank == 0:
		screen.play_speech(Rr2Assets.DANCE_DEMO_STEP_SPEECH)

func _is_performer_held() -> bool:
	return performers[sheet_index].state == TlcActor.ActorState.HELD

func _is_dancer_held() -> bool:
	return screen.troupe.actors[screen.rules.dancer_with_rank(rank)].state == TlcActor.ActorState.HELD

func _on_callback(code: int, event: TlcAnimationEvent) -> void:
	if code == Rr2Assets.DANCE_DEMO_LINE_CALLBACK:
		screen.play_speech(Rr2Assets.DANCE_DEMO_SPEECH[screen.rules.level][event.offset_x])
