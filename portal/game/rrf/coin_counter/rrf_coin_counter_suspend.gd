class_name RrfCoinCounterSuspend
extends RefCounted

var is_suspended = false

func apply(suspended: bool, screen: RrfScreen, rules: RrfCoinCounterRules, hand: RrfCoinCounterHand, talk: RrfCoinCounterTalk, sounds: TlcSoundPool) -> void:
	if suspended == is_suspended:
		return
	is_suspended = suspended
	var is_carrying = rules.carried() != RrfCoinCounterRules.NOTHING
	if suspended:
		sounds.stop_all()
		talk.queue.drop_sounds(RrfAssets.ACTIVITY_SOUNDS)
	else:
		talk.queue.drop_started_clip()
	if not is_carrying:
		return
	hand.carried_actor.visible = not suspended
	if suspended:
		screen.module.cursors.show_cursor()
	else:
		screen.module.cursors.hide_cursor()
