class_name RrfQueueSound
extends RrfQueueItem

const PRIORITY = 50

var sound_key = ""
var loops = false
var sounds: TlcSoundPool = null

func begin() -> void:
	sounds.play(sound_key, TlcSoundChannel.Category.EFFECT, 0.0, loops, PRIORITY)
