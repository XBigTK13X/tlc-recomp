class_name Rr2VowelPondTitle
extends RefCounted

static func run(screen: Rr2VowelPondScreen) -> bool:
	screen.show_scene(Rr2Assets.VOWEL_POND_INTRO_PALETTE, Rr2Assets.VOWEL_POND_INTRO_BACKGROUND)
	var rabbit = screen.create_placed_actor(Rr2Assets.VOWEL_POND_TITLE_RABBIT, Rr2Assets.VOWEL_POND_TITLE_RABBIT_LAYER, Rr2Assets.VOWEL_POND_TITLE_RABBIT_POSITION)
	screen.create_still_actor(Rr2Assets.VOWEL_POND_TITLE_GRASS, Rr2Assets.VOWEL_POND_TITLE_GRASS_LAYER, Rr2Assets.VOWEL_POND_TITLE_GRASS_POSITION)
	rabbit.play(Rr2Assets.SheetTrack.FIRST)
	screen.play_effect(Rr2Assets.VOWEL_POND_TITLE_SOUND)
	var channel: TlcSoundChannel = screen.sound_channel()
	return await screen.sequence.until(func(): return rabbit.state != TlcActor.ActorState.PLAYING and not channel.is_playing())
