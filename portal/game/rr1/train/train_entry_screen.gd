extends Rr1Screen

const EFFECT_PRIORITY = 5

var _effect_started = false
var _leaving = false

func _init() -> void:
	freezes_screens_below = true

func enter() -> void:
	hotspots.input_locked = true
	var lines = Rr1Assets.TRAIN_ENTRY_LINES
	_play(lines[stage.random.randi_range(0, lines.size() - 1)])

func on_tick() -> void:
	var channel = sound_channel()
	if _leaving or (channel != null and channel.is_playing()):
		return
	if not _effect_started:
		_effect_started = true
		_play(Rr1Assets.TRAIN_ENTRY_EFFECT)
		return
	_leaving = true
	module.show_train_play()

func _play(key: String) -> void:
	var channel = sound_channel()
	if channel != null:
		channel.stop()
		channel.play(key, EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)
