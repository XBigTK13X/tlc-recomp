class_name Rr3ActivityAward
extends RefCounted

const EFFECT_PRIORITY = 4

var screen: Rr3Screen = null
var frame: Rr3ActivityFrame = null
var bank_key = ""
var play_sheet: Callable

static func create(award_screen: Rr3Screen, award_frame: Rr3ActivityFrame, award_bank_key: String, sheet_player: Callable) -> Rr3ActivityAward:
	var award = Rr3ActivityAward.new()
	award.screen = award_screen
	award.frame = award_frame
	award.bank_key = award_bank_key
	award.play_sheet = sheet_player
	return award

func run(rounds_after: int) -> bool:
	frame.show_tokens(rounds_after - 1)
	var strip: TlcActor = play_sheet.call(Rr3Assets.ACTIVITY_AWARD_SHEETS[0], Rr3Assets.ACTIVITY_AWARD_STRIP_SOUND_BASE)
	if not await screen.sequence.until_finished(strip):
		return false
	var held = _hold_last_frame(strip)
	if not await _slide_token(rounds_after):
		return false
	for sheet_key in [Rr3Assets.ACTIVITY_AWARD_STAMPS[frame.activity], Rr3Assets.ACTIVITY_AWARD_SHEETS[1]]:
		var stamp: TlcActor = play_sheet.call(sheet_key, Rr3Assets.ACTIVITY_AWARD_STAMP_SOUND_BASE)
		if not await screen.sequence.until_finished(stamp):
			return false
		screen.release_actor(stamp)
	screen.release_actor(held)
	frame.show_tokens(rounds_after)
	frame.show_meter(0)
	return true

func _hold_last_frame(actor: TlcActor) -> TlcActor:
	var pose: TlcActor = null
	var still = Rr3SheetPoses.final_frame(actor.sheet)
	if still != null:
		pose = TlcActor.new()
		pose.load_sheet(still)
		screen.add_actor(pose, actor.layer - screen.layer_base)
		pose.show_still(Rr3Assets.SheetTrack.FIRST)
	screen.release_actor(actor)
	return pose

func _slide_token(rounds_after: int) -> bool:
	var token = frame.add_token(Rr3Assets.ACTIVITY_TOKEN_SLIDE_START_X)
	var channel = screen.sound_channel()
	var sound = screen.module.bank_sound(bank_key, Rr3Assets.ACTIVITY_AWARD_TOKEN_BANK_INDEX)
	channel.play(sound, EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)
	for ii in Rr3ScoopRules.token_slide_ticks(rounds_after):
		if not await screen.sequence.wait_ticks(1):
			return false
		token.position.x -= Rr3Assets.ACTIVITY_TOKEN_STEP
	if channel.is_playing_key(sound):
		channel.stop()
	return true
