class_name Rr3EdWordsRabbit
extends RefCounted

const ACTOR_LAYER = 0

var screen: Rr3EdWordsScreen = null
var actor: TlcActor = null
var sheet: TlcAnimationSheet = null
var _effect_key = ""

static func create(rabbit_screen: Rr3EdWordsScreen) -> Rr3EdWordsRabbit:
	var rabbit = Rr3EdWordsRabbit.new()
	rabbit.screen = rabbit_screen
	rabbit.sheet = Rr3SheetPoses.layered(rabbit_screen.stage.pack.sheet(Rr3Assets.ED_WORDS_RABBIT))
	return rabbit

func feedback(text: String, entries: Array, prompt_index: int) -> bool:
	screen.phase = Rr3EdWordsScreen.Phase.BUSY
	_play(Rr3Assets.ED_WORDS_FEEDBACK_TRACKS[0])
	if not await screen.sequence.until_finished(actor):
		return false
	var voiced = screen.module.session.voice_enabled()
	if not voiced:
		screen.play_effect(Rr3Assets.ED_WORDS_EFFECT_BUBBLE)
	screen.board.show_bubble(text)
	screen.frame.show_prompt(prompt_index)
	if not await _talk(Rr3Assets.ED_WORDS_FEEDBACK_TRACKS[1], entries if voiced else []):
		return false
	if not await screen.await_request(Rr3EdWordsScreen.Phase.FEEDBACK):
		return false
	screen.phase = Rr3EdWordsScreen.Phase.BUSY
	screen.stop_sound()
	_play(Rr3Assets.ED_WORDS_FEEDBACK_TRACKS[2])
	if not await screen.sequence.until_finished(actor):
		return false
	screen.release_actor(actor)
	actor = null
	screen.board.clear_bubble()
	return true

func _talk(track_index: int, entries: Array) -> bool:
	_play(track_index)
	if not await screen.play_lines(entries):
		return false
	if not await screen.sequence.until(func(): return screen.was_cut() or actor.state == TlcActor.ActorState.STOPPED):
		return false
	if screen.was_cut():
		var still = Rr3SheetPoses.final_frame(sheet, track_index)
		screen.release_actor(actor)
		actor = null
		if still != null:
			_load(still)
			actor.show_still(Rr3Assets.SheetTrack.FIRST)
	return true

func _play(track_index: int) -> void:
	if actor != null:
		screen.release_actor(actor)
	_load(sheet)
	actor.screen_callback.connect(_on_sheet_sound)
	actor.play(track_index)

func _load(actor_sheet: TlcAnimationSheet) -> void:
	actor = TlcActor.new()
	actor.load_sheet(actor_sheet)
	screen.add_actor(actor, ACTOR_LAYER)

func _on_sheet_sound(code: int, event: TlcAnimationEvent) -> void:
	var channel = screen.sound_channel()
	if code == Rr3Assets.EVENT_SOUND_STOP:
		if channel.is_playing_key(_effect_key):
			channel.stop()
		return
	var bubble_key = screen.module.bank_sound(Rr3Assets.ED_WORDS_BOARD_BANK, Rr3Assets.ED_WORDS_EFFECT_BUBBLE)
	if code != Rr3Assets.EVENT_SOUND_START or screen.speaking or channel.is_playing_key(bubble_key):
		return
	_effect_key = screen.module.bank_sound(Rr3Assets.ED_WORDS_BOARD_BANK, event.offset_x)
	if _effect_key != "":
		channel.play(_effect_key, Rr3EdWordsScreen.EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)
