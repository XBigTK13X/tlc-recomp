class_name Rr3EdWordsRabbit
extends RefCounted

const ACTOR_LAYER = 0

var screen: Rr3EdWordsScreen = null
var actor: Rr3SequenceActor = null
var talking = false
var _effect_key = ""

static func create(rabbit_screen: Rr3EdWordsScreen) -> Rr3EdWordsRabbit:
	var rabbit = Rr3EdWordsRabbit.new()
	rabbit.screen = rabbit_screen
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
	if not await screen.sequence.wait_ms(Rr3Assets.ED_WORDS_BUBBLE_MILLISECONDS):
		return false
	if not await _talk(Rr3Assets.ED_WORDS_FEEDBACK_TRACKS[1], entries if voiced else []):
		return false
	return await _dismiss(Rr3Assets.ED_WORDS_FEEDBACK_TRACKS[2])

func praise(pose: int, word: int) -> bool:
	screen.phase = Rr3EdWordsScreen.Phase.BUSY
	_play(Rr3Assets.ED_WORDS_PRAISE_TRACK_BASES[0] + pose)
	if not await screen.sequence.until_finished(actor):
		return false
	var voiced = screen.module.session.voice_enabled()
	if not voiced:
		screen.play_effect(Rr3Assets.ED_WORDS_EFFECT_BUBBLE)
	screen.board.show_praise(word)
	screen.frame.show_prompt(Rr3Assets.ED_WORDS_PROMPT_CLOSE)
	var clip = Rr3Assets.ed_words_voice(Rr3Assets.ED_WORDS_PRAISE_VOICE_IDS[word])
	var entries: Array = [0, clip] if voiced else []
	if not await _talk(Rr3Assets.ED_WORDS_PRAISE_TRACK_BASES[1] + pose, entries, Rr3EdWordsScreen.Phase.PRAISE):
		return false
	return await _dismiss(Rr3Assets.ED_WORDS_PRAISE_TRACK_BASES[2] + pose)

func _dismiss(leave_track: int) -> bool:
	if not await screen.await_request(Rr3EdWordsScreen.Phase.FEEDBACK):
		return false
	screen.phase = Rr3EdWordsScreen.Phase.BUSY
	screen.stop_sound()
	_play(leave_track)
	if not await screen.sequence.until_finished(actor):
		return false
	screen.release_actor(actor)
	actor = null
	screen.board.clear_bubble()
	return true

func _talk(track_index: int, entries: Array, talk_phase: Rr3EdWordsScreen.Phase = Rr3EdWordsScreen.Phase.LINE) -> bool:
	_play(track_index)
	talking = not entries.is_empty()
	var played = await screen.play_lines(entries, talk_phase)
	talking = false
	if not played:
		return false
	if not entries.is_empty():
		actor.rest()
		return true
	if not await screen.sequence.until(func(): return screen.was_cut() or actor.is_finished()):
		return false
	actor.rest()
	return true

func tick() -> void:
	if talking and actor.is_finished():
		actor.start(actor.track_index)

func _play(track_index: int) -> void:
	if actor == null:
		actor = Rr3SequenceActor.create(screen.stage.pack.sheet(Rr3Assets.ED_WORDS_RABBIT))
		screen.add_actor(actor, ACTOR_LAYER)
		actor.screen_callback.connect(_on_sheet_sound)
	actor.start(track_index)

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
