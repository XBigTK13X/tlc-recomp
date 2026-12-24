class_name RrfFeelingsHand
extends RefCounted

const STEP_COUNT = 60
const PAINT_STEP = RrfFeelingsRules.HAND_STEP_COUNT
const TRACK = 0
const HAND_FRAME = 0
const ARM_FRAME = 1

var hand: TlcActor = null
var arm: TlcActor = null
var step_index = -1
var move = Vector2i.ZERO
var offset = Vector2i.ZERO
var _screen: RrfOutsideScreen = null
var _painting_sound = ""

static func create(screen: RrfOutsideScreen) -> RrfFeelingsHand:
	var ending = RrfFeelingsHand.new()
	ending._screen = screen
	ending.hand = screen.create_actor(RrfAssets.FEELINGS_HAND_SHEET, RrfAssets.FEELINGS_HAND_LAYER)
	ending.hand.show_frame(TRACK, HAND_FRAME)
	ending.arm = screen.create_actor(RrfAssets.FEELINGS_HAND_SHEET, RrfAssets.FEELINGS_HAND_LAYER)
	ending.arm.show_frame(TRACK, ARM_FRAME)
	return ending

func action(paint_offset: Vector2i, painting_sound: String) -> RrfQueueAction:
	return RrfQueueAction.counted(STEP_COUNT, _aim.bind(paint_offset, painting_sound), _show)

func _aim(paint_offset: Vector2i, painting_sound: String) -> void:
	offset = paint_offset
	_painting_sound = painting_sound
	var goal = paint_offset + _placement(_screen.stage.pack.sheet(RrfAssets.FEELINGS_PAINTING_SHEET))
	move = RrfFeelingsRules.hand_step(_placement(hand.sheet), goal)

func _placement(sheet: TlcAnimationSheet) -> Vector2i:
	var cel = sheet.frame_front_cel(TRACK, HAND_FRAME)
	return Vector2i(cel.offset_x, cel.offset_y)

func _show(index: int) -> void:
	step_index = index
	if index < PAINT_STEP:
		hand.move_to(move * (index + 1))
		arm.move_to(move * (index + 1))
	elif index == PAINT_STEP:
		_paint()

func _paint() -> void:
	arm.hide_actor()
	_screen.sounds.play(_painting_sound, TlcSoundChannel.Category.EFFECT, 0.0, false, RrfAssets.OUTSIDE_EFFECT_PRIORITY)
	hand.load_sheet(_screen.stage.pack.sheet(RrfAssets.FEELINGS_PAINTING_SHEET))
	hand.base_position = offset
	hand.keeps_last_frame = true
	hand.play(TRACK)
	hand.step()
