class_name RrfWordProblemsSuspend
extends RefCounted

static func suspend(talk: RrfWordProblemsTalk, sounds: TlcSoundPool) -> void:
	sounds.stop_all()
	talk.queue.drop_sounds(RrfAssets.ACTIVITY_SOUNDS)

static func resume(talk: RrfWordProblemsTalk) -> void:
	talk.queue.drop_started_clip()
