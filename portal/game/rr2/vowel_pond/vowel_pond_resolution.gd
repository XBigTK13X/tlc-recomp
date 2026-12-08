class_name Rr2VowelPondResolution
extends RefCounted

const NET_LIFT_TRACK = 1
const NET_THROW_TRACK = 2
const REWARD_WAIT_TICKS = 20
const GEM_WAIT_TICKS = 26
const SPOKEN_GEM_LIMIT = 2

var screen: Rr2VowelPondScreen = null

static func create(owner_screen: Rr2VowelPondScreen) -> Rr2VowelPondResolution:
	var resolution = Rr2VowelPondResolution.new()
	resolution.screen = owner_screen
	return resolution

func run(side: int, outcome: Rr2VowelPondRules.Outcome) -> void:
	var sequence = screen.sequence
	var board = screen.board
	var correct = outcome == Rr2VowelPondRules.Outcome.CORRECT
	screen.raccoon.rest()
	var face = board.play_face(Rr2VowelPondBoard.Face.TALK, Rr2VowelPondScripts.CATCH_FACE_TRACKS[0])
	screen.play_speech(Rr2Assets.vowel_pond_sound(screen.swimmers.fish.sound_id))
	if not await sequence.until_held(face):
		return
	face.play(Rr2VowelPondScripts.CATCH_FACE_TRACKS[1])
	if not await sequence.until_held(face):
		return
	if not await catch_motion(side, correct):
		return
	if correct:
		await _finish_correct(side)
	else:
		await _finish_wrong(side)

func catch_motion(side: int, happy: bool) -> bool:
	var sequence = screen.sequence
	var board = screen.board
	board.net.play(Rr2VowelPondBoard.NET_SCOOP_TRACK)
	if not await sequence.until_held(board.net):
		return false
	screen.swimmers.take()
	board.net.play(NET_LIFT_TRACK)
	if not await sequence.until_held(board.net):
		return false
	board.play_face(Rr2VowelPondBoard.Face.HAPPY if happy else Rr2VowelPondBoard.Face.SAD, side - 1)
	board.net.play(NET_THROW_TRACK)
	board.play_side_actor(board.toss, Rr2Assets.VOWEL_POND_TOSS_POSITIONS, side, side - 1)
	if not await sequence.until_finished(board.toss):
		return false
	board.net.show_still(Rr2VowelPondBoard.NET_SCOOP_TRACK)
	return true

func _finish_correct(side: int) -> void:
	var board = screen.board
	board.show_lists()
	var choice = screen.stage.random.randi() % Rr2Assets.VOWEL_POND_REACTION_CHOICES
	var variants = Rr2Assets.VOWEL_POND_REACTION_VARIANTS
	var kind = maxi(0, choice - variants + 1)
	var track = side - 1 if kind > 0 else choice + (side - 1) * variants
	var reaction = board.play_side_actor(board.reactions[kind], Rr2Assets.VOWEL_POND_REACTION_POSITIONS[kind], side, track)
	if not await screen.sequence.until_finished(reaction):
		return
	board.rest_face()
	if screen.rules.has_match_left():
		screen.raccoon.put_away()
		screen.swimmers.spawn()
		screen.finish_resolution()
		return
	await _reward()

func _finish_wrong(side: int) -> void:
	var sequence = screen.sequence
	var board = screen.board
	var complaint = board.play_side_actor(board.complaint, Rr2Assets.VOWEL_POND_COMPLAINT_POSITIONS, side, side - 1)
	if not await sequence.until_finished(complaint):
		return
	var leaver = board.play_side_actor(board.wrong_leave, Rr2Assets.VOWEL_POND_WRONG_LEAVE_POSITIONS, side, side - 1)
	if not await sequence.until_finished(leaver):
		return
	board.rest_face()
	screen.swimmers.spawn()
	screen.finish_resolution()
	if screen.rules.consume_replay():
		screen.announce()

func _reward() -> void:
	var sequence = screen.sequence
	var rules = screen.rules
	var board = screen.board
	if not await _praise():
		return
	var stored = rules.item_count
	var full = rules.add_items()
	board.add_shore_fish(stored, rules.item_count)
	screen.save_progress()
	if not await sequence.wait_ticks(REWARD_WAIT_TICKS):
		return
	if not full:
		screen.start_round()
		return
	if not await screen.lessons.say_reward_line(Rr2VowelPondScripts.FULL_SHORE_LINE, Rr2Assets.VOWEL_POND_FULL_SHORE_SPEECH):
		return
	if rules.gem_count < SPOKEN_GEM_LIMIT and not await screen.lessons.say_reward_line(Rr2VowelPondScripts.NEXT_GEM_LINE, Rr2Assets.VOWEL_POND_NEXT_GEM_SPEECH):
		return
	var gem_index = rules.gem_count
	var level_done = rules.convert_items_to_gem()
	screen.save_progress()
	board.hide_shore_fish()
	board.convert.play(Rr2Assets.SheetTrack.FIRST)
	screen.play_effect(Rr2Assets.VOWEL_POND_CONVERT_SOUND)
	if not await sequence.until_finished(board.convert):
		return
	board.gems[gem_index].show_still(Rr2Assets.SheetTrack.FIRST)
	screen.play_effect_if_idle(Rr2Assets.VOWEL_POND_GEM_SOUND)
	if not await sequence.wait_ticks(GEM_WAIT_TICKS):
		return
	if not level_done:
		screen.start_round()
		return
	for line in Rr2Assets.VOWEL_POND_LEVEL_FINISHED_SPEECH[rules.level]:
		if not await _say(line):
			return
	screen.advance_level()

func _praise() -> bool:
	if not screen.speaks():
		return await screen.sequence.until_sound_idle()
	var pair_level = screen.rules.level == Rr2VowelPondRules.PAIR_LEVEL
	if screen.long_praise_due:
		screen.long_praise_due = false
		if pair_level:
			return await screen.raccoon.run(Rr2VowelPondScripts.FIRST_PAIR_PRAISE, Rr2Assets.VOWEL_POND_FIRST_PAIR_PRAISE_SPEECH)
		return await screen.raccoon.run(Rr2VowelPondScripts.FIRST_PRAISE, Rr2Assets.VOWEL_POND_FIRST_PRAISE_SPEECH)
	var choice = screen.stage.random.randi() % Rr2VowelPondScripts.PRAISES.size()
	if pair_level and choice == 0:
		return await screen.raccoon.run(Rr2VowelPondScripts.PAIR_OPENING_PRAISE, [Rr2Assets.VOWEL_POND_PAIR_PRAISE_SPEECH])
	return await screen.raccoon.run(Rr2VowelPondScripts.PRAISES[choice], [Rr2Assets.VOWEL_POND_PRAISE_SPEECH[choice]])

func _say(key: String) -> bool:
	screen.play_speech(key)
	return await screen.sequence.until_sound_idle()
