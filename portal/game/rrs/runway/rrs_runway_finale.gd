class_name RrsRunwayFinale
extends RefCounted

var _screen: RrsScreen = null
var _ending: RrsRunwayEnding = null
var _tune_handle = TlcSoundPool.NO_HANDLE
var _is_skipped = false

static func create(screen: RrsScreen, ending: RrsRunwayEnding, fall_lines: Array) -> RrsRunwayFinale:
	var finale = RrsRunwayFinale.new()
	finale._screen = screen
	finale._ending = ending
	match ending.kind:
		RrsRunwayEnding.Kind.FINISHED:
			screen.play_sound(RrsAssets.RUNWAY_FINISHED_SOUND)
		RrsRunwayEnding.Kind.FALL:
			screen.play_sound(str(finale._choose(fall_lines)), TlcSoundChannel.Category.SPEECH)
		RrsRunwayEnding.Kind.OUT_OF_LIVES:
			screen.play_sound(RrsAssets.RUNWAY_OUT_OF_LIVES_SOUND)
	return finale

func step() -> bool:
	for cue in _ending.step():
		match cue:
			RrsRunwayEnding.Cue.LINE:
				_screen.play_sound(RrsAssets.RUNWAY_SAM_FINISH_SOUND, TlcSoundChannel.Category.SPEECH)
			RrsRunwayEnding.Cue.TUNE:
				_tune_handle = _screen.play_sound(str(_choose(RrsAssets.RUNWAY_FINISH_TUNE_SOUNDS)))
	return _ending.is_over(_screen.module.host.sound_pool.is_active(_tune_handle), _is_skipped)

func skip() -> void:
	if _ending.is_picture_done:
		_is_skipped = true

func _choose(sound_keys: Array) -> Variant:
	return sound_keys[_screen.session().random.randi_range(0, sound_keys.size() - 1)]
