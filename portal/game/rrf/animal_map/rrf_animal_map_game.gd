class_name RrfAnimalMapGame
extends RrfOutsideGame

const FIELD_CROOK_SOUNDS = "crook_sounds"
const FIELD_IDLE = "idle"
const IDLE_SITE = "animal_map_idle"
const EFFECT_SPEAKER = ""

var rules: RrfAnimalMapRules = null
var board: RrfAnimalMapBoard = null
var crook: RrfAnimalMapCrook = null

func build() -> void:
	rules = RrfAnimalMapRules.create(screen.talk.table(), screen.module.random_pick)
	rules.deal(screen.session().solved(screen.place_config.place) if screen.session().has_active() else 0)
	board = RrfAnimalMapBoard.create(screen, rules.habitat(), rules.set_number())

func on_press(_spot: String, point: Vector2i) -> void:
	var animal = board.animal_at(point)
	if animal == RrfAnimalMapBoard.NO_ANIMAL:
		return
	var right = rules.is_right(animal)
	if right:
		screen.session().count_solved(screen.place_config.place)
	var clips = rules.answer_clips(right)
	var lines: Array = []
	for index in clips.size():
		lines.append(_line(EFFECT_SPEAKER if index == 0 else RrfAnimalMapPlace.BABS, clips[index]))
	screen.say_answer(lines, right)

func cursor_for(_spot: String, point: Vector2i) -> int:
	if board.animal_at(point) == RrfAnimalMapBoard.NO_ANIMAL:
		return RrfAssets.CursorNumber.ARROW
	return RrfAssets.CursorNumber.POINTING

func on_speech_over() -> void:
	if screen.answer_solves:
		screen.start_solving(_fill_solving)

func solving_can_be_cut() -> bool:
	return false

func idle_lines() -> Array:
	var variants: Array = screen.talk.table()[FIELD_IDLE]
	return variants[screen.pick(IDLE_SITE, variants.size())]

func _line(speaker: String, clip: String) -> Dictionary:
	return {RrfOutsideTalk.FIELD_SPEAKER: speaker, RrfOutsideTalk.FIELD_CLIP: clip}

func _fill_solving(queue: RrfClipQueue) -> void:
	crook = RrfAnimalMapCrook.create(screen, board, screen.talk.table()[FIELD_CROOK_SOUNDS])
	queue.add_action(crook.action())
	queue.add_clip(screen.module.clips().clip(rules.solved_clip()), screen.talk.characters[RrfAnimalMapPlace.BABS])
