class_name Rr2DanceCelebration
extends RefCounted

enum Step { AFTER_DEMO_PRAISE, CALLING, LAYING, ADDING, TENTH_EGG, NOT_FULL, PARADE, BASKET, FIRST_LEVEL_LINE, SECOND_LEVEL_LINE }

var screen: Rr2DanceScreen = null
var step = Step.AFTER_DEMO_PRAISE
var laid_egg: TlcActor = null
var parade: TlcActor = null

static func create(owner_screen: Rr2DanceScreen) -> Rr2DanceCelebration:
	var celebration = Rr2DanceCelebration.new()
	celebration.screen = owner_screen
	if owner_screen.demo_praise_owed:
		owner_screen.demo_praise_owed = false
		owner_screen.rabbit.talk(Rr2Assets.DANCE_AFTER_DEMO_WIN_SPEECH)
	else:
		celebration._call_hen()
	return celebration

func tick() -> bool:
	var silent = not screen.sound_channel().is_playing()
	match step:
		Step.AFTER_DEMO_PRAISE:
			if silent:
				_call_hen()
		Step.CALLING:
			if silent and _is_held(screen.board.hen):
				_lay_egg()
		Step.LAYING:
			if _is_held(laid_egg):
				_add_egg()
		Step.ADDING:
			return silent and screen.board.are_eggs_settled(screen.rules.item_count)
		Step.TENTH_EGG:
			if silent:
				if screen.rules.gem_count < Rr2DanceRules.GEMS_PER_LEVEL:
					step = Step.NOT_FULL
					screen.rabbit.talk(Rr2Assets.DANCE_BASKET_NOT_FULL_SPEECH)
				else:
					_start_parade()
		Step.NOT_FULL:
			if silent:
				_start_parade()
		Step.PARADE:
			if _is_held(parade):
				_fill_basket()
		Step.BASKET:
			if silent and _is_held(screen.board.basket):
				if screen.rules.gem_count < Rr2DanceRules.GEMS_PER_LEVEL:
					return true
				screen.board.hen.hide_actor()
				screen.rabbit.hide()
				_say_level_line(Step.FIRST_LEVEL_LINE, 0)
		Step.FIRST_LEVEL_LINE:
			if silent:
				_say_level_line(Step.SECOND_LEVEL_LINE, 1)
		Step.SECOND_LEVEL_LINE:
			return silent
	return false

func finish() -> void:
	for actor in [laid_egg, parade]:
		if actor != null:
			screen.release_actor(actor)
	laid_egg = null
	parade = null

func _call_hen() -> void:
	step = Step.CALLING
	screen.rabbit.hold_still()
	screen.board.hen.layer = Rr2Assets.DANCE_HEN_CALLING_LAYER
	screen.board.hen.play(Rr2Assets.DANCE_HEN_CALL_TRACK)
	screen.play_effect(Rr2Assets.DANCE_HEN_EFFECT)

func _lay_egg() -> void:
	step = Step.LAYING
	screen.board.hen.layer = Rr2Assets.DANCE_HEN_LAYER
	screen.board.hen.play(Rr2Assets.SheetTrack.FIRST)
	laid_egg = screen.create_placed_actor(Rr2Assets.DANCE_LAID_EGG, Rr2Assets.DANCE_LAID_EGG_LAYER, Rr2Assets.DANCE_LAID_EGG_POSITION)
	laid_egg.screen_callback.connect(_on_egg_callback)
	laid_egg.play(Rr2Assets.SheetTrack.FIRST)

func _add_egg() -> void:
	laid_egg.hide_actor()
	screen.board.play_eggs(screen.rules.item_count)
	if screen.rules.item_count < Rr2DanceRules.ITEMS_PER_GEM:
		step = Step.ADDING
		screen.rabbit.hold_still()
		screen.play_effect(Rr2Assets.DANCE_EGG_ADDED_EFFECT)
	else:
		step = Step.TENTH_EGG
		screen.rabbit.talk(Rr2Assets.DANCE_TENTH_EGG_SPEECH)

func _start_parade() -> void:
	step = Step.PARADE
	screen.board.play_eggs(0)
	screen.board.set_signs_shown(false)
	parade = screen.create_placed_actor(Rr2Assets.DANCE_PARADE, Rr2Assets.DANCE_PARADE_LAYER, Rr2Assets.DANCE_PARADE_POSITION)
	parade.play(Rr2Assets.SheetTrack.FIRST)
	screen.play_effect(Rr2Assets.DANCE_PARADE_EFFECT)

func _fill_basket() -> void:
	step = Step.BASKET
	parade.hide_actor()
	screen.board.set_signs_shown(true)
	screen.board.basket.play(screen.rules.gem_count - 1)
	screen.play_effect(Rr2Assets.DANCE_BASKET_EFFECT)

func _say_level_line(next_step: Step, line_index: int) -> void:
	step = next_step
	screen.play_speech(Rr2Assets.DANCE_LEVEL_FINISHED_SPEECH[screen.rules.level][line_index])

func _is_held(actor: TlcActor) -> bool:
	return actor.state == TlcActor.ActorState.HELD

func _on_egg_callback(code: int, event: TlcAnimationEvent) -> void:
	if code == Rr2Assets.DANCE_SOUND_CALLBACK:
		screen.play_effect(Rr2Assets.dance_effect(event.offset_x))
