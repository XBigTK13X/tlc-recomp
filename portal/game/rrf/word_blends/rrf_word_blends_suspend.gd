class_name RrfWordBlendsSuspend
extends RefCounted

static func suspend(talk: RrfWordBlendsTalk, sounds: TlcSoundPool) -> void:
	sounds.stop_all()
	talk.queue.drop_sounds(RrfAssets.ACTIVITY_SOUNDS)

static func resume(talk: RrfWordBlendsTalk, is_cuttable: bool) -> void:
	if is_cuttable:
		talk.clear()
	else:
		talk.queue.drop_started_clip()
