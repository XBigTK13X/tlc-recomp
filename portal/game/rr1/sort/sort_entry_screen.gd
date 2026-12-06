extends Rr1Screen

const EFFECT_PRIORITY = 5

var _leaving = false

func _init() -> void:
	freezes_screens_below = true

func enter() -> void:
	hotspots.input_locked = true
	var channel = sound_channel()
	if channel != null:
		channel.stop()
		channel.play(Rr1Assets.SORT_ENTRY_LINES[stage.random.randi_range(0, Rr1Assets.SORT_ENTRY_LINES.size() - 1)], EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)

func on_tick() -> void:
	var channel = sound_channel()
	if _leaving or (channel != null and channel.is_playing()):
		return
	_leaving = true
	module.show_sort_play()
