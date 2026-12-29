class_name Rr3ScoopResolution
extends RefCounted

const POINT_PRIORITY = 4
const REVEAL_SOUND_BASE = 0

var screen: Rr3ScoopScreen = null

static func create(resolution_screen: Rr3ScoopScreen) -> Rr3ScoopResolution:
	var resolution = Rr3ScoopResolution.new()
	resolution.screen = resolution_screen
	return resolution

func run(outcome: Rr3ScoopRules.Outcome, desk: int, phrase: Rr3ScoopPhrase) -> bool:
	if outcome == Rr3ScoopRules.Outcome.CORRECT:
		return await _right(desk)
	return await _wrong(outcome, desk, phrase)

func _right(desk: int) -> bool:
	var board = screen.board
	var departure = await _depart()
	if departure == null:
		return false
	var reaction = board.play_sheet(Rr3Assets.SCOOP_RIGHT_REACTIONS[desk], Rr3ScoopBoard.SEQUENCE_LAYER, Rr3Assets.SCOOP_RIGHT_SOUND_BASE)
	screen.release_actor(departure)
	board.replace_idle(desk)
	var voice = Rr3Assets.scoop_desk_voice(desk, true, screen.rules.right_voice_variant())
	if not await screen.voices.run(reaction, [Rr3Assets.SCOOP_RIGHT_VOICE_DELAY_TICKS[desk], voice]):
		return false
	board.rest(reaction, Rr3ScoopBoard.reporter_pose(desk))
	return await _count_points()

func _count_points() -> bool:
	var shown = screen.rules.points - screen.rules.last_points
	screen.frame.show_meter(shown)
	var sound = screen.module.bank_sound(Rr3Assets.SCOOP_BOARD_BANK, Rr3Assets.ACTIVITY_POINT_BANK_INDEX)
	for ii in screen.rules.last_points:
		shown += 1
		screen.stop_sound()
		screen.sound_channel().play(sound, POINT_PRIORITY, TlcSoundChannel.Category.EFFECT)
		screen.frame.show_meter(mini(shown, Rr3ScoopRules.METER_PIECES))
		if not await screen.sequence.wait_ms(Rr3Assets.ACTIVITY_POINT_MILLISECONDS):
			return false
	return true

func _wrong(outcome: Rr3ScoopRules.Outcome, desk: int, phrase: Rr3ScoopPhrase) -> bool:
	var board = screen.board
	screen.stop_typing_song()
	board.clear_pose(Rr3ScoopBoard.reporter_pose(desk))
	var reaction = board.play_sheet(Rr3Assets.SCOOP_WRONG_REACTIONS[desk], Rr3ScoopBoard.SEQUENCE_LAYER, Rr3Assets.SCOOP_WRONG_SOUND_BASE)
	board.replace_idle(desk)
	if not await screen.voices.run(reaction, [0, Rr3Assets.scoop_desk_voice(desk, false)]):
		return false
	board.rest(reaction, Rr3ScoopBoard.reporter_pose(desk))
	board.highlight(screen.rules.selected_desk)
	if not await screen.dialog.run(phrase):
		return false
	if outcome != Rr3ScoopRules.Outcome.REVEALED:
		return true
	if not await _reveal():
		return false
	screen.start_typing_song()
	return true

func _reveal() -> bool:
	var departure = await _depart()
	if departure == null:
		return false
	var reveal = screen.board.play_sheet(Rr3Assets.SCOOP_REVEAL, Rr3ScoopBoard.SEQUENCE_LAYER, REVEAL_SOUND_BASE)
	screen.release_actor(departure)
	if not await screen.sequence.until_finished(reveal):
		return false
	screen.release_actor(reveal)
	return true

func _depart() -> Rr3SequenceActor:
	var board = screen.board
	board.clear_phrase()
	var departure = board.play_sheet(Rr3Assets.SCOOP_PHRASE_DEPARTURE, Rr3ScoopBoard.SEQUENCE_LAYER, Rr3Assets.SCOOP_DEPARTURE_SOUND_BASE)
	board.clear_pose(Rr3ScoopBoard.RABBIT_POSE)
	return departure if await screen.sequence.until_finished(departure) else null
