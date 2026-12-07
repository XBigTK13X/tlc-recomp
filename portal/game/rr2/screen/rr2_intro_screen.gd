class_name Rr2IntroScreen
extends Rr2Screen

const SKIP_SPOT = "skip"

func enter() -> void:
	hotspots.add_rect(SKIP_SPOT, FULL_SCREEN)

func exit() -> void:
	stop_sound()
	stage.set_actor_step_ticks(1)

func advance() -> void:
	pass

func on_hotspot(spot_name: String) -> void:
	if spot_name == SKIP_SPOT:
		advance()

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		module.leave_game()
	else:
		advance()

func play_sound(key: String, category: TlcSoundChannel.Category) -> void:
	var channel = sound_channel()
	if channel != null:
		channel.play(key, Rr2Assets.TITLE_PRIORITY, category)

func say_and_wait(key: String, category: TlcSoundChannel.Category = TlcSoundChannel.Category.SPEECH) -> bool:
	return await sequence.say(key, Rr2Assets.TITLE_PRIORITY, category)

func wait_held(actor: TlcActor) -> bool:
	if not await sequence.wait_ticks(1):
		return false
	return await sequence.until_held(actor)

func wait_sound_end() -> bool:
	if not await sequence.wait_ticks(1):
		return false
	return await sequence.until_sound_idle()
