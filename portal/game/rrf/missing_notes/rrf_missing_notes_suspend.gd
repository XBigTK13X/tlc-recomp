class_name RrfMissingNotesSuspend
extends RefCounted

static func suspend(talk: RrfMissingNotesTalk, sounds: TlcSoundPool) -> void:
	sounds.stop_all()
	talk.queue.drop_sounds(RrfAssets.ACTIVITY_SOUNDS)

static func resume(talk: RrfMissingNotesTalk) -> void:
	talk.queue.drop_started_clip()
