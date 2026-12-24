class_name RrfBoardMeasureSuspend
extends RefCounted

static func suspend(talk: RrfBoardMeasureTalk, hand: RrfBoardMeasureHand, sounds: TlcSoundPool) -> void:
	sounds.stop_all()
	talk.queue.drop_sounds(RrfAssets.ACTIVITY_SOUNDS)
	hand.set_shown(false)

static func resume(talk: RrfBoardMeasureTalk, hand: RrfBoardMeasureHand) -> void:
	talk.queue.drop_started_clip()
	hand.set_shown(true)
