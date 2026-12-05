class_name LabelRabbit
extends RefCounted

signal can_taken
signal letter_painted

const CARRY_LAYER = 20
const STANDING_LAYER = 21
const DOG_LAYER = 21
const CLIMBING_LAYER = 10
const CLIMBING_BRUSH_LAYER = 11
const ARM_LAYER = 10
const PAINTING_BRUSH_LAYER = 11
const DIPPING_BRUSH_LAYER = 32
const FIRST_WORD = 0
const LAST_WORD = 2

var screen: Rr1Screen = null
var carry: TlcActor = null
var standing: TlcActor = null
var climbing: TlcActor = null
var arm: TlcActor = null
var arm_alternate: TlcActor = null
var dog: TlcActor = null
var dipping_brush: TlcActor = null
var climbing_brush: TlcActor = null
var painting_brush: TlcActor = null
var painting_brush_alternate: TlcActor = null
var paint_color = -1
var active_arm: TlcActor = null
var active_painting_brush: TlcActor = null
var dog_hotspot = Rr1Assets.LABEL_DOG_HOTSPOT

static func create(rabbit_screen: Rr1Screen) -> LabelRabbit:
	var rabbit = LabelRabbit.new()
	rabbit.screen = rabbit_screen
	rabbit.carry = rabbit_screen.create_actor(Rr1Assets.LABEL_RABBIT_CARRYING_CAN, CARRY_LAYER)
	rabbit.standing = rabbit_screen.create_actor(Rr1Assets.LABEL_RABBIT_STANDING, STANDING_LAYER)
	rabbit.climbing = rabbit_screen.create_actor(Rr1Assets.LABEL_RABBIT_CLIMBING, CLIMBING_LAYER)
	rabbit.arm = rabbit_screen.create_actor(Rr1Assets.LABEL_RABBIT_PAINTING_ARM, ARM_LAYER)
	rabbit.arm_alternate = rabbit_screen.create_actor(Rr1Assets.LABEL_RABBIT_PAINTING_ARM_ALTERNATE, ARM_LAYER)
	rabbit.dog = rabbit_screen.create_placed_actor(Rr1Assets.LABEL_DOG_TALKING_HEAD, DOG_LAYER, Rr1Assets.LABEL_DOG_POSITION)
	rabbit.dog.reset_when_sound_idle = true
	rabbit.standing.screen_callback.connect(rabbit._on_standing_callback)
	rabbit.arm.screen_callback.connect(rabbit._on_arm_callback)
	rabbit.arm_alternate.screen_callback.connect(rabbit._on_arm_callback)
	rabbit.carry.show_still(Rr1Assets.LabelCarryTrack.HOME)
	return rabbit

static func climb_track(can_index: int, word_index: int) -> int:
	return Rr1Assets.LABEL_CLIMB_TRACKS[can_index] + (Rr1Assets.LABEL_CLIMB_TRACK_LAST_WORD_STEP if word_index == LAST_WORD else 0)

func set_paint_color(color: int) -> void:
	if color == paint_color:
		return
	paint_color = color
	for brush in [dipping_brush, climbing_brush, painting_brush, painting_brush_alternate]:
		screen.release_actor(brush)
	dipping_brush = screen.create_actor(Rr1Assets.label_dipping_brush(color), DIPPING_BRUSH_LAYER)
	climbing_brush = screen.create_actor(Rr1Assets.label_climbing_brush(color), CLIMBING_BRUSH_LAYER)
	painting_brush = screen.create_actor(Rr1Assets.label_painting_brush(color), PAINTING_BRUSH_LAYER)
	painting_brush_alternate = screen.create_actor(Rr1Assets.label_painting_brush_alternate(color), PAINTING_BRUSH_LAYER)

func reset_round() -> void:
	for actor in [standing, climbing, arm, arm_alternate, dipping_brush, climbing_brush, painting_brush, painting_brush_alternate]:
		if actor != null:
			actor.hide_actor()
	carry.show_still(Rr1Assets.LabelCarryTrack.HOME)
	hide_dog()
	reset_dog_position()

