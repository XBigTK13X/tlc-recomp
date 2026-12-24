class_name RrfAnimalRiddlesSuspend
extends RefCounted

static func suspend(talk: RrfAnimalRiddlesTalk, sounds: TlcSoundPool) -> void:
	sounds.stop_all()
	talk.queue.drop_sounds(RrfAssets.ACTIVITY_SOUNDS)

static func resume(talk: RrfAnimalRiddlesTalk) -> void:
	talk.queue.drop_started_clip()
