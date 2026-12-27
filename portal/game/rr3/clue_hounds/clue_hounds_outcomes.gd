class_name Rr3ClueHoundsOutcomes
extends RefCounted

static func reward(screen: Rr3ClueHoundsScreen) -> bool:
	screen.stop_answering()
	var rules = screen.rules
	var praise = rules.rare_praise()
	if praise >= 0 and screen.module.session.voice_enabled():
		screen.stop_sound()
		if not await screen.say_line(Rr3Assets.clue_feedback_voice(Rr3Assets.CLUE_HOUNDS_RARE_PRAISE_VOICE_BASE + praise)):
			return false
	if not await screen.sequence.wait_ms(Rr3Assets.ACTIVITY_POINT_MILLISECONDS):
		return false
	screen.hotspots.remove(Rr3ClueHoundsScreen.SIGN_SPOT)
	screen.board.clear_sign()
	var earned: int = Rr3ClueHoundsRules.POINTS_BY_TRY[rules.try_index - 1]
	for ii in earned:
		screen.play_effect(Rr3Assets.CLUE_HOUNDS_POINT_EFFECT)
		screen.frame.show_meter(rules.points - earned + ii + 1)
		if not await screen.sequence.wait_ms(Rr3Assets.ACTIVITY_POINT_MILLISECONDS):
			return false
	return true

static func explain(screen: Rr3ClueHoundsScreen, outcome: Rr3ClueHoundsRules.Outcome) -> bool:
	var rules = screen.rules
	var feedback = rules.last_feedback
	var part = rules.feedback_part
	var clips = Rr3Assets.clue_feedback_voices(feedback, part, rules.needed_words)
	if not await screen.hosts.answer(screen.board.feedback_runs(feedback, part), clips):
		return false
	var is_last = outcome == Rr3ClueHoundsRules.Outcome.REVEALED or rules.try_index >= Rr3ClueHoundsRules.TRY_LIMIT
	screen.frame.show_prompt(Rr3Assets.ACTIVITY_PROMPT_GO_ON if is_last else Rr3Assets.ACTIVITY_PROMPT_TRY_AGAIN)
	if not await screen.await_close():
		return false
	return await screen.hosts.dismiss()