func standing_x() -> int:
	return standing.base_position.x

func dog_position() -> Vector2i:
	return dog.base_position

func walk_to_can(can_index: int) -> TlcActor:
	carry.play(Rr1Assets.LABEL_CARRY_TRACKS[can_index])
	return carry

func stand_where_carry_ended() -> void:
	if not carry.drawn_cels.is_empty():
		standing.set_base_position(carry.drawn_cels.back().position)
	follow_with_dog(standing.base_position.x)

func move_standing_to_can(can_index: int) -> void:
	standing.hide_actor()
	if dipping_brush != null:
		dipping_brush.hide_actor()
	standing.set_base_position(Vector2i(Rr1Assets.LABEL_RABBIT_X[can_index], standing.base_position.y))
	standing.show_still(standing.track_index)
	follow_with_dog(standing.base_position.x)
	if dipping_brush != null:
		dipping_brush.set_base_position(Vector2i(standing.base_position.x + Rr1Assets.LABEL_DIPPING_BRUSH_OFFSET.x, dipping_brush.base_position.y))
		dipping_brush.show_still(Rr1Assets.LABEL_REACH_TRACKS[can_index])

func reach_into_can(can_index: int) -> TlcActor:
	var track = Rr1Assets.LABEL_REACH_TRACKS[can_index]
	standing.play(track)
	if dipping_brush != null:
		dipping_brush.set_base_position(standing.base_position + Rr1Assets.LABEL_DIPPING_BRUSH_OFFSET)
		dipping_brush.play(track)
	carry.hide_actor()
	return standing

func climb(can_index: int, word_index: int) -> TlcActor:
	standing.hide_actor()
	if dipping_brush != null:
		dipping_brush.hide_actor()
	var track = climb_track(can_index, word_index)
	if climbing_brush != null:
		climbing_brush.play(track)
	climbing.play(track)
	return climbing

func paint(word_index: int) -> TlcActor:
	climbing.hide_actor()
	if climbing_brush != null:
		climbing_brush.hide_actor()
	if word_index == FIRST_WORD:
		active_arm = arm_alternate
		active_painting_brush = painting_brush_alternate
		active_arm.play(Rr1Assets.SheetTrack.FIRST)
		if active_painting_brush != null:
			active_painting_brush.play(Rr1Assets.SheetTrack.FIRST)
	else:
		var track = Rr1Assets.LabelPaintingArmTrack.LAST_WORD if word_index == LAST_WORD else Rr1Assets.LabelPaintingArmTrack.MIDDLE_WORD
		active_arm = arm
		active_painting_brush = painting_brush
		active_arm.play(track)
		if active_painting_brush != null:
			active_painting_brush.play(track)
	return active_arm

func finish_painting() -> void:
	if active_arm != null:
		active_arm.hide_actor()
	if active_painting_brush != null:
		active_painting_brush.hide_actor()
	active_arm = null
	active_painting_brush = null
	carry.show_still(carry.track_index)
	reset_dog_position()

func follow_with_dog(rabbit_x: int) -> void:
	dog.set_base_position(Vector2i(rabbit_x + Rr1Assets.LABEL_DOG_RABBIT_OFFSET, Rr1Assets.LABEL_DOG_POSITION.y))
	dog_hotspot = Rect2i(standing.base_position, Rr1Assets.LABEL_DOG_HOTSPOT.size)

func reset_dog_position() -> void:
	dog.set_base_position(Rr1Assets.LABEL_DOG_POSITION)
	dog_hotspot = Rr1Assets.LABEL_DOG_HOTSPOT

func talk() -> void:
	dog.resume()

func hide_dog() -> void:
	dog.hide_actor()

func _on_standing_callback(code: int, _event: TlcAnimationEvent) -> void:
	if code == Rr1Assets.LABEL_CALLBACK_CAN_TAKEN:
		can_taken.emit()

func _on_arm_callback(code: int, _event: TlcAnimationEvent) -> void:
	if code == Rr1Assets.LABEL_CALLBACK_LETTER_PAINTED:
		letter_painted.emit()
