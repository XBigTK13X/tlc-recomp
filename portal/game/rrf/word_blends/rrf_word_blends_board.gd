class_name RrfWordBlendsBoard
extends RefCounted

const FIRST_TRACK = 0
const SLIDE_DEPTH = RrfAssets.WORD_BLENDS_SLIDE_STEP * RrfAssets.WORD_BLENDS_SLIDE_STEPS

var bar: TlcActor = null
var places: Array[TlcActor] = []
var figures: Array[RrfCharacter] = []
var reward: TlcActor = null
var offset = SLIDE_DEPTH
var _screen: RrfScreen = null
var _rules: RrfWordBlendsRules = null
var _step = 0

static func create(screen: RrfScreen, table: Dictionary, rules: RrfWordBlendsRules) -> RrfWordBlendsBoard:
	var board = RrfWordBlendsBoard.new()
	board._screen = screen
	board._rules = rules
	board.bar = screen.create_actor(RrfAssets.WORD_BLENDS_BAR_SHEET, RrfAssets.WORD_BLENDS_BAR_LAYER)
	for sheet_key in RrfAssets.WORD_BLENDS_PLACE_SHEETS:
		board.places.append(screen.create_actor(sheet_key, RrfAssets.WORD_BLENDS_PLACE_LAYER))
	for blend in table[RrfWordBlendsRules.FIELD_BLENDS]:
		var sheet = RrfCharacterSheet.from_pack(screen.stage.pack, str(blend.figure))
		var figure = RrfCharacter.create(screen, sheet, RrfAssets.WORD_BLENDS_FIGURE_LAYER)
		figure.hide()
		board.figures.append(figure)
	board.bar.show_frame(FIRST_TRACK, 0)
	board._move(SLIDE_DEPTH)
	return board

func figure_at(place: int) -> RrfCharacter:
	return figures[_rules.blend_at(place)]

func show_word() -> void:
	_release_reward()
	for figure in figures:
		figure.hide()
	for place in places.size():
		places[place].show_frame(FIRST_TRACK, 0)
		figure_at(place).show_pose(place)
	_move(offset)

func show_reward(sheet: TlcAnimationSheet) -> void:
	for figure in figures:
		figure.hide()
	for actor in places:
		actor.hide_actor()
	_release_reward()
	reward = TlcActor.new()
	reward.load_sheet(sheet)
	_screen.add_actor(reward, RrfAssets.WORD_BLENDS_REWARD_LAYER)
	reward.show_frame(FIRST_TRACK, 0)
	_move(offset)

func slide(up: bool) -> void:
	_step = -RrfAssets.WORD_BLENDS_SLIDE_STEP if up else RrfAssets.WORD_BLENDS_SLIDE_STEP
	_move(SLIDE_DEPTH if up else 0)

func step() -> bool:
	_move(clampi(offset + _step, 0, SLIDE_DEPTH))
	return offset == (0 if _step < 0 else SLIDE_DEPTH)

func take(place: int) -> void:
	places[place].hide_actor()

func _move(new_offset: int) -> void:
	offset = new_offset
	var shifted = Vector2i(0, offset)
	bar.move_to(shifted)
	for actor in places:
		actor.move_to(shifted)
	for figure in figures:
		for actor in figure.part_actors:
			actor.move_to(shifted)
	if reward != null:
		reward.move_to(shifted)

func _release_reward() -> void:
	if reward != null:
		_screen.release_actor(reward)
		reward = null
