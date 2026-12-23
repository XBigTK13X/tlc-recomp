class_name RrfQueueAnimation
extends RrfQueueItem

const CUE_PRIORITY = 30

var actor: TlcActor = null
var sheet: TlcAnimationSheet = null
var layer = 0
var position = Vector2i.ZERO
var first_frame = 0
var end_frame = TlcActor.NO_END_FRAME
var keeps_last_frame = false
var screen: TlcScreen = null
var sounds: TlcSoundPool = null
var _owns_actor = false
var _former_picture: Dictionary = {}
var _former_keeps_last_frame = false

func begin() -> void:
	if actor == null:
		_owns_actor = true
		actor = TlcActor.new()
		screen.add_actor(actor, layer)
	if not is_instance_valid(actor):
		return
	_former_picture = actor.picture()
	_former_keeps_last_frame = actor.keeps_last_frame
	actor.sheet = sheet
	actor.base_position = position
	actor.keeps_last_frame = true
	actor.screen_callback.connect(_on_cue)
	actor.play(0, first_frame, end_frame)
	actor.step()

func is_over() -> bool:
	return not is_instance_valid(actor) or actor.state == TlcActor.ActorState.STOPPED

func finish() -> void:
	if not started or not is_instance_valid(actor):
		return
	actor.screen_callback.disconnect(_on_cue)
	if _owns_actor:
		screen.release_actor(actor)
		return
	actor.restore_picture(actor.picture() if keeps_last_frame else _former_picture)
	actor.keeps_last_frame = _former_keeps_last_frame

func _on_cue(_code: int, event: TlcAnimationEvent) -> void:
	sounds.play(sheet.key + "_" + str(event.offset_x), TlcSoundChannel.Category.EFFECT, 0.0, false, CUE_PRIORITY)
