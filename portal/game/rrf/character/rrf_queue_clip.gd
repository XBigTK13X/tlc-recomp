class_name RrfQueueClip
extends RrfQueueItem

const PRIORITY = 10

var clip: RrfClip = null
var character: RrfCharacter = null
var sheet: TlcAnimationSheet = null
var layer = 0
var position = Vector2i.ZERO
var screen: TlcScreen = null
var sounds: TlcSoundPool = null
var sound_handle = TlcSoundPool.NO_HANDLE
var elapsed_milliseconds = 0
var _actor: TlcActor = null

func begin() -> void:
	if clip.sound_key != "":
		sound_handle = sounds.play(clip.sound_key, TlcSoundChannel.Category.SPEECH, 0.0, false, PRIORITY)
	if sheet != null and clip.track != null:
		_actor = TlcActor.new()
		_actor.load_sheet(sheet)
		_actor.base_position = position
		screen.add_actor(_actor, layer)
	_show_frame()

func advance() -> void:
	var sound_position = sounds.position_ms(sound_handle)
	if sound_position == TlcSoundPool.NO_POSITION:
		elapsed_milliseconds += RrfTrack.FRAME_MILLISECONDS
	else:
		elapsed_milliseconds = maxi(elapsed_milliseconds, sound_position)
	_show_frame()

func is_over() -> bool:
	return not sounds.is_active(sound_handle) and _frame_index() >= _frame_count()

func finish() -> void:
	if sounds.is_active(sound_handle):
		sounds.stop(sound_handle)
	if is_instance_valid(_actor):
		screen.release_actor(_actor)
	_actor = null

func _frame_index() -> int:
	return elapsed_milliseconds / RrfTrack.FRAME_MILLISECONDS

func _frame_count() -> int:
	return clip.track.frame_count if clip.track != null and (character != null or sheet != null) else 0

func _show_frame() -> void:
	if _frame_index() >= _frame_count():
		return
	if character != null:
		character.show_track_frame(clip.track, _frame_index())
	elif is_instance_valid(_actor):
		_actor.show_frame(0, clip.track.sheet_frame_at(_frame_index()))
