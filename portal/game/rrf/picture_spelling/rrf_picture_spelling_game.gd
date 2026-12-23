class_name RrfPictureSpellingGame
extends RrfOutsideGame

const FIELD_LETTER_SOUND = "letter_sound"
const FIELD_USED_LETTER_SOUND = "used_letter_sound"
const FIELD_SOLVED_CLIP = "solved_clip"
const FIELD_SPEAKER = "speaker"
const FIELD_CLIP = "clip"
const TALKER = "talker"
const PICTURE_SPOT = "word_picture"
const PLATE_SPOTS = ["letter_1", "letter_2", "letter_3"]

var rules: RrfPictureSpellingRules = null
var board: RrfPictureSpellingBoard = null
var way_in: TlcActor = null

func build() -> void:
	var pick: RrfRandomPick = screen.module.random_pick
	rules = RrfPictureSpellingRules.create(screen.talk.table(), pick, pick.random)
	rules.deal(screen.session().solved(screen.place_config.place) if screen.session().has_active() else 0)
	way_in = screen.create_actor(RrfAssets.PICTURE_SPELLING_WAY_IN_SHEET, RrfAssets.PICTURE_SPELLING_WAY_IN_LAYER)
	way_in.show_frame(0, 0)
	board = RrfPictureSpellingBoard.create(screen, rules.word_number(), rules.word(), rules.letters())
	_show_question()

func on_press(spot: String, _point: Vector2i) -> void:
	if spot == PICTURE_SPOT:
		screen.say([_line(rules.word_clip())])
		return
	var plate = PLATE_SPOTS.find(spot)
	var verdict = rules.answer(plate)
	var table: Dictionary = screen.talk.table()
	var sound = FIELD_USED_LETTER_SOUND if verdict == RrfPictureSpellingRules.Verdict.USED else FIELD_LETTER_SOUND
	screen.sounds.play(str(table[sound]), TlcSoundChannel.Category.EFFECT, 0.0, false, RrfAssets.OUTSIDE_EFFECT_PRIORITY)
	if verdict == RrfPictureSpellingRules.Verdict.USED:
		return
	var is_right = verdict == RrfPictureSpellingRules.Verdict.RIGHT
	board.press_plate(plate)
	board.show_word(rules.word() if is_right else rules.text_with(plate), RrfAssets.PICTURE_SPELLING_RIGHT_INK if is_right else RrfAssets.PICTURE_SPELLING_WRONG_INK)
	if is_right:
		screen.session().count_solved(screen.place_config.place)
	screen.say_answer(rules.answer_clips(plate).map(_line), is_right)

func on_speech_over() -> void:
	if screen.answer_solves:
		screen.start_solving(_fill_solving)
	else:
		_show_question()

func cursor_for(spot: String, _point: Vector2i) -> int:
	var plate = PLATE_SPOTS.find(spot)
	if plate < 0 or rules.is_used(plate):
		return RrfAssets.CursorNumber.ARROW
	return RrfAssets.CursorNumber.POINTING

func on_tick() -> void:
	board.tick()

func release() -> void:
	board.clear()

func _show_question() -> void:
	board.show_word(rules.question_text(), RrfAssets.PICTURE_SPELLING_QUESTION_INK)

func _line(clip_key: String) -> Dictionary:
	return {FIELD_SPEAKER: TALKER, FIELD_CLIP: clip_key}

func _fill_solving(queue: RrfClipQueue) -> void:
	var pack: TlcPack = screen.stage.pack
	queue.add_action(RrfQueueAction.create(board.drop_remaining_plates))
	queue.add_animation(pack.sheet(RrfAssets.PICTURE_SPELLING_EFFECT_SHEET), RrfAssets.PICTURE_SPELLING_EFFECT_LAYER)
	queue.add_action(RrfQueueAction.create(board.clear))
	queue.add_actor_animation(way_in, way_in.sheet, true)
	var clip = screen.module.clips().clip(str(screen.talk.table()[FIELD_SOLVED_CLIP]))
	queue.add_clip(clip, screen.talk.characters[screen.place_config.rabbit_name])
