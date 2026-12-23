class_name RrfWordBlendsLetters
extends RefCounted

const FIRST_TRACK = 0
const FIRST_LETTER = "a"

var actors: Array[TlcActor] = []
var spelled = ""
var _screen: RrfScreen = null

static func create(screen: RrfScreen) -> RrfWordBlendsLetters:
	var letters = RrfWordBlendsLetters.new()
	letters._screen = screen
	return letters

func show_letters(letters: Array[Dictionary]) -> void:
	clear()
	var left = RrfAssets.WORD_BLENDS_LETTERS_LEFT
	for entry in letters:
		var letter: String = entry[RrfWordBlendsRules.FIELD_LETTER]
		var sheet_key = RrfAssets.WORD_BLENDS_BLEND_LETTER_SHEET if entry[RrfWordBlendsRules.FIELD_IS_BLEND] else RrfAssets.WORD_BLENDS_LETTER_SHEET
		var actor = _screen.create_actor(sheet_key, RrfAssets.WORD_BLENDS_LETTER_LAYER)
		var frame = letter.unicode_at(0) - FIRST_LETTER.unicode_at(0)
		var event = actor.sheet.frame_front_cel(FIRST_TRACK, frame)
		actor.base_position = Vector2i(left - event.offset_x, 0)
		actor.show_frame(FIRST_TRACK, frame)
		left += actor.sheet.cel_size(event.code).x + RrfAssets.WORD_BLENDS_LETTER_GAP
		actors.append(actor)
		spelled += letter

func clear() -> void:
	for actor in actors:
		if is_instance_valid(actor):
			_screen.release_actor(actor)
	actors.clear()
	spelled = ""
