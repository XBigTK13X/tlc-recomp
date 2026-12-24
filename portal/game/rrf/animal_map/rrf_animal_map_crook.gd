class_name RrfAnimalMapCrook
extends RefCounted

const CROOK_FRAME = 0
const TIP_FRAME = 1
const TRACK = 0
const CROOK_LAYER_BEHIND = -1
const CROOK_LAYER_IN_FRONT = 1

var crook: TlcActor = null
var tip: TlcActor = null
var steps: Array = []
var step_index = -1
var _screen: RrfOutsideScreen = null
var _animal: TlcActor = null
var _sounds: Array = []
var _top = 0

static func create(screen: RrfOutsideScreen, board: RrfAnimalMapBoard, sound_keys: Array) -> RrfAnimalMapCrook:
	var ending = RrfAnimalMapCrook.new()
	ending._screen = screen
	ending._sounds = sound_keys
	ending._build(board, RrfAnimalMapRules.RIGHT_ANIMAL)
	return ending

func action() -> RrfQueueAction:
	return RrfQueueAction.counted(steps.size(), _play.bind(0), _show)

func _build(board: RrfAnimalMapBoard, target: int) -> void:
	var sheet = _screen.stage.pack.sheet(RrfAssets.ANIMAL_MAP_CROOK_SHEET)
	var box = board.boxes[target]
	var animal_layer = RrfAssets.ANIMAL_MAP_ANIMAL_LAYER + 2 * board.ranks[target]
	_animal = board.animals[target]
	_top = RrfAnimalMapRules.goal_of(box).y - sheet.frame_front_cel(TRACK, CROOK_FRAME).offset_y
	var crook_width = sheet.cel_size(sheet.frame_front_cel(TRACK, CROOK_FRAME).code).x
	var tip_width = sheet.cel_size(sheet.frame_front_cel(TRACK, TIP_FRAME).code).x
	steps = RrfAnimalMapRules.pull_steps(box, crook_width, tip_width)
	crook = _screen.create_actor(RrfAssets.ANIMAL_MAP_CROOK_SHEET, animal_layer + CROOK_LAYER_BEHIND)
	tip = _screen.create_actor(RrfAssets.ANIMAL_MAP_CROOK_SHEET, animal_layer + CROOK_LAYER_IN_FRONT)

func _show(index: int) -> void:
	step_index = index
	var step: Dictionary = steps[index]
	var position = Vector2i(step[RrfAnimalMapRules.FIELD_CROOK_LEFT], _top)
	crook.base_position = position
	crook.show_frame(TRACK, CROOK_FRAME)
	if step[RrfAnimalMapRules.FIELD_TIP_SHOWN]:
		tip.base_position = position
		tip.show_frame(TRACK, TIP_FRAME)
	_animal.move_to(Vector2i(step[RrfAnimalMapRules.FIELD_ANIMAL_SHIFT], 0))
	if step[RrfAnimalMapRules.FIELD_PUSHES]:
		_play(1)

func _play(sound_number: int) -> void:
	_screen.sounds.play(str(_sounds[sound_number]), TlcSoundChannel.Category.EFFECT, 0.0, false, RrfAssets.OUTSIDE_EFFECT_PRIORITY)
