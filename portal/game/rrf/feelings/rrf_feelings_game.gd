class_name RrfFeelingsGame
extends RrfOutsideGame

const FIELD_IDLE = "idle"
const FIELD_PAINT_OFFSETS = "paint_offsets"
const FIELD_PAINTING_SOUND = "painting_sound"
const FIELD_VANISH_SOUND = "vanish_sound"
const IDLE_SITE = "feelings_idle"
const NARRATOR = ""

var rules: RrfFeelingsRules = null
var board: RrfFeelingsBoard = null
var hand: RrfFeelingsHand = null
var chosen_figure = RrfFeelingsBoard.NO_FIGURE

func build() -> void:
	var random_pick = screen.module.random_pick
	rules = RrfFeelingsRules.create(screen.talk.table(), random_pick, random_pick.random)
	var session = screen.session()
	rules.deal(session.solved(screen.place_config.place) if session.has_active() else 0)
	screen.talk.show_speaker(RrfFeelingsPlace.RESTING_BIRDS)
	if not (session.has_active() and session.is_first_visit(screen.place_config.screen_name)):
		screen.talk.show_speaker(RrfFeelingsPlace.PIERRE)

func scene_after_greeting() -> void:
	for speaker_name in [RrfFeelingsPlace.PIERRE, RrfFeelingsPlace.RABBIT, RrfFeelingsPlace.RESTING_BIRDS]:
		screen.talk.hide_speaker(speaker_name)
	screen.show_scene(RrfAssets.FEELINGS_PALETTE, RrfAssets.FEELINGS_BACKGROUND)
	screen.talk.show_speaker(RrfFeelingsPlace.SINGER)
	board = RrfFeelingsBoard.create(screen, rules)
	hand = RrfFeelingsHand.create(screen)
	screen.say(_lines(rules.question_clips()))

func on_press(_spot: String, point: Vector2i) -> void:
	var figure = board.figure_at(point)
	if figure == RrfFeelingsBoard.NO_FIGURE:
		if board.is_asker_at(point):
			screen.say(_lines(rules.ask_again_clips()))
		return
	chosen_figure = figure
	var right = rules.is_right(figure)
	var lines = _lines(rules.answer_clips(figure))
	if right:
		screen.session().count_solved(screen.place_config.place)
	screen.say_answer(lines, right)

func on_speech_over() -> void:
	if screen.answer_solves:
		screen.start_solving(_fill_solving)
		return
	_play(str(screen.talk.table()[FIELD_VANISH_SOUND]))
	rules.remove(chosen_figure)
	board.remove(chosen_figure)

func cursor_for(_spot: String, point: Vector2i) -> int:
	if board.figure_at(point) != RrfFeelingsBoard.NO_FIGURE or board.is_asker_at(point):
		return RrfAssets.CursorNumber.POINTING
	return RrfAssets.CursorNumber.ARROW

func solving_can_be_cut() -> bool:
	return false

func idle_lines() -> Array:
	var variants: Array = screen.talk.table()[FIELD_IDLE]
	return variants[screen.pick(IDLE_SITE, variants.size())]

func _lines(clips: Array[String]) -> Array:
	return clips.map(func(clip): return {RrfOutsideTalk.FIELD_SPEAKER: NARRATOR, RrfOutsideTalk.FIELD_CLIP: clip})

func _play(sound_key: String) -> void:
	screen.sounds.play(sound_key, TlcSoundChannel.Category.EFFECT, 0.0, false, RrfAssets.OUTSIDE_EFFECT_PRIORITY)

func _fill_solving(queue: RrfClipQueue) -> void:
	var table = screen.talk.table()
	var paint_offset: Array = table[FIELD_PAINT_OFFSETS][chosen_figure]
	queue.add_action(hand.action(Vector2i(int(paint_offset[0]), int(paint_offset[1])), str(table[FIELD_PAINTING_SOUND])))
