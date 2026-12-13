class_name Rr3ScoopDialog
extends RefCounted

const LATER_CLOSE_SOUND_BASE = 0
const PART_IS_NOT_PREFIX = "scoop_clause_is_not_"
const PART_IS_PREFIX = "scoop_clause_is_"
const TEMPLATE_NAMES = {
	Rr3ScoopRules.Feedback.NOT_IN_PART: "scoop_feedback_not_in_part",
	Rr3ScoopRules.Feedback.BELONGS_TO_PART: "scoop_feedback_belongs_to_part",
	Rr3ScoopRules.Feedback.NAMES_PART: "scoop_feedback_names_part",
}
const VOICE_KINDS = {
	Rr3ScoopRules.Feedback.NOT_IN_PART: "not_in_part",
	Rr3ScoopRules.Feedback.BELONGS_TO_PART: "belongs_to_part",
	Rr3ScoopRules.Feedback.NAMES_PART: "names_part",
}

var screen: Rr3ScoopScreen = null
var box: TlcActor = null
var text_block: TlcTextBlock = null
var voice_keys: Array = []
var close_requested = false

static func create(dialog_screen: Rr3ScoopScreen) -> Rr3ScoopDialog:
	var dialog = Rr3ScoopDialog.new()
	dialog.screen = dialog_screen
	return dialog

func run(phrase: Rr3ScoopPhrase) -> bool:
	var board = screen.board
	var feedback = screen.rules.last_feedback
	close_requested = false
	var opening = _play(Rr3Assets.SCOOP_DIALOG_OPEN, Rr3Assets.SCOOP_DIALOG_SOUND_BASE)
	if not await screen.sequence.until_finished(opening):
		return false
	board.rest(opening)
	_show_box(phrase, feedback)
	var talking = _play(Rr3Assets.SCOOP_DIALOG_TALK, Rr3Assets.SCOOP_DIALOG_SOUND_BASE)
	if not await screen.sequence.wait_ticks(1):
		return false
	board.clear_poses()
	voice_keys = _voice_keys(phrase, feedback)
	var entries: Array = []
	for key in voice_keys:
		entries.append_array([0, key])
	if not await screen.voices.run(talking, entries):
		return false
	board.rest(talking)
	var revealed = feedback == Rr3ScoopRules.Feedback.NAMES_PART
	screen.frame.show_prompt(Rr3Assets.ACTIVITY_PROMPT_GO_ON if revealed else Rr3Assets.ACTIVITY_PROMPT_TRY_AGAIN)
	screen.phase = Rr3ScoopScreen.Phase.DIALOG
	if not await screen.sequence.until(func(): return close_requested):
		return false
	_hide_box()
	screen.show_standing_prompt()
	board.clear_poses()
	var first = feedback == Rr3ScoopRules.Feedback.NOT_IN_PART
	var closing = _play(
		Rr3Assets.SCOOP_DIALOG_CLOSE_FIRST if first else Rr3Assets.SCOOP_DIALOG_CLOSE_LATER,
		Rr3Assets.SCOOP_DIALOG_SOUND_BASE if first else LATER_CLOSE_SOUND_BASE)
	if not await screen.sequence.until_finished(closing):
		return false
	screen.release_actor(closing)
	return true

func close() -> void:
	close_requested = true
	screen.phase = Rr3ScoopScreen.Phase.BUSY

func _play(sheet_key: String, sound_base: int) -> TlcActor:
	return screen.board.play_sheet(sheet_key, Rr3ScoopBoard.BEHIND_EDGE_LAYER, sound_base)

func _show_box(phrase: Rr3ScoopPhrase, feedback: Rr3ScoopRules.Feedback) -> void:
	box = screen.board.show_still(Rr3Assets.SCOOP_DIALOG_BOX, Rr3ScoopBoard.BOX_LAYER, Rr3Assets.SCOOP_DIALOG_BOX_POSITION)
	var runs = Rr3TextRuns.build(screen.ui_string(TEMPLATE_NAMES[feedback]), [phrase.text, _second_value(feedback)], Rr3Assets.SCOOP_TEXT_INK)
	var area = Rr3Assets.SCOOP_DIALOG_TEXT_RECT
	text_block = TlcTextBlock.create(screen.stage.pack.font(Rr3Assets.FONT), runs, area.size.x, area.position)
	text_block.place(area.position + Vector2i(0, (area.size.y - text_block.text_size().y) / 2))
	screen.board.overlay.add_child(text_block)

func _hide_box() -> void:
	screen.release_actor(box)
	box = null
	screen.board.overlay.remove_child(text_block)
	text_block.free()
	text_block = null

func _second_value(feedback: Rr3ScoopRules.Feedback) -> String:
	var part = str(screen.words.scoop_parts(screen.rules.level)[screen.rules.feedback_part_index])
	match feedback:
		Rr3ScoopRules.Feedback.NOT_IN_PART:
			return screen.ui_string(PART_IS_NOT_PREFIX + part)
		Rr3ScoopRules.Feedback.BELONGS_TO_PART:
			return screen.ui_string(PART_IS_PREFIX + part)
	return screen.ui_string(Rr3Assets.sentence_part_string_name(part))

func _voice_keys(phrase: Rr3ScoopPhrase, feedback: Rr3ScoopRules.Feedback) -> Array:
	var sound_id = screen.words.scoop_feedback_sound_id(VOICE_KINDS[feedback], screen.rules.feedback_part_index)
	return screen.rules.feedback_clips(feedback).map(func(clip):
		match clip:
			Rr3ScoopRules.Clip.OPENING_NO:
				return Rr3Assets.SCOOP_VOICE_NO
			Rr3ScoopRules.Clip.OPENING_SORRY:
				return Rr3Assets.SCOOP_VOICE_SORRY
			Rr3ScoopRules.Clip.PHRASE:
				return screen.phrase_voice(phrase)
			Rr3ScoopRules.Clip.PART_IS:
				return Rr3Assets.SCOOP_VOICE_PART_IS
			Rr3ScoopRules.Clip.PART_END:
				return Rr3Assets.SCOOP_VOICE_PART_END
		return Rr3Assets.scoop_feedback_voice(sound_id))
